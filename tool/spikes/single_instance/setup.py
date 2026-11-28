"""Turn a fresh `flutter create --platforms=windows` project into the single-instance spike.

    flutter create --project-name si_spike --platforms=windows <dir>
    python tool/spikes/single_instance/setup.py <dir>
    cd <dir> && flutter build windows --release
    pwsh tool/spikes/single_instance/run.ps1 -Exe <dir>/build/windows/x64/runner/Release/si_spike.exe

The runner decides before the engine starts: a second process hands its
arguments to the first one's window (WM_COPYDATA) and exits.
"""
import sys
from pathlib import Path

root = Path(sys.argv[1])


def patch(rel, old, new):
    path = root / rel
    text = path.read_text(encoding="utf-8")
    if text.count(old) != 1:
        sys.exit(f"{rel}: expected exactly one {old!r}")
    path.write_text(text.replace(old, new), encoding="utf-8")


(root / "windows/runner/single_instance.h").write_text(r'''#ifndef RUNNER_SINGLE_INSTANCE_H_
#define RUNNER_SINGLE_INSTANCE_H_

#include <windows.h>

#include <string>
#include <vector>

namespace single_instance {

// Marks our top-level window; window titles change with the open document.
constexpr const wchar_t* kWindowProperty = L"art.zoomon.daylightnotebook.main";
constexpr const wchar_t* kMutexName = L"Local\\art.zoomon.daylightnotebook.instance";
constexpr ULONG_PTR kOpenFiles = 0x444E4F46;  // "DNOF"

struct Search {
  HWND found = nullptr;
};

inline BOOL CALLBACK FindMarked(HWND window, LPARAM param) {
  if (::GetPropW(window, kWindowProperty) != nullptr) {
    reinterpret_cast<Search*>(param)->found = window;
    return FALSE;
  }
  return TRUE;
}

// True when another instance took over the arguments and this one must exit.
inline bool HandOff(const std::vector<std::string>& args) {
  // Held until the process exits.
  ::CreateMutexW(nullptr, FALSE, kMutexName);
  if (::GetLastError() != ERROR_ALREADY_EXISTS) return false;

  // The first instance may still be creating its window.
  Search search;
  for (int i = 0; i < 500 && search.found == nullptr; ++i) {
    ::EnumWindows(FindMarked, reinterpret_cast<LPARAM>(&search));
    if (search.found == nullptr) ::Sleep(10);
  }
  if (search.found == nullptr) return false;  // stuck or dying: start normally

  std::string payload;
  for (const auto& arg : args) {
    payload += arg;
    payload += '\0';
  }
  COPYDATASTRUCT data = {};
  data.dwData = kOpenFiles;
  data.cbData = static_cast<DWORD>(payload.size());
  data.lpData = payload.empty() ? nullptr : payload.data();

  DWORD process = 0;
  ::GetWindowThreadProcessId(search.found, &process);
  ::AllowSetForegroundWindow(process);
  DWORD_PTR result = 0;
  return ::SendMessageTimeoutW(search.found, WM_COPYDATA, 0,
                               reinterpret_cast<LPARAM>(&data),
                               SMTO_ABORTIFHUNG, 5000, &result) != 0 &&
         result == TRUE;
}

}  // namespace single_instance

#endif  // RUNNER_SINGLE_INSTANCE_H_
''', encoding="utf-8")

patch("windows/runner/main.cpp", '#include "utils.h"', '#include "utils.h"\n#include "single_instance.h"')
patch("windows/runner/main.cpp",
      "  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));",
      """  if (single_instance::HandOff(command_line_arguments)) {
    ::CoUninitialize();
    return EXIT_SUCCESS;
  }

  project.set_impeller_switch(flutter::ImpellerSwitch::Disabled);
  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));""")

patch("windows/runner/flutter_window.h", "#include <memory>", """#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <string>
#include <vector>""")
patch("windows/runner/flutter_window.h",
      "  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;",
      """  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Requests that arrive before Dart says it is ready wait here.
  void Deliver();
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  std::vector<std::string> pending_;
  bool dart_ready_ = false;""")

patch("windows/runner/flutter_window.cpp", '#include "flutter/generated_plugin_registrant.h"',
      '#include "flutter/generated_plugin_registrant.h"\n#include "single_instance.h"')
patch("windows/runner/flutter_window.cpp", "  SetChildContent(flutter_controller_->view()->GetNativeWindow());",
      """  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "spike/open",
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
  ::SetPropW(GetHandle(), single_instance::kWindowProperty,
             reinterpret_cast<HANDLE>(1));""")
patch("windows/runner/flutter_window.cpp", "void FlutterWindow::OnDestroy() {",
      """void FlutterWindow::Deliver() {
  if (!dart_ready_ || pending_.empty()) return;
  flutter::EncodableList list;
  for (auto& item : pending_) list.emplace_back(std::move(item));
  pending_.clear();
  channel_->InvokeMethod(
      "open", std::make_unique<flutter::EncodableValue>(std::move(list)));
}

void FlutterWindow::OnDestroy() {
  ::RemovePropW(GetHandle(), single_instance::kWindowProperty);
  channel_ = nullptr;""")
patch("windows/runner/flutter_window.cpp", "  // Give Flutter, including plugins, an opportunity to handle window messages.",
      """  if (message == WM_COPYDATA) {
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

  // Give Flutter, including plugins, an opportunity to handle window messages.""")

(root / "lib/main.dart").write_text(r"""import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Appends one JSON line per batch of paths to %SPIKE_LOG%.
void log(String source, List<String> paths) {
  final file = Platform.environment['SPIKE_LOG'];
  if (file == null) return;
  File(file).writeAsStringSync(
      '${jsonEncode({'at': DateTime.now().millisecondsSinceEpoch, 'pid': pid, 'source': source, 'paths': paths})}\n',
      mode: FileMode.append, flush: true);
}

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('spike/open');
  final opened = ValueNotifier<List<String>>([...args]);
  channel.setMethodCallHandler((call) async {
    final paths = (call.arguments as List).cast<String>();
    log('handoff', paths);
    opened.value = [...opened.value, ...paths];
  });
  log('args', args);
  runApp(MaterialApp(
    home: Scaffold(
      body: ValueListenableBuilder(
        valueListenable: opened,
        builder: (context, value, _) => ListView(children: [for (final p in value) Text(p)]),
      ),
    ),
  ));
  await channel.invokeMethod<void>('ready');
}
""", encoding="utf-8")
(root / "test/widget_test.dart").unlink(missing_ok=True)
print("spike applied to", root)
