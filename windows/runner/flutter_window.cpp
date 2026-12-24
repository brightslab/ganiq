#include "flutter_window.h"

#include <flutter/standard_method_codec.h>

#include <optional>
#include <sstream>
#include <string>
#include <utility>

#include "flutter/generated_plugin_registrant.h"

namespace {
// From the listening thread: a SpeechReply*, or null when recording ends.
constexpr UINT kSpeechReplyMessage = WM_APP + 1;
}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetUpChannel();
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::SetUpChannel() {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "omnicalc/native",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() == "stopListening") {
      speech_.Stop();
      result->Success();
      return;
    }
    if (call.method_name() != "listen") {
      result->NotImplemented();
      return;
    }
    const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
    const std::string* grammar = nullptr;
    const std::string* hint = nullptr;
    if (args) {
      const auto it = args->find(flutter::EncodableValue("grammar"));
      if (it != args->end()) grammar = std::get_if<std::string>(&it->second);
      const auto h = args->find(flutter::EncodableValue("hint"));
      if (h != args->end()) hint = std::get_if<std::string>(&h->second);
    }
    if (!grammar) {
      result->Error("unavailable", "Missing grammar");
    } else if (!speech_.Start(GetHandle(), kSpeechReplyMessage, *grammar,
                              hint ? *hint : std::string())) {
      result->Error("cancelled", "Already listening");
    } else {
      listening_ = std::move(result);
    }
  });
}

void FlutterWindow::OnSpeechReply(std::unique_ptr<SpeechReply> reply) {
  speech_.Finish();
  if (!listening_) return;
  const auto result = std::move(listening_);
  if (reply->error.empty()) {
    // One guess per line, best first.
    flutter::EncodableList guesses;
    std::istringstream lines(reply->text);
    for (std::string line; std::getline(lines, line);) {
      guesses.emplace_back(line);
    }
    result->Success(flutter::EncodableValue(guesses));
  } else {
    result->Error(reply->error);
  }
}

void FlutterWindow::OnDestroy() {
  speech_.Stop();
  listening_ = nullptr;
  channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == kSpeechReplyMessage) {
    if (lparam == 0) {
      if (channel_) channel_->InvokeMethod("speechRecorded", nullptr);
      return 0;
    }
    OnSpeechReply(std::unique_ptr<SpeechReply>(
        reinterpret_cast<SpeechReply*>(lparam)));
    return 0;
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
