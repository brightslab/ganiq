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

// These return false on failure or when asked to stop.
bool ReadAll(whisper_context* context, const std::vector<float>& sound,
             const char* hint, bool (*abort)(void*), void* abort_data,
             std::string* out);
// Without a hint, reusing the sound already analysed, which is most of the work.
bool ReadAgainQuickly(whisper_context* context, bool (*abort)(void*),
                      void* abort_data, std::string* out);

// Half the hardware threads is about one per core, which is fastest. Phones
// slow down when the small cores join in.
int Threads() {
#ifdef __ANDROID__
  constexpr int kMost = 4;
#else
  constexpr int kMost = 8;
#endif
  return std::clamp(static_cast<int>(std::thread::hardware_concurrency()) / 2,
                    2, kMost);
}

std::string OneLine(std::string text) {
  for (char& c : text) {
    if (c == '\n' || c == '\r') c = ' ';
  }
  const auto first = text.find_first_not_of(' ');
  if (first == std::string::npos) return "";
  return text.substr(first, text.find_last_not_of(' ') - first + 1);
}

// "2.5 Grams!" becomes "25grams".
std::string LettersAndDigits(const std::string& s) {
  std::string out;
  for (const char c : s) {
    const auto u = static_cast<unsigned char>(c);
    if (std::isalnum(u)) out += static_cast<char>(std::tolower(u));
  }
  return out;
}

// Given a hint, Whisper turns plain noise into a confident sentence or word from
// the hint. Without one, noise gives only a scrap such as "you". So a hinted
// reading counts only when the plain one is of similar length, or, for a single
// short word, the same.
bool SomeoneSpoke(const std::string& hinted, const std::string& plain) {
  const std::string h = LettersAndDigits(hinted);
  const std::string p = LettersAndDigits(plain);
  if (h.size() < 6) return p == h;
  return p.size() >= 3 && p.size() * 100 >= h.size() * 55;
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

  std::string plain;
  std::string hinted;
  if (!ReadAll(context, sound, hint, abort, abort_data, &hinted)) return -1;
  if (LettersAndDigits(hinted).empty()) return 0;
  if (!ReadAgainQuickly(context, abort, abort_data, &plain)) return -1;
  if (!SomeoneSpoke(hinted, plain)) {
    // The quick reading may just be terse: "16GB" for "16 gigabytes".
    if (!ReadAll(context, sound, nullptr, abort, abort_data, &plain)) return -1;
    if (!SomeoneSpoke(hinted, plain)) return 0;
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
bool ReadAll(whisper_context* context, const std::vector<float>& sound,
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
  p.n_threads = Threads();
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
  *out = OneLine(text);
  return true;
}

bool ReadAgainQuickly(whisper_context* context, bool (*abort)(void*),
                      void* abort_data, std::string* out) {
  constexpr int kMostWords = 64;
  const whisper_token end = whisper_token_eot(context);
  whisper_token token = whisper_token_sot(context);
  std::string text;
  for (int past = 0; past < kMostWords; past++) {
    if (abort && abort(abort_data)) return false;
    if (whisper_decode(context, &token, 1, past, Threads()) != 0) return false;
    if (past == 0) {
      token = whisper_token_not(context);
      continue;
    }
    // Ordinary words come before the end token; the rest are commands.
    const float* scores = whisper_get_logits(context);
    token = static_cast<whisper_token>(
        std::max_element(scores, scores + end + 1) - scores);
    if (token == end) break;
    text += whisper_token_to_str(context, token);
  }
  // Notes about sounds, such as "[BLANK_AUDIO]" or "(static)", are not speech.
  std::string words;
  int depth = 0;
  for (const char c : text) {
    if (c == '[' || c == '(') depth++;
    if (depth == 0 && c != '*') words += c;
    if ((c == ']' || c == ')') && depth > 0) depth--;
  }
  *out = OneLine(words);
  return true;
}
}  // namespace
