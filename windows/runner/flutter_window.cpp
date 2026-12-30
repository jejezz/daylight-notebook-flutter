#include "flutter_window.h"

#include <optional>

#include "flutter/generated_plugin_registrant.h"
#include "single_instance.h"
#include "system_fonts.h"

namespace {

// Posted by the font thread: lparam owns the flutter::EncodableList.
constexpr UINT kFontsListed = WM_APP + 0x444E;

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
  title_bar_ = std::make_unique<TitleBar>(
      flutter_controller_->engine()->messenger(), GetHandle());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "art.zoomon.daylightnotebook/open",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() == "ready") {
      dart_ready_ = true;
      result->Success();
      Deliver();
    } else {
      result->NotImplemented();
    }
  });
  fonts_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "art.zoomon.daylightnotebook/fonts",
          &flutter::StandardMethodCodec::GetInstance());
  fonts_channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        if (call.method_name() == "list") {
          font_requests_.push_back(std::move(result));
          ListFonts();
        } else {
          result->NotImplemented();
        }
      });
  // Lets a second launch find this window (titles change with the document).
  ::SetPropW(GetHandle(), single_instance::kWindowProperty,
             reinterpret_cast<HANDLE>(1));

  // The window is shown from Dart once it is placed (window_manager); see
  // conventions/window-placement.md §5.
  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::ListFonts() {
  if (font_thread_.joinable()) return;  // Already reading.
  HWND window = GetHandle();
  font_thread_ = std::thread([window]() {
    auto fonts = std::make_unique<flutter::EncodableList>(ListSystemFonts());
    if (::PostMessageW(window, kFontsListed, 0,
                       reinterpret_cast<LPARAM>(fonts.get()))) {
      fonts.release();
    }
  });
}

void FlutterWindow::ReplyFonts(std::unique_ptr<flutter::EncodableList> fonts) {
  if (font_thread_.joinable()) font_thread_.join();
  const flutter::EncodableValue value(std::move(*fonts));
  for (auto& request : font_requests_) request->Success(value);
  font_requests_.clear();
}

void FlutterWindow::Deliver() {
  if (!dart_ready_ || pending_.empty()) return;
  flutter::EncodableList list;
  for (auto& item : pending_) list.emplace_back(std::move(item));
  pending_.clear();
  channel_->InvokeMethod(
      "open", std::make_unique<flutter::EncodableValue>(std::move(list)));
}

void FlutterWindow::OnDestroy() {
  ::RemovePropW(GetHandle(), single_instance::kWindowProperty);
  channel_ = nullptr;
  if (font_thread_.joinable()) font_thread_.join();
  font_requests_.clear();
  fonts_channel_ = nullptr;
  title_bar_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Before anything that may consume the message (plugins included).
  if (title_bar_) {
    title_bar_->HandleMessage(message, wparam);
  }

  if (message == kFontsListed) {
    ReplyFonts(std::unique_ptr<flutter::EncodableList>(
        reinterpret_cast<flutter::EncodableList*>(lparam)));
    return 0;
  }

  // File paths handed over by a second launch (UTF-8, NUL separated).
  if (message == WM_COPYDATA) {
    auto* data = reinterpret_cast<COPYDATASTRUCT*>(lparam);
    if (data != nullptr && data->dwData == single_instance::kOpenFiles) {
      const char* p = static_cast<const char*>(data->lpData);
      const char* end = p + data->cbData;
      while (p < end) {
        const size_t length = strnlen(p, end - p);
        pending_.emplace_back(p, length);
        p += length + 1;
      }
      if (::IsIconic(hwnd)) ::ShowWindow(hwnd, SW_RESTORE);
      ::SetForegroundWindow(hwnd);
      Deliver();
      return TRUE;
    }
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
