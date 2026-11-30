// Single instance (FEATURES.md O-03): when already running, hand the arguments
// (file paths) to that window and exit. Moved from
// tool/spikes/single_instance/setup.py (docs/spikes/single-instance.md, tested on Windows);
// since then relative paths are made absolute before the hand-off (Absolute).
// Comments stay ASCII: MSVC builds with /WX and warns (C4819) on non-ASCII in some code pages.
#ifndef RUNNER_SINGLE_INSTANCE_H_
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

// Relative arguments are resolved against THIS launch's current directory:
// the first instance runs elsewhere. Options (starting with '-') and anything
// that fails to convert are passed unchanged. "a.txt:12" becomes
// "C:\dir\a.txt:12"; Dart strips the line suffix (open_target.dart).
inline std::string Absolute(const std::string& arg) {
  if (arg.empty() || arg[0] == '-') return arg;
  int wide_length = ::MultiByteToWideChar(CP_UTF8, 0, arg.c_str(), -1, nullptr, 0);
  if (wide_length <= 0) return arg;
  std::wstring wide(wide_length, L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, arg.c_str(), -1, wide.data(), wide_length);
  DWORD full_length = ::GetFullPathNameW(wide.c_str(), 0, nullptr, nullptr);
  if (full_length == 0) return arg;
  std::wstring full(full_length, L'\0');
  DWORD written = ::GetFullPathNameW(wide.c_str(), full_length, full.data(), nullptr);
  if (written == 0 || written >= full_length) return arg;
  full.resize(written);
  int utf8_length = ::WideCharToMultiByte(CP_UTF8, 0, full.c_str(), -1, nullptr, 0, nullptr, nullptr);
  if (utf8_length <= 1) return arg;
  std::string utf8(utf8_length - 1, '\0');
  ::WideCharToMultiByte(CP_UTF8, 0, full.c_str(), -1, utf8.data(), utf8_length, nullptr, nullptr);
  return utf8;
}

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
    payload += Absolute(arg);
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
