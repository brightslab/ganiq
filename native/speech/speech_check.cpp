// Runs .wav files (16 kHz, mono, 16-bit) through the same steps as the app.
// Usage: speech_check <model> <hint> <file.wav>...
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <iterator>
#include <vector>

#include "speech_gate.h"
#include "whisper_api.h"

int main(int argc, char** argv) {
  if (argc < 4) return 2;
  void* model = OmniSpeechOpen(argv[1]);
  if (!model) {
    std::puts("model failed to load");
    return 1;
  }
  for (int a = 3; a < argc; a++) {
    std::ifstream in(argv[a], std::ios::binary);
    std::vector<char> raw((std::istreambuf_iterator<char>(in)), {});
    std::size_t at = 12;
    std::uint32_t size = 0;
    while (at + 8 <= raw.size()) {
      std::memcpy(&size, &raw[at + 4], 4);
      if (std::memcmp(&raw[at], "data", 4) == 0) break;
      at += 8 + size;
    }
    if (at + 8 + size > raw.size()) continue;
    std::vector<std::int16_t> pcm(size / 2);
    std::memcpy(pcm.data(), &raw[at + 8], pcm.size() * 2);
    // Quiet hiss before and after, as from a real microphone.
    std::vector<float> sound;
    unsigned seed = 1;
    auto hiss = [&seed] {
      seed = seed * 1103515245u + 12345u;
      return (static_cast<float>((seed >> 16) & 0x7fff) / 32768.0f - 0.5f) *
             0.002f;
    };
    for (int i = 0; i < 16000; i++) sound.push_back(hiss());
    for (auto s : pcm) sound.push_back(s / 32768.0f + hiss());
    for (int i = 0; i < 16000 * 8; i++) sound.push_back(hiss());

    SpeechGate gate;
    std::size_t used = 0;
    while (used + SpeechGate::kFrame <= sound.size() &&
           gate.state() != SpeechGate::State::kDone &&
           gate.state() != SpeechGate::State::kSilence) {
      gate.Add(&sound[used]);
      used += SpeechGate::kFrame;
    }
    if (gate.state() != SpeechGate::State::kDone) {
      std::printf("%s\t-\t-\t<no speech>\n", argv[a]);
      continue;
    }
    const auto sentence = gate.Sentence();
    char text[512] = "";
    const auto t0 = std::chrono::steady_clock::now();
    const int n =
        OmniSpeechRead(model, sentence.data(), static_cast<int>(sentence.size()),
                       argv[2], nullptr, nullptr, text, sizeof(text));
    const auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
                        std::chrono::steady_clock::now() - t0)
                        .count();
    for (char& c : text) {
      if (c == '\n') c = '|';
    }
    std::printf("%s\t%.1fs\t%lldms\t%s\n", argv[a], sentence.size() / 16000.0,
                static_cast<long long>(ms), n > 0 ? text : "<nothing>");
  }
  OmniSpeechClose(model);
}
