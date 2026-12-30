#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <string>
#include <thread>
#include <vector>

#include "title_bar.h"
#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Title bar colours sent from Dart (conventions/title-bar.md).
  std::unique_ptr<TitleBar> title_bar_;

  // File open requests (lib/core/platform/open_requests.dart). Requests that
  // arrive before Dart says it is ready wait in pending_.
  void Deliver();
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  std::vector<std::string> pending_;
  bool dart_ready_ = false;

  // Installed fonts for the editor font picker (system_fonts.h). Reading them
  // the first time loads hundreds of font files (0.7 s on a laptop), so it runs
  // on font_thread_, which posts the list back to this window; the requests
  // waiting for it are answered here, on the platform thread.
  void ListFonts();
  void ReplyFonts(std::unique_ptr<flutter::EncodableList> fonts);
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      fonts_channel_;
  std::vector<std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>>
      font_requests_;
  std::thread font_thread_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
