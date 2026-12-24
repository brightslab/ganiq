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

// Recognises one sentence with Windows' offline recogniser. The work runs on
// its own thread, and the reply is posted to |window| as |message| with an
// owned SpeechReply* in LPARAM.
class SpeechListener {
 public:
  SpeechListener();
  ~SpeechListener();

  // False when a session is already running.
  bool Start(HWND window, UINT message, const std::string& grammar_path);

  // Ends the session early; it then replies "cancelled".
  void Stop();

  // Call after a reply arrives, to allow the next session.
  void Finish();

 private:
  struct Session;
  std::shared_ptr<Session> session_;
};

#endif  // RUNNER_SPEECH_LISTENER_H_
