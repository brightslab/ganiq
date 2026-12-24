#ifndef RUNNER_WHISPER_LISTENER_H_
#define RUNNER_WHISPER_LISTENER_H_

#include <atomic>
#include <functional>
#include <string>

#include "speech_listener.h"

// True when the Whisper library, its model and a capable processor are here.
bool WhisperAvailable();

// Records one sentence from the default microphone and reads it with Whisper.
// Nothing is written to disk. The first press of stop means "I have finished";
// a second one, or one before any speech, cancels. |on_recorded| runs when
// recording ends and reading begins.
SpeechReply ListenWithWhisper(const std::string& hint,
                              const std::atomic<int>& stops,
                              const std::function<void()>& on_recorded);

#endif  // RUNNER_WHISPER_LISTENER_H_
