#ifndef RUNNER_SPEECH_LISTENER_H_
#define RUNNER_SPEECH_LISTENER_H_

#include <windows.h>

#include <memory>
#include <string>

// What one listening session produced. |error| is empty on success.
struct SpeechReply {
  std::string text;
  std::string error;
};

// Recognises one sentence offline: with Whisper when it is installed beside the
// app, else with the recogniser that comes with Windows. The work runs on its
// own thread and posts to |window|: |message| with an owned SpeechReply* in
// LPARAM at the end, and with a null LPARAM when recording stops and Whisper
// starts reading.
class SpeechListener {
 public:
  SpeechListener();
  ~SpeechListener();

  // False when a session is already running.
  bool Start(HWND window, UINT message, const std::string& grammar_path,
             const std::string& hint);

  // Ends recording. Speech so far is still read; otherwise, or on a second
  // call, the reply is "cancelled".
  void Stop();

  // Call after a reply arrives, to allow the next session.
  void Finish();

 private:
  struct Session;
  std::shared_ptr<Session> session_;
};

#endif  // RUNNER_SPEECH_LISTENER_H_
