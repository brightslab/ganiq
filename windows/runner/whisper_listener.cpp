#include "whisper_listener.h"

#include <windows.h>

#include <intrin.h>
#include <mmsystem.h>

#include <array>
#include <cstdint>
#include <future>
#include <memory>
#include <vector>

#include "../../native/speech/speech_gate.h"

namespace {

using OpenFn = void* (*)(const char*);
using ReadFn = int (*)(void*, const float*, int, const char*, bool (*)(void*),
                       void*, char*, int);
using CloseFn = void (*)(void*);

struct Library {
  OpenFn open = nullptr;
  ReadFn read = nullptr;
  CloseFn close = nullptr;
  bool ok() const { return open && read && close; }
};

std::wstring BesideApp(const wchar_t* name) {
  std::wstring path(32768, L'\0');
  const DWORD n = ::GetModuleFileNameW(nullptr, path.data(),
                                       static_cast<DWORD>(path.size()));
  path.resize(n);
  return path.substr(0, path.find_last_of(L'\\') + 1) + name;
}

std::wstring ModelPath() {
  return BesideApp(L"data\\speech\\ggml-small.en-q5_1.bin");
}

std::string Utf8(const std::wstring& w) {
  const int n = ::WideCharToMultiByte(CP_UTF8, 0, w.data(),
                                      static_cast<int>(w.size()), nullptr, 0,
                                      nullptr, nullptr);
  std::string s(static_cast<size_t>(n), '\0');
  ::WideCharToMultiByte(CP_UTF8, 0, w.data(), static_cast<int>(w.size()),
                        s.data(), n, nullptr, nullptr);
  return s;
}

// The library uses these instructions without checking.
bool ProcessorIsCapable() {
  if (!::IsProcessorFeaturePresent(PF_AVX2_INSTRUCTIONS_AVAILABLE)) {
    return false;
  }
  int r[4];
  __cpuid(r, 1);
  const bool fma = (r[2] & (1 << 12)) != 0;
  const bool f16c = (r[2] & (1 << 29)) != 0;
  __cpuidex(r, 7, 0);
  const bool bmi2 = (r[1] & (1 << 8)) != 0;
  return fma && f16c && bmi2;
}

const Library& LoadSpeechLibrary() {
  static const Library library = [] {
    Library l;
    if (!ProcessorIsCapable()) return l;
    // A full path, so no other folder can supply the library.
    const HMODULE m = ::LoadLibraryExW(
        BesideApp(L"omnicalc_speech.dll").c_str(), nullptr,
        LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
    if (!m) return l;
    l.open = reinterpret_cast<OpenFn>(::GetProcAddress(m, "OmniSpeechOpen"));
    l.read = reinterpret_cast<ReadFn>(::GetProcAddress(m, "OmniSpeechRead"));
    l.close = reinterpret_cast<CloseFn>(::GetProcAddress(m, "OmniSpeechClose"));
    return l;
  }();
  return library;
}

// Records until the sentence ends. Returns an error code, or "" on success.
std::string Record(const std::atomic<int>& stops, std::vector<float>* out) {
  constexpr int kBuffers = 10;
  WAVEFORMATEX format{};
  format.wFormatTag = WAVE_FORMAT_PCM;
  format.nChannels = 1;
  format.nSamplesPerSec = 16000;
  format.wBitsPerSample = 16;
  format.nBlockAlign = 2;
  format.nAvgBytesPerSec = 32000;

  const HANDLE ready = ::CreateEventW(nullptr, FALSE, FALSE, nullptr);
  if (!ready) return "unavailable";
  HWAVEIN mic = nullptr;
  const MMRESULT opened =
      ::waveInOpen(&mic, WAVE_MAPPER, &format,
                   reinterpret_cast<DWORD_PTR>(ready), 0, CALLBACK_EVENT);
  if (opened != MMSYSERR_NOERROR) {
    ::CloseHandle(ready);
    return "no_microphone";
  }
  std::array<std::array<std::int16_t, SpeechGate::kFrame>, kBuffers> data{};
  std::array<WAVEHDR, kBuffers> headers{};
  for (int i = 0; i < kBuffers; i++) {
    headers[i].lpData = reinterpret_cast<LPSTR>(data[i].data());
    headers[i].dwBufferLength = SpeechGate::kFrame * 2;
    ::waveInPrepareHeader(mic, &headers[i], sizeof(WAVEHDR));
    ::waveInAddBuffer(mic, &headers[i], sizeof(WAVEHDR));
  }

  SpeechGate gate;
  std::string error;
  std::array<float, SpeechGate::kFrame> frame{};
  int next = 0;
  bool recording = ::waveInStart(mic) == MMSYSERR_NOERROR;
  if (!recording) error = "no_microphone";
  while (recording) {
    if (stops > 0) {
      if (gate.state() != SpeechGate::State::kSpeaking) error = "cancelled";
      break;
    }
    WAVEHDR& h = headers[next];
    if (!(h.dwFlags & WHDR_DONE)) {
      // An unplugged microphone stops delivering sound.
      if (::WaitForSingleObject(ready, 2000) == WAIT_TIMEOUT &&
          !(h.dwFlags & WHDR_DONE)) {
        error = "no_microphone";
        break;
      }
      continue;
    }
    for (int i = 0; i < SpeechGate::kFrame; i++) {
      frame[i] = data[next][i] / 32768.0f;
    }
    const auto state = gate.Add(frame.data());
    if (state == SpeechGate::State::kDone) break;
    if (state == SpeechGate::State::kSilence) {
      error = gate.blocked() ? "no_permission" : "not_heard";
      break;
    }
    h.dwFlags &= ~static_cast<DWORD>(WHDR_DONE);
    ::waveInAddBuffer(mic, &h, sizeof(WAVEHDR));
    next = (next + 1) % kBuffers;
  }
  ::waveInReset(mic);
  for (auto& h : headers) ::waveInUnprepareHeader(mic, &h, sizeof(WAVEHDR));
  ::waveInClose(mic);
  ::CloseHandle(ready);
  if (error.empty()) *out = gate.Sentence();
  return error;
}

}  // namespace

bool WhisperAvailable() {
  return ::GetFileAttributesW(ModelPath().c_str()) !=
             INVALID_FILE_ATTRIBUTES &&
         LoadSpeechLibrary().ok();
}

SpeechReply ListenWithWhisper(const std::string& hint,
                              const std::atomic<int>& stops,
                              const std::function<void()>& on_recorded) {
  const Library& library = LoadSpeechLibrary();
  // Load the model while the person is speaking.
  std::future<void*> loading =
      std::async(std::launch::async, [&library, path = Utf8(ModelPath())] {
        return library.open(path.c_str());
      });
  std::vector<float> sentence;
  const std::string error = Record(stops, &sentence);
  if (error.empty()) on_recorded();
  std::unique_ptr<void, CloseFn> model(loading.get(), library.close);
  if (!error.empty()) return {"", error};
  if (!model) return {"", "unavailable"};

  struct Cancel {
    const std::atomic<int>& stops;
    int before;
  } cancel{stops, stops};
  const auto cancelled = [](void* p) {
    const auto* c = static_cast<const Cancel*>(p);
    return c->stops.load() > c->before;
  };
  std::array<char, 1024> text{};
  const int n = library.read(model.get(), sentence.data(),
                             static_cast<int>(sentence.size()), hint.c_str(),
                             cancelled, &cancel, text.data(),
                             static_cast<int>(text.size()));
  if (cancelled(&cancel)) return {"", "cancelled"};
  if (n < 0) return {"", "unavailable"};
  if (n == 0) return {"", "not_heard"};
  return {std::string(text.data(), static_cast<size_t>(n)), ""};
}
