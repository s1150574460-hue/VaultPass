#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

namespace {

// Hands foreground rights to the running instance and lets it show itself via
// its own ShowMainWindow path (placement restore + Flutter view refresh).
// Showing the HWND directly from this process bypasses that logic and can
// leave a blank white window while the first instance is still starting.
void WakeExistingInstance(HWND existing) {
  DWORD pid = 0;
  ::GetWindowThreadProcessId(existing, &pid);
  if (pid != 0) {
    ::AllowSetForegroundWindow(pid);
  }
  ::PostMessageW(existing, FlutterWindow::kWmWakeInstance, 0, 0);
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Enforce single-instance mutex to prevent concurrent `.vpx` file conflicts.
  HANDLE single_instance_mutex = ::CreateMutexW(
      nullptr, TRUE, L"Local\\VaultPass_SingleInstance_Mutex_v1");
  const DWORD mutex_err = ::GetLastError();
  if (single_instance_mutex == nullptr) {
    if (mutex_err == ERROR_ACCESS_DENIED) {
      HWND existing =
          ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"VaultPass");
      if (existing != nullptr) {
        WakeExistingInstance(existing);
      }
    }
    ::OutputDebugStringA(
        "VaultPass: Failed to create single-instance mutex; aborting.\n");
    return EXIT_FAILURE;
  }
  if (mutex_err == ERROR_ALREADY_EXISTS) {
    HWND existing =
        ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"VaultPass");
    if (existing != nullptr) {
      WakeExistingInstance(existing);
    }
    ::CloseHandle(single_instance_mutex);
    return EXIT_SUCCESS;
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  const bool com_initialized =
      SUCCEEDED(::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED));

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  bool start_minimized = false;
  for (const auto& arg : command_line_arguments) {
    if (arg == "--autostart" || arg == "--minimized") {
      start_minimized = true;
      break;
    }
  }

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project, start_minimized);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"VaultPass", origin, size)) {
    if (com_initialized) {
      ::CoUninitialize();
    }
    ::ReleaseMutex(single_instance_mutex);
    ::CloseHandle(single_instance_mutex);
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  if (com_initialized) {
    ::CoUninitialize();
  }
  ::ReleaseMutex(single_instance_mutex);
  ::CloseHandle(single_instance_mutex);
  return EXIT_SUCCESS;
}
