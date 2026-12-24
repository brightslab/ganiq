#ifndef SPEECH_SPEECH_GATE_H_
#define SPEECH_SPEECH_GATE_H_

#include <cstddef>
#include <vector>

// Finds one spoken sentence in live 16 kHz sound by its loudness compared
// with the background, so it works with quiet and loud microphones.
class SpeechGate {
 public:
  static constexpr int kFrame = 480;  // 30 ms.
  enum class State { kWaiting, kSpeaking, kDone, kSilence };

  // Takes exactly kFrame samples from -1 to 1.
  State Add(const float* frame);
  State state() const { return state_; }

  // The sentence, with a little sound from just before it.
  std::vector<float> Sentence() const;

  // True while every sample has been exactly zero, which is what Windows
  // supplies when it blocks the microphone.
  bool blocked() const { return all_zero_; }

 private:
  bool IsVoice(float level);

  State state_ = State::kWaiting;
  std::vector<float> sound_;
  std::vector<float> levels_;
  std::vector<bool> voice_;
  std::size_t start_ = 0;
  bool all_zero_ = true;
};

#endif  // SPEECH_SPEECH_GATE_H_
