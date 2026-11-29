// Single instance (FEATURES.md O-03): when already running, hand the arguments
// (file paths) to that window and exit. Moved unchanged from
// tool/spikes/single_instance/setup.py (docs/spikes/single-instance.md, tested on Windows).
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
