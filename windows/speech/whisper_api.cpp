#include "whisper_api.h"

#include <whisper.h>

#include <algorithm>
#include <cctype>
#include <cstring>
#include <string>
#include <thread>
#include <vector>

namespace {
constexpr int kSampleRate = 16000;

// One reading of the sound. False on failure or when asked to stop.
bool ReadOnce(whisper_context* context, const std::vector<float>& sound,
              const char* hint, bool (*abort)(void*), void* abort_data,
              std::string* out);

int LettersAndDigits(const std::string& s) {
  return static_cast<int>(std::count_if(s.begin(), s.end(), [](char c) {
    return std::isalnum(static_cast<unsigned char>(c)) != 0;
  }));
}
}  // namespace

void* OmniSpeechOpen(const char* model_path) {
  whisper_log_set([](ggml_log_level, const char*, void*) {}, nullptr);
  auto params = whisper_context_default_params();
  params.use_gpu = false;
  return whisper_init_from_file_with_params(model_path, params);
}

int OmniSpeechRead(void* model, const float* samples, int count,
                   const char* hint, bool (*abort)(void*), void* abort_data,
                   char* out, int capacity) {
  if (!model || !samples || count <= 0 || !out || capacity <= 0) return -1;
  auto* context = static_cast<whisper_context*>(model);

  // Whisper wants at least a second of sound, and ends cleaner with a pause.
  std::vector<float> sound(samples, samples + count);
  sound.resize(std::max(count + kSampleRate / 2, kSampleRate * 3 / 2), 0.0f);

  // Given a hint, Whisper turns plain noise into a confident sentence from the
  // hint. Without one, noise gives only a scrap such as "you". So a hinted
  // reading counts only when the plain one is of similar length.
  std::string plain;
  std::string hinted;
  if (!ReadOnce(context, sound, nullptr, abort, abort_data, &plain)) return -1;
  if (LettersAndDigits(plain) < 3) return 0;
  if (!ReadOnce(context, sound, hint, abort, abort_data, &hinted)) return -1;
  if (LettersAndDigits(hinted) == 0 ||
      LettersAndDigits(plain) * 100 < LettersAndDigits(hinted) * 55) {
    return 0;
  }
  const std::string text = plain == hinted ? hinted : hinted + "\n" + plain;
  if (static_cast<int>(text.size()) >= capacity) return 0;
  std::memcpy(out, text.c_str(), text.size() + 1);
  return static_cast<int>(text.size());
}

void OmniSpeechClose(void* model) {
  if (model) whisper_free(static_cast<whisper_context*>(model));
}

namespace {
bool ReadOnce(whisper_context* context, const std::vector<float>& sound,
              const char* hint, bool (*abort)(void*), void* abort_data,
              std::string* out) {
  auto p = whisper_full_default_params(WHISPER_SAMPLING_BEAM_SEARCH);
  p.beam_search.beam_size = 5;
  p.language = "en";
  p.initial_prompt = hint;
  p.no_context = true;
  p.no_timestamps = true;
  p.single_segment = true;
  p.suppress_nst = true;
  p.max_tokens = 64;
  p.print_progress = false;
  p.print_realtime = false;
  p.print_timestamps = false;
  p.print_special = false;
  // Half the hardware threads is about one per core, which is fastest.
  p.n_threads = std::clamp(
      static_cast<int>(std::thread::hardware_concurrency()) / 2, 2, 8);
  // Skip the empty rest of Whisper's 30-second window. 50 steps a second.
  const int steps = static_cast<int>(sound.size()) / (kSampleRate / 50);
  p.audio_ctx = std::clamp((steps + 127) / 64 * 64, 384, 1500);
  p.abort_callback = abort;
  p.abort_callback_user_data = abort_data;
  if (whisper_full(context, p, sound.data(), static_cast<int>(sound.size())) !=
      0) {
    return false;
  }
  if (abort && abort(abort_data)) return false;
  std::string text;
  for (int i = 0; i < whisper_full_n_segments(context); i++) {
    text += whisper_full_get_segment_text(context, i);
  }
  for (char& c : text) {
    if (c == '\n' || c == '\r') c = ' ';
  }
  const auto first = text.find_first_not_of(' ');
  if (first != std::string::npos) {
    *out = text.substr(first, text.find_last_not_of(' ') - first + 1);
  }
  return true;
}
}  // namespace
