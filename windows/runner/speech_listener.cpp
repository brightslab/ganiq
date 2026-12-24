#include "speech_listener.h"

#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Globalization.h>
#include <winrt/Windows.Media.SpeechRecognition.h>
#include <winrt/Windows.Storage.h>

#include <atomic>
#include <chrono>
#include <fstream>
#include <sstream>
#include <thread>

#include "whisper_listener.h"

using winrt::Windows::Foundation::AsyncStatus;
using winrt::Windows::Globalization::Language;
using namespace winrt::Windows::Media::SpeechRecognition;

struct SpeechListener::Session {
  std::atomic<int> stops{0};
};

namespace {

// The user's own English if Windows can recognise it, else any English.
Language PickLanguage() {
  wchar_t name[LOCALE_NAME_MAX_LENGTH] = L"";
  ::GetUserDefaultLocaleName(name, LOCALE_NAME_MAX_LENGTH);
  const std::wstring wanted(name);
  const std::wstring system(
      SpeechRecognizer::SystemSpeechLanguage().LanguageTag());
  Language system_match{nullptr};
  Language any{nullptr};
  for (const auto& l : SpeechRecognizer::SupportedGrammarLanguages()) {
    const std::wstring tag(l.LanguageTag());
    if (tag.rfind(L"en", 0) != 0) continue;
    if (tag == wanted) return l;
    if (tag == system) system_match = l;
    if (!any) any = l;
  }
  return system_match ? system_match : any;
}

// Fills in the language and returns the path of the finished grammar.
std::wstring PrepareGrammar(const std::string& path, const Language& language) {
  const std::wstring source(winrt::to_hstring(path));
  std::ifstream in(source.c_str(), std::ios::binary);
  std::stringstream buffer;
  buffer << in.rdbuf();
  std::string xml = buffer.str();
  const std::string slot = "{lang}";
  const auto at = xml.find(slot);
  if (at == std::string::npos) return L"";
  xml.replace(at, slot.size(), winrt::to_string(language.LanguageTag()));
  const std::wstring ready = source + L".ready.grxml";
  std::ofstream out(ready.c_str(), std::ios::binary | std::ios::trunc);
  out << xml;
  out.close();
  return out.good() ? ready : L"";
}

SpeechReply Listen(const std::string& grammar_path,
                   const std::atomic<int>& stop) {
  const Language language = PickLanguage();
  if (!language) return {"", "unavailable"};
  const std::wstring grammar = PrepareGrammar(grammar_path, language);
  if (grammar.empty()) return {"", "unavailable"};

  SpeechRecognizer recognizer(language);
  const auto file =
      winrt::Windows::Storage::StorageFile::GetFileFromPathAsync(grammar).get();
  recognizer.Constraints().Append(
      SpeechRecognitionGrammarFileConstraint(file));
  recognizer.Timeouts().InitialSilenceTimeout(std::chrono::seconds(7));
  recognizer.Timeouts().EndSilenceTimeout(std::chrono::milliseconds(900));
  if (recognizer.CompileConstraintsAsync().get().Status() !=
      SpeechRecognitionResultStatus::Success) {
    return {"", "unavailable"};
  }
  if (stop) return {"", "cancelled"};

  using Clock = std::chrono::steady_clock;
  const auto started = Clock::now();
  SpeechRecognitionResult result{nullptr};
  do {
    const auto listening = recognizer.RecognizeAsync();
    while (listening.Status() == AsyncStatus::Started) {
      if (stop || Clock::now() - started > std::chrono::seconds(14)) {
        listening.Cancel();
        return {"", stop ? "cancelled" : "not_heard"};
      }
      std::this_thread::sleep_for(std::chrono::milliseconds(40));
    }
    result = listening.GetResults();
    // Windows sometimes cancels a session within a second or two on its own.
    // Keep listening unless the user asked to stop.
  } while (!stop &&
           result.Status() == SpeechRecognitionResultStatus::UserCanceled &&
           Clock::now() - started < std::chrono::seconds(5));

  switch (result.Status()) {
    case SpeechRecognitionResultStatus::Success:
      break;
    case SpeechRecognitionResultStatus::UserCanceled:
      return {"", stop ? "cancelled" : "not_heard"};
    case SpeechRecognitionResultStatus::MicrophoneUnavailable:
      return {"", "no_permission"};
    case SpeechRecognitionResultStatus::TimeoutExceeded:
    case SpeechRecognitionResultStatus::PauseLimitExceeded:
    case SpeechRecognitionResultStatus::AudioQualityFailure:
      return {"", "not_heard"};
    default:
      return {"", "unavailable"};
  }
  if (result.Confidence() == SpeechRecognitionConfidence::Rejected ||
      result.Text().empty()) {
    return {"", "not_heard"};
  }
  return {winrt::to_string(result.Text()), ""};
}

}  // namespace

SpeechListener::SpeechListener() = default;

SpeechListener::~SpeechListener() { Stop(); }

bool SpeechListener::Start(HWND window, UINT message,
                           const std::string& grammar_path,
                           const std::string& hint) {
  if (session_) return false;
  session_ = std::make_shared<Session>();
  // Detached so that closing the window never waits for the recogniser. The
  // thread owns everything it touches.
  std::thread([session = session_, window, message, grammar_path, hint] {
    auto reply = std::make_unique<SpeechReply>();
    winrt::init_apartment();
    try {
      *reply = WhisperAvailable()
                   ? ListenWithWhisper(hint, session->stops,
                                       [window, message] {
                                         ::PostMessage(window, message, 0, 0);
                                       })
                   : Listen(grammar_path, session->stops);
    } catch (const winrt::hresult_error& e) {
      reply->error = e.code() == E_ACCESSDENIED ? "no_permission"
                                                : "unavailable";
    } catch (...) {
      reply->error = "unavailable";
    }
    if (::PostMessage(window, message, 0,
                      reinterpret_cast<LPARAM>(reply.get()))) {
      reply.release();
    }
    winrt::uninit_apartment();
  }).detach();
  return true;
}

void SpeechListener::Stop() {
  if (session_) session_->stops++;
}

void SpeechListener::Finish() { session_.reset(); }
