#include "speech_gate.h"

#include <algorithm>
#include <cmath>

namespace {
constexpr std::size_t kMaxWait = 7000 / 30;    // No speech at all.
constexpr std::size_t kMaxSpeech = 12000 / 30;
constexpr std::size_t kPause = 900 / 30;       // Ends the sentence.
constexpr std::size_t kLeadIn = 360 / 30;      // Kept from before the start.
constexpr std::size_t kBackground = 3000 / 30;

std::size_t Voiced(const std::vector<bool>& v, std::size_t last) {
  return static_cast<std::size_t>(
      std::count(v.end() - std::min(last, v.size()), v.end(), true));
}
}  // namespace

bool SpeechGate::IsVoice(float level) {
  // The quietest fifth of recent sound is the background.
  std::vector<float> recent(
      levels_.end() - std::min(levels_.size(), kBackground), levels_.end());
  const auto fifth = recent.begin() + recent.size() / 5;
  std::nth_element(recent.begin(), fifth, recent.end());
  return level > std::clamp(*fifth + 9.0f, -60.0f, -34.0f);
}

SpeechGate::State SpeechGate::Add(const float* frame) {
  if (state_ == State::kDone || state_ == State::kSilence) return state_;
  double mean = 0;
  for (int i = 0; i < kFrame; i++) {
    mean += frame[i];
    if (frame[i] != 0.0f) all_zero_ = false;
  }
  mean /= kFrame;
  double power = 0;
  for (int i = 0; i < kFrame; i++) {
    power += (frame[i] - mean) * (frame[i] - mean);
  }
  const auto level =
      static_cast<float>(10.0 * std::log10(power / kFrame + 1e-10));
  sound_.insert(sound_.end(), frame, frame + kFrame);
  levels_.push_back(level);
  voice_.push_back(IsVoice(level));

  if (state_ == State::kWaiting) {
    // 120 ms of voice within 210 ms; a key click is shorter.
    if (Voiced(voice_, 7) >= 4) {
      state_ = State::kSpeaking;
      start_ = voice_.size() - std::min(voice_.size(), 7 + kLeadIn);
    } else if (voice_.size() >= kMaxWait) {
      state_ = State::kSilence;
    }
  } else if (Voiced(voice_, kPause) <= 1 ||
             voice_.size() - start_ >= kMaxSpeech) {
    state_ = State::kDone;
  }
  return state_;
}

std::vector<float> SpeechGate::Sentence() const {
  return {sound_.begin() + static_cast<std::ptrdiff_t>(start_ * kFrame),
          sound_.end()};
}
