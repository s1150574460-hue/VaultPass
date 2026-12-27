#include "flutter_window.h"

#include <dwmapi.h>
#include <flutter_windows.h>
#include <wtsapi32.h>

#include <algorithm>
#include <cstdint>
#include <optional>

#include <flutter/standard_method_codec.h>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"
#include "windows_tpm_keystore.h"

#ifndef WDA_EXCLUDEFROMCAPTURE
#define WDA_EXCLUDEFROMCAPTURE 0x00000011
#endif

#ifndef MOD_NOREPEAT
#define MOD_NOREPEAT 0x4000
#endif

#ifndef DWMWA_CLOAK
#define DWMWA_CLOAK 13
#endif

namespace {

constexpr UINT kWmTrayCallback = WM_APP + 101;
constexpr UINT kWmWakeInstance = FlutterWindow::kWmWakeInstance;
constexpr UINT kWmIpcQueue = WM_APP + 103;
constexpr UINT kWmInstallerExit = WM_APP + 104;
constexpr int kAssistantHotkeyId = 1;
constexpr UINT_PTR kTrayCmdShowMain = 1001;
constexpr UINT_PTR kTrayCmdAssistant = 1002;
constexpr UINT_PTR kTrayCmdLock = 1003;
constexpr UINT_PTR kTrayCmdExit = 1004;
constexpr UINT_PTR kTrayRetryTimerId = 2001;
constexpr UINT_PTR kPendingShowFallbackTimerId = 2002;
constexpr int kMaxTrayRetryCount = 20;
constexpr const wchar_t kWindowPlacementRegKey[] = L"Software\\VaultPass";
constexpr const wchar_t kRegValMainLeft[] = L"MainWindowLeft";
constexpr const wchar_t kRegValMainTop[] = L"MainWindowTop";
constexpr const wchar_t kRegValMainRight[] = L"MainWindowRight";
constexpr const wchar_t kRegValMainBottom[] = L"MainWindowBottom";
constexpr const wchar_t kRegValMainMaximized[] = L"MainWindowMaximized";
constexpr int kMinPersistedWidth = 480;
constexpr int kMinPersistedHeight = 360;
constexpr int kMinPersistedCoord = -32768;
constexpr int kMaxPersistedCoord = 32768;
constexpr int kMaxPersistedDimension = 32768;

bool ReadRegInt32(HKEY hkey, const wchar_t* name, int32_t* out_value) {
  DWORD type = 0;
  DWORD raw = 0;
  DWORD size = sizeof(raw);
  const LSTATUS status = ::RegQueryValueExW(
      hkey, name, nullptr, &type, reinterpret_cast<BYTE*>(&raw), &size);
  if (status != ERROR_SUCCESS || type != REG_DWORD || size != sizeof(raw)) {
    return false;
  }
  *out_value = static_cast<int32_t>(raw);
  return true;
}

void WriteRegInt32(HKEY hkey, const wchar_t* name, int32_t value) {
  const DWORD raw = static_cast<DWORD>(value);
  ::RegSetValueExW(hkey, name, 0, REG_DWORD,
                   reinterpret_cast<const BYTE*>(&raw), sizeof(raw));
}

void FillMonitorWorkArea(HMONITOR monitor, RECT* out_work) {
  MONITORINFO mi{};
  mi.cbSize = sizeof(MONITORINFO);
  if (monitor != nullptr && ::GetMonitorInfoW(monitor, &mi)) {
    *out_work = mi.rcWork;
    return;
  }
  if (!::SystemParametersInfoW(SPI_GETWORKAREA, 0, out_work, 0)) {
    *out_work = {0, 0, std::max(800, ::GetSystemMetrics(SM_CXSCREEN)),
                 std::max(600, ::GetSystemMetrics(SM_CYSCREEN))};
  }
}

bool ReadBoolArg(const flutter::EncodableMap* args, const char* key,
                 bool fallback) {
  if (!args) return fallback;
  auto it = args->find(flutter::EncodableValue(key));
  if (it != args->end()) {
    if (const auto* b = std::get_if<bool>(&it->second)) {
      return *b;
    }
  }
  return fallback;
}

const std::string* FindStringArg(const flutter::EncodableMap* args,
                                 const char* key) {
  if (!args) return nullptr;
  auto it = args->find(flutter::EncodableValue(key));
  if (it != args->end()) {
    return std::get_if<std::string>(&it->second);
  }
  return nullptr;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project,
                             bool start_minimized)
    : project_(project),
      window_visible_(!start_minimized),
      start_minimized_(start_minimized),
      allow_window_show_(false) {}

FlutterWindow::~FlutterWindow() {}

void FlutterWindow::ApplyScreenCaptureProtection(bool enabled) {
  desired_capture_protection_ = enabled;
  SyncScreenCaptureProtection();
}

void FlutterWindow::SyncScreenCaptureProtection() {
  HWND hwnd = GetHandle();
  if (!hwnd || !::IsWindowVisible(hwnd)) return;
  if (desired_capture_protection_ == applied_capture_protection_) return;
  BOOL ok = FALSE;
  if (desired_capture_protection_) {
    ok = ::SetWindowDisplayAffinity(hwnd, WDA_EXCLUDEFROMCAPTURE);
    if (!ok) {
      ok = ::SetWindowDisplayAffinity(hwnd, WDA_MONITOR);
    }
  } else {
    ok = ::SetWindowDisplayAffinity(hwnd, WDA_NONE);
  }
  if (ok) {
    applied_capture_protection_ = desired_capture_protection_;
  }
}

void FlutterWindow::SetWindowCloaked(bool cloaked) {
  HWND hwnd = GetHandle();
  if (!hwnd || window_cloaked_ == cloaked) return;
  BOOL value = cloaked ? TRUE : FALSE;
  ::DwmSetWindowAttribute(hwnd, DWMWA_CLOAK, &value, sizeof(value));
  window_cloaked_ = cloaked;
}

void FlutterWindow::RefreshFlutterViewAfterShow() {
  HWND hwnd = GetHandle();
  if (!hwnd) return;
  if (flutter_controller_ && flutter_controller_->view()) {
    HWND child = flutter_controller_->view()->GetNativeWindow();
    if (child) {
      RECT frame = GetClientArea();
      const int w =
          static_cast<int>(std::max<LONG>(0, frame.right - frame.left));
      const int h =
          static_cast<int>(std::max<LONG>(0, frame.bottom - frame.top));
      ::MoveWindow(child, frame.left, frame.top, w, h, TRUE);
      if (!::IsWindowVisible(child)) {
        ::ShowWindow(child, SW_SHOWNA);
      }
    }
  }
  if (flutter_controller_) {
    flutter_controller_->ForceRedraw();
  }
  ::RedrawWindow(hwnd, nullptr, nullptr,
                 RDW_INVALIDATE | RDW_UPDATENOW | RDW_ALLCHILDREN);
}

void FlutterWindow::CompleteFirstFrameOrPendingShow() {
  if (first_frame_rendered_) return;
  first_frame_rendered_ = true;
  HWND hwnd = GetHandle();
  if (hwnd) {
    ::KillTimer(hwnd, kPendingShowFallbackTimerId);
  }

  if (pending_show_assistant_) {
    pending_show_assistant_ = false;
    pending_show_main_ = false;
    SetAssistantMode(true, false);
    return;
  }
  if (pending_show_main_) {
    pending_show_main_ = false;
    ShowMainWindow();
    return;
  }

  if (start_minimized_) {
    SaveNormalPlacement();
    allow_window_show_ = false;
    SetWindowCloaked(true);
    if (hwnd && ::IsWindowVisible(hwnd)) {
      ::ShowWindow(hwnd, SW_HIDE);
    }
    window_visible_ = false;
    if (windows_channel_) {
      windows_channel_->InvokeMethod(
          "onWindowVisibilityChanged",
          std::make_unique<flutter::EncodableValue>(false));
    }
    TrimWorkingSet();
  } else {
    allow_window_show_ = true;
    const int show_cmd =
        (!has_ever_shown_ && start_maximized_) ? SW_SHOWMAXIMIZED
                                               : SW_SHOWNORMAL;
    start_maximized_ = false;
    if (show_cmd == SW_SHOWMAXIMIZED) {
      if (hwnd) {
        ::ShowWindow(hwnd, SW_SHOWMAXIMIZED);
      } else {
        this->Show();
      }
    } else {
      this->Show();
      if (hwnd && (::IsIconic(hwnd) || !::IsWindowVisible(hwnd))) {
        ::ShowWindow(hwnd, SW_SHOWNORMAL);
      }
    }
    has_ever_shown_ = true;
    SyncScreenCaptureProtection();
    SetWindowCloaked(false);
    RefreshFlutterViewAfterShow();
    NotifyWindowVisibility(true);
  }
}

void FlutterWindow::InitSystemTray() {
  HWND hwnd = GetHandle();
  if (!hwnd || tray_added_) return;

  ZeroMemory(&tray_icon_, sizeof(tray_icon_));
  tray_icon_.cbSize = sizeof(NOTIFYICONDATAW);
  tray_icon_.hWnd = hwnd;
  tray_icon_.uID = 1;
  tray_icon_.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP;
  tray_icon_.uCallbackMessage = kWmTrayCallback;
  tray_icon_.hIcon =
      ::LoadIconW(::GetModuleHandleW(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON));
  wcscpy_s(tray_icon_.szTip, L"VaultPass");
  tray_added_ = ::Shell_NotifyIconW(NIM_ADD, &tray_icon_) != FALSE;
}

void FlutterWindow::RemoveSystemTray() {
  if (!tray_added_) return;
  ::Shell_NotifyIconW(NIM_DELETE, &tray_icon_);
  tray_added_ = false;
}

void FlutterWindow::ShowTrayMenu() {
  HWND hwnd = GetHandle();
  if (!hwnd) return;

  HMENU menu = ::CreatePopupMenu();
  if (!menu) return;

  ::AppendMenuW(menu, MF_STRING, kTrayCmdShowMain,
                tray_label_show_main_.c_str());
  ::AppendMenuW(menu, MF_STRING, kTrayCmdAssistant,
                tray_label_assistant_.c_str());
  ::AppendMenuW(menu, MF_STRING, kTrayCmdLock, tray_label_lock_.c_str());
  ::AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  ::AppendMenuW(menu, MF_STRING, kTrayCmdExit, tray_label_exit_.c_str());

  POINT pt{};
  ::GetCursorPos(&pt);
  ::SetForegroundWindow(hwnd);
  const UINT cmd = ::TrackPopupMenu(
      menu, TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_NONOTIFY, pt.x, pt.y, 0, hwnd,
      nullptr);
  ::PostMessageW(hwnd, WM_NULL, 0, 0);
  ::DestroyMenu(menu);

  switch (cmd) {
    case kTrayCmdShowMain:
      ShowMainWindow();
      break;
    case kTrayCmdAssistant:
      SetAssistantMode(true, false);
      break;
    case kTrayCmdLock:
      if (windows_channel_) {
        windows_channel_->InvokeMethod("onTrayLockRequested", nullptr);
      }
      break;
    case kTrayCmdExit:
      allow_real_close_ = true;
      ::PostMessageW(hwnd, WM_CLOSE, 0, 0);
      break;
  }
}

bool FlutterWindow::SetAssistantHotkeyEnabled(bool enabled) {
  HWND hwnd = GetHandle();
  if (!hwnd && !enabled) {
    hwnd = cached_hwnd_;
  }
  if (!hwnd) return false;
  if (enabled) {
    if (hotkey_registered_) return true;
    hotkey_registered_ =
        ::RegisterHotKey(hwnd, kAssistantHotkeyId,
                         MOD_CONTROL | MOD_ALT | MOD_NOREPEAT, 'V') != FALSE;
    return hotkey_registered_;
  }
  if (hotkey_registered_) {
    ::UnregisterHotKey(hwnd, kAssistantHotkeyId);
    hotkey_registered_ = false;
  }
  return true;
}

void FlutterWindow::NotifyWindowVisibility(bool visible) {
  if (window_visible_ == visible) return;
  window_visible_ = visible;
  if (windows_channel_) {
    windows_channel_->InvokeMethod(
        "onWindowVisibilityChanged",
        std::make_unique<flutter::EncodableValue>(visible));
  }
}

void FlutterWindow::TrimWorkingSet() {
  ::SetProcessWorkingSetSize(::GetCurrentProcess(), static_cast<SIZE_T>(-1),
                             static_cast<SIZE_T>(-1));
}

bool FlutterWindow::LoadPersistedNormalPlacement(RECT* out_rect,
                                                 bool* out_maximized) {
  if (!out_rect || !out_maximized) return false;
  HKEY hkey = nullptr;
  const LSTATUS status = ::RegOpenKeyExW(
      HKEY_CURRENT_USER, kWindowPlacementRegKey, 0, KEY_QUERY_VALUE, &hkey);
  if (status != ERROR_SUCCESS || hkey == nullptr) {
    return false;
  }

  int32_t left = 0;
  int32_t top = 0;
  int32_t right = 0;
  int32_t bottom = 0;
  int32_t maximized = 0;
  const bool ok = ReadRegInt32(hkey, kRegValMainLeft, &left) &&
                  ReadRegInt32(hkey, kRegValMainTop, &top) &&
                  ReadRegInt32(hkey, kRegValMainRight, &right) &&
                  ReadRegInt32(hkey, kRegValMainBottom, &bottom);
  ReadRegInt32(hkey, kRegValMainMaximized, &maximized);
  ::RegCloseKey(hkey);

  if (!ok) return false;
  if (left < kMinPersistedCoord || left > kMaxPersistedCoord ||
      top < kMinPersistedCoord || top > kMaxPersistedCoord ||
      right < kMinPersistedCoord || right > kMaxPersistedCoord ||
      bottom < kMinPersistedCoord || bottom > kMaxPersistedCoord) {
    return false;
  }
  const int64_t w = static_cast<int64_t>(right) - static_cast<int64_t>(left);
  const int64_t h = static_cast<int64_t>(bottom) - static_cast<int64_t>(top);
  if (w < kMinPersistedWidth || h < kMinPersistedHeight ||
      w > kMaxPersistedDimension || h > kMaxPersistedDimension) {
    return false;
  }

  out_rect->left = static_cast<LONG>(left);
  out_rect->top = static_cast<LONG>(top);
  out_rect->right = static_cast<LONG>(right);
  out_rect->bottom = static_cast<LONG>(bottom);
  *out_maximized = (maximized != 0);
  return true;
}

void FlutterWindow::PersistNormalPlacement() {
  if (!has_ever_shown_ || !has_normal_screen_rect_) return;
  const int64_t w = static_cast<int64_t>(last_normal_screen_rect_.right) -
                    static_cast<int64_t>(last_normal_screen_rect_.left);
  const int64_t h = static_cast<int64_t>(last_normal_screen_rect_.bottom) -
                    static_cast<int64_t>(last_normal_screen_rect_.top);
  if (w < kMinPersistedWidth || h < kMinPersistedHeight ||
      w > kMaxPersistedDimension || h > kMaxPersistedDimension) {
    return;
  }
  if (!has_persisted_placement_ && !normal_maximized_ &&
      ::EqualRect(&last_normal_screen_rect_, &initial_centered_rect_)) {
    return;
  }
  if (has_persisted_placement_ &&
      normal_maximized_ == last_persisted_maximized_ &&
      ::EqualRect(&last_normal_screen_rect_, &last_persisted_rect_)) {
    return;
  }

  HKEY hkey = nullptr;
  const LSTATUS status = ::RegCreateKeyExW(
      HKEY_CURRENT_USER, kWindowPlacementRegKey, 0, nullptr,
      REG_OPTION_NON_VOLATILE, KEY_SET_VALUE, nullptr, &hkey, nullptr);
  if (status != ERROR_SUCCESS || hkey == nullptr) {
    return;
  }
  WriteRegInt32(hkey, kRegValMainLeft,
                static_cast<int32_t>(last_normal_screen_rect_.left));
  WriteRegInt32(hkey, kRegValMainTop,
                static_cast<int32_t>(last_normal_screen_rect_.top));
  WriteRegInt32(hkey, kRegValMainRight,
                static_cast<int32_t>(last_normal_screen_rect_.right));
  WriteRegInt32(hkey, kRegValMainBottom,
                static_cast<int32_t>(last_normal_screen_rect_.bottom));
  WriteRegInt32(hkey, kRegValMainMaximized, normal_maximized_ ? 1 : 0);
  ::RegCloseKey(hkey);

  last_persisted_rect_ = last_normal_screen_rect_;
  last_persisted_maximized_ = normal_maximized_;
  has_persisted_placement_ = true;
}

void FlutterWindow::ApplyInitialMainWindowPlacement() {
  HWND hwnd = GetHandle();
  if (!hwnd) return;

  int x = 0;
  int y = 0;
  int width = 1280;
  int height = 720;
  RECT saved_rect{};
  bool saved_max = false;

  if (LoadPersistedNormalPlacement(&saved_rect, &saved_max)) {
    HMONITOR monitor =
        ::MonitorFromRect(&saved_rect, MONITOR_DEFAULTTONEAREST);
    RECT work{};
    FillMonitorWorkArea(monitor, &work);
    const int work_w = std::max(1, static_cast<int>(work.right - work.left));
    const int work_h = std::max(1, static_cast<int>(work.bottom - work.top));
    const int min_w = std::min(kMinPersistedWidth, work_w);
    const int min_h = std::min(kMinPersistedHeight, work_h);
    const int saved_w = static_cast<int>(saved_rect.right - saved_rect.left);
    const int saved_h = static_cast<int>(saved_rect.bottom - saved_rect.top);
    width = std::clamp(saved_w, min_w, work_w);
    height = std::clamp(saved_h, min_h, work_h);
    const int max_x =
        std::max(static_cast<int>(work.left), static_cast<int>(work.right) - width);
    const int max_y =
        std::max(static_cast<int>(work.top), static_cast<int>(work.bottom) - height);
    x = std::clamp(static_cast<int>(saved_rect.left),
                   static_cast<int>(work.left), max_x);
    y = std::clamp(static_cast<int>(saved_rect.top),
                   static_cast<int>(work.top), max_y);
    start_maximized_ = saved_max;
    normal_maximized_ = saved_max;
  } else {
    POINT cursor{};
    HMONITOR monitor = nullptr;
    if (::GetCursorPos(&cursor)) {
      monitor = ::MonitorFromPoint(cursor, MONITOR_DEFAULTTONEAREST);
    }
    if (monitor == nullptr) {
      const POINT origin{0, 0};
      monitor = ::MonitorFromPoint(origin, MONITOR_DEFAULTTOPRIMARY);
    }
    RECT work{};
    FillMonitorWorkArea(monitor, &work);
    const UINT dpi =
        (monitor != nullptr) ? FlutterDesktopGetDpiForMonitor(monitor) : 96;
    const double scale = dpi > 0 ? static_cast<double>(dpi) / 96.0 : 1.0;

    const int work_w = std::max(1, static_cast<int>(work.right - work.left));
    const int work_h = std::max(1, static_cast<int>(work.bottom - work.top));
    width = std::min(std::max(1, static_cast<int>(1280.0 * scale)), work_w);
    height = std::min(std::max(1, static_cast<int>(720.0 * scale)), work_h);
    x = static_cast<int>(work.left) + (work_w - width) / 2;
    y = static_cast<int>(work.top) + (work_h - height) / 2;
    start_maximized_ = false;
    normal_maximized_ = false;
  }

  applying_initial_placement_ = true;
  ::SetWindowPos(hwnd, nullptr, x, y, width, height,
                 SWP_NOZORDER | SWP_NOACTIVATE);
  applying_initial_placement_ = false;

  last_normal_screen_rect_ = {static_cast<LONG>(x), static_cast<LONG>(y),
                              static_cast<LONG>(x + width),
                              static_cast<LONG>(y + height)};
  has_normal_screen_rect_ = true;
  if (saved_rect.right > saved_rect.left && saved_rect.bottom > saved_rect.top) {
    has_persisted_placement_ = true;
    last_persisted_rect_ = last_normal_screen_rect_;
    last_persisted_maximized_ = saved_max;
  } else {
    has_persisted_placement_ = false;
    initial_centered_rect_ = last_normal_screen_rect_;
    last_persisted_maximized_ = false;
  }

  WINDOWPLACEMENT wp{};
  wp.length = sizeof(WINDOWPLACEMENT);
  if (::GetWindowPlacement(hwnd, &wp)) {
    wp.showCmd = start_maximized_ ? SW_SHOWMAXIMIZED : SW_SHOWNORMAL;
    normal_placement_ = wp;
    has_saved_placement_ = true;
  }
}

void FlutterWindow::SaveNormalPlacement() {
  HWND hwnd = GetHandle();
  if (!hwnd || window_in_assistant_bounds_) return;
  if (!has_ever_shown_ && has_saved_placement_) return;
  WINDOWPLACEMENT wp{};
  wp.length = sizeof(WINDOWPLACEMENT);
  if (::GetWindowPlacement(hwnd, &wp)) {
    if (wp.showCmd == SW_HIDE) {
      wp.showCmd = SW_SHOWNORMAL;
    }
    normal_placement_ = wp;
    has_saved_placement_ = true;
    normal_maximized_ = (wp.showCmd == SW_SHOWMAXIMIZED);
  }
  if (!::IsZoomed(hwnd) && !::IsIconic(hwnd)) {
    RECT rc{};
    if (::GetWindowRect(hwnd, &rc)) {
      last_normal_screen_rect_ = rc;
      has_normal_screen_rect_ = true;
    }
  }
}

void FlutterWindow::RestoreNormalPlacement() {
  HWND hwnd = GetHandle();
  if (!hwnd) return;
  ::SetWindowPos(hwnd, HWND_NOTOPMOST, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
  if (has_saved_placement_) {
    WINDOWPLACEMENT wp = normal_placement_;
    if (wp.showCmd == SW_HIDE) {
      wp.showCmd = SW_SHOWNORMAL;
    }
    ::SetWindowPlacement(hwnd, &wp);
  }
  window_in_assistant_bounds_ = false;
}

HWND FlutterWindow::GetImeTargetWindow() {
  if (flutter_controller_ && flutter_controller_->view()) {
    HWND child = flutter_controller_->view()->GetNativeWindow();
    if (child) return child;
  }
  return GetHandle();
}

void FlutterWindow::PushEnglishImeMode() {
  HWND ime_hwnd = GetImeTargetWindow();
  SavedImeState saved{};
  if (ime_hwnd) {
    HIMC himc = ::ImmGetContext(ime_hwnd);
    if (himc) {
      saved.valid = true;
      saved.open = ::ImmGetOpenStatus(himc) != FALSE;
      saved.has_conversion =
          ::ImmGetConversionStatus(himc, &saved.conversion, &saved.sentence) !=
          FALSE;
      if (saved.has_conversion) {
        const DWORD english_conv =
            saved.conversion &
            ~static_cast<DWORD>(IME_CMODE_NATIVE | IME_CMODE_FULLSHAPE);
        ::ImmSetConversionStatus(himc, english_conv, saved.sentence);
      }
      ::ImmSetOpenStatus(himc, FALSE);
      ::ImmReleaseContext(ime_hwnd, himc);
    }
  }
  ime_stack_.push_back(saved);
}

void FlutterWindow::PopImeMode() {
  if (ime_stack_.empty()) return;
  const SavedImeState saved = ime_stack_.back();
  ime_stack_.pop_back();
  if (!saved.valid) return;

  HWND ime_hwnd = GetImeTargetWindow();
  if (!ime_hwnd) return;
  HIMC himc = ::ImmGetContext(ime_hwnd);
  if (!himc) return;
  ::ImmSetOpenStatus(himc, saved.open ? TRUE : FALSE);
  if (saved.has_conversion) {
    ::ImmSetConversionStatus(himc, saved.conversion, saved.sentence);
  }
  ::ImmReleaseContext(ime_hwnd, himc);
}

std::wstring FlutterWindow::Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return L"";
  const int wide_len = ::MultiByteToWideChar(
      CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), nullptr, 0);
  if (wide_len <= 0) return L"";
  std::wstring out(static_cast<size_t>(wide_len), L'\0');
  ::MultiByteToWideChar(
      CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), out.data(),
      wide_len);
  return out;
}

std::wstring FlutterWindow::GetCurrentExecutablePath() {
  std::wstring buf(MAX_PATH, L'\0');
  while (true) {
    const DWORD len = ::GetModuleFileNameW(
        nullptr, buf.data(), static_cast<DWORD>(buf.size()));
    if (len == 0) {
      return L"";
    }
    if (len < buf.size()) {
      buf.resize(len);
      return buf;
    }
    if (buf.size() >= 32768) {
      return L"";
    }
    buf.resize(buf.size() * 2);
  }
}

bool FlutterWindow::GetLaunchAtStartupEnabled() {
  HKEY hkey = nullptr;
  const LSTATUS open_status = ::RegOpenKeyExW(
      HKEY_CURRENT_USER,
      L"Software\\Microsoft\\Windows\\CurrentVersion\\Run", 0,
      KEY_QUERY_VALUE, &hkey);
  if (open_status != ERROR_SUCCESS || hkey == nullptr) {
    return false;
  }

  DWORD type = 0;
  DWORD cb_data = 0;
  const LSTATUS query_status = ::RegQueryValueExW(
      hkey, L"VaultPass", nullptr, &type, nullptr, &cb_data);
  ::RegCloseKey(hkey);

  if (query_status != ERROR_SUCCESS ||
      (type != REG_SZ && type != REG_EXPAND_SZ) ||
      cb_data <= sizeof(wchar_t)) {
    return false;
  }

  HKEY hkey_approved = nullptr;
  const LSTATUS approved_open = ::RegOpenKeyExW(
      HKEY_CURRENT_USER,
      L"Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\StartupApproved\\Run",
      0, KEY_QUERY_VALUE, &hkey_approved);
  if (approved_open == ERROR_SUCCESS && hkey_approved != nullptr) {
    BYTE data[32]{};
    DWORD approved_type = 0;
    DWORD approved_size = sizeof(data);
    const LSTATUS approved_query = ::RegQueryValueExW(
        hkey_approved, L"VaultPass", nullptr, &approved_type, data,
        &approved_size);
    ::RegCloseKey(hkey_approved);
    if (approved_query == ERROR_SUCCESS && approved_type == REG_BINARY &&
        approved_size >= 1 && (data[0] & 0x01) != 0) {
      return false;
    }
  }

  return true;
}

bool FlutterWindow::SetLaunchAtStartupEnabled(bool enabled) {
  if (enabled) {
    const std::wstring exe_path = GetCurrentExecutablePath();
    if (exe_path.empty()) return false;
    const std::wstring cmd = L"\"" + exe_path + L"\" --autostart";

    HKEY existing_key = nullptr;
    if (::RegOpenKeyExW(
            HKEY_CURRENT_USER,
            L"Software\\Microsoft\\Windows\\CurrentVersion\\Run", 0,
            KEY_QUERY_VALUE, &existing_key) == ERROR_SUCCESS &&
        existing_key != nullptr) {
      DWORD existing_type = 0;
      DWORD existing_bytes = 0;
      const LSTATUS size_status = ::RegQueryValueExW(
          existing_key, L"VaultPass", nullptr, &existing_type, nullptr,
          &existing_bytes);
      bool matches_cmd = false;
      if (size_status == ERROR_SUCCESS && existing_type == REG_SZ &&
          existing_bytes >= sizeof(wchar_t)) {
        std::wstring existing_val(
            static_cast<size_t>(existing_bytes / sizeof(wchar_t)), L'\0');
        DWORD read_bytes = existing_bytes;
        if (::RegQueryValueExW(
                existing_key, L"VaultPass", nullptr, &existing_type,
                reinterpret_cast<BYTE*>(existing_val.data()), &read_bytes) ==
                ERROR_SUCCESS &&
            existing_type == REG_SZ) {
          while (!existing_val.empty() && existing_val.back() == L'\0') {
            existing_val.pop_back();
          }
          matches_cmd = (existing_val == cmd);
        }
      }
      ::RegCloseKey(existing_key);

      if (matches_cmd) {
        bool is_disabled = false;
        HKEY approved_query_key = nullptr;
        if (::RegOpenKeyExW(
                HKEY_CURRENT_USER,
                L"Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\StartupApproved\\Run",
                0, KEY_QUERY_VALUE, &approved_query_key) == ERROR_SUCCESS &&
            approved_query_key != nullptr) {
          BYTE data[32]{};
          DWORD approved_type = 0;
          DWORD approved_size = sizeof(data);
          if (::RegQueryValueExW(approved_query_key, L"VaultPass", nullptr,
                                 &approved_type, data,
                                 &approved_size) == ERROR_SUCCESS &&
              approved_type == REG_BINARY && approved_size >= 1 &&
              (data[0] & 0x01) != 0) {
            is_disabled = true;
          }
          ::RegCloseKey(approved_query_key);
        }
        if (!is_disabled) {
          return true;
        }
      }
    }

    HKEY hkey = nullptr;
    const LSTATUS create_status = ::RegCreateKeyExW(
        HKEY_CURRENT_USER,
        L"Software\\Microsoft\\Windows\\CurrentVersion\\Run", 0, nullptr,
        REG_OPTION_NON_VOLATILE, KEY_SET_VALUE, nullptr, &hkey, nullptr);
    if (create_status != ERROR_SUCCESS || hkey == nullptr) {
      return false;
    }
    const DWORD cb_data =
        static_cast<DWORD>((cmd.size() + 1) * sizeof(wchar_t));
    const LSTATUS set_status = ::RegSetValueExW(
        hkey, L"VaultPass", 0, REG_SZ,
        reinterpret_cast<const BYTE*>(cmd.c_str()), cb_data);
    ::RegCloseKey(hkey);
    if (set_status != ERROR_SUCCESS) {
      return false;
    }

    HKEY hkey_approved = nullptr;
    if (::RegOpenKeyExW(
            HKEY_CURRENT_USER,
            L"Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\StartupApproved\\Run",
            0, KEY_SET_VALUE, &hkey_approved) == ERROR_SUCCESS &&
        hkey_approved != nullptr) {
      ::RegDeleteValueW(hkey_approved, L"VaultPass");
      ::RegCloseKey(hkey_approved);
    }
    return true;
  }

  bool ok = true;
  HKEY hkey = nullptr;
  const LSTATUS open_status = ::RegOpenKeyExW(
      HKEY_CURRENT_USER,
      L"Software\\Microsoft\\Windows\\CurrentVersion\\Run", 0,
      KEY_SET_VALUE, &hkey);
  if (open_status == ERROR_SUCCESS && hkey != nullptr) {
    const LSTATUS del_status = ::RegDeleteValueW(hkey, L"VaultPass");
    ::RegCloseKey(hkey);
    if (del_status != ERROR_SUCCESS && del_status != ERROR_FILE_NOT_FOUND) {
      ok = false;
    }
  } else if (open_status != ERROR_FILE_NOT_FOUND) {
    ok = false;
  }

  HKEY hkey_approved = nullptr;
  if (::RegOpenKeyExW(
          HKEY_CURRENT_USER,
          L"Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\StartupApproved\\Run",
          0, KEY_SET_VALUE, &hkey_approved) == ERROR_SUCCESS &&
      hkey_approved != nullptr) {
    ::RegDeleteValueW(hkey_approved, L"VaultPass");
    ::RegCloseKey(hkey_approved);
  }
  return ok;
}

void FlutterWindow::SetAssistantMode(bool active, bool hide_if_inactive) {
  HWND hwnd = GetHandle();
  if (!hwnd) return;

  if (active) {
    start_minimized_ = false;
    if (!first_frame_rendered_) {
      pending_show_assistant_ = true;
      pending_show_main_ = false;
      ::SetTimer(hwnd, kPendingShowFallbackTimerId, 400, nullptr);
      if (flutter_controller_) {
        flutter_controller_->ForceRedraw();
      }
      return;
    }
    pending_show_assistant_ = false;
    pending_show_main_ = false;
    ::KillTimer(hwnd, kPendingShowFallbackTimerId);

    if (!window_in_assistant_bounds_) {
      SaveNormalPlacement();
    }
    allow_window_show_ = true;
    if (::IsZoomed(hwnd) || ::IsIconic(hwnd)) {
      ::ShowWindow(hwnd, SW_RESTORE);
    }

    int x = 0;
    int y = 0;
    int width = 420;
    int height = 560;
    if (has_assistant_rect_) {
      HMONITOR monitor =
          ::MonitorFromRect(&assistant_rect_, MONITOR_DEFAULTTONEAREST);
      MONITORINFO mi{};
      mi.cbSize = sizeof(MONITORINFO);
      if (monitor == nullptr || !::GetMonitorInfoW(monitor, &mi)) {
        if (!::SystemParametersInfoW(SPI_GETWORKAREA, 0, &mi.rcWork, 0)) {
          mi.rcWork = {0, 0, std::max(800, ::GetSystemMetrics(SM_CXSCREEN)),
                       std::max(600, ::GetSystemMetrics(SM_CYSCREEN))};
        }
      }
      const int work_w =
          std::max(1, static_cast<int>(mi.rcWork.right - mi.rcWork.left));
      const int work_h =
          std::max(1, static_cast<int>(mi.rcWork.bottom - mi.rcWork.top));
      const int max_w = std::max(1, work_w - 16);
      const int max_h = std::max(1, work_h - 16);
      const int min_w = std::min(300, max_w);
      const int min_h = std::min(360, max_h);
      const int saved_w =
          static_cast<int>(assistant_rect_.right - assistant_rect_.left);
      const int saved_h =
          static_cast<int>(assistant_rect_.bottom - assistant_rect_.top);
      width = std::clamp(saved_w, min_w, max_w);
      height = std::clamp(saved_h, min_h, max_h);
      const int max_x = std::max(static_cast<int>(mi.rcWork.left),
                                 static_cast<int>(mi.rcWork.right) - width);
      const int max_y = std::max(static_cast<int>(mi.rcWork.top),
                                 static_cast<int>(mi.rcWork.bottom) - height);
      x = std::clamp(static_cast<int>(assistant_rect_.left),
                     static_cast<int>(mi.rcWork.left), max_x);
      y = std::clamp(static_cast<int>(assistant_rect_.top),
                     static_cast<int>(mi.rcWork.top), max_y);
    } else {
      HMONITOR monitor = ::MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
      MONITORINFO mi{};
      mi.cbSize = sizeof(MONITORINFO);
      if (monitor == nullptr || !::GetMonitorInfoW(monitor, &mi)) {
        if (!::SystemParametersInfoW(SPI_GETWORKAREA, 0, &mi.rcWork, 0)) {
          mi.rcWork = {0, 0, std::max(800, ::GetSystemMetrics(SM_CXSCREEN)),
                       std::max(600, ::GetSystemMetrics(SM_CYSCREEN))};
        }
      }
      const UINT dpi =
          (monitor != nullptr) ? FlutterDesktopGetDpiForMonitor(monitor) : 96;
      const double scale = dpi > 0 ? static_cast<double>(dpi) / 96.0 : 1.0;

      const int work_w =
          std::max(1, static_cast<int>(mi.rcWork.right - mi.rcWork.left));
      const int work_h =
          std::max(1, static_cast<int>(mi.rcWork.bottom - mi.rcWork.top));
      const int max_w = std::max(1, work_w - 16);
      const int max_h = std::max(1, work_h - 16);
      width = std::clamp(static_cast<int>(420.0 * scale), 1, max_w);
      height = std::clamp(static_cast<int>(560.0 * scale), 1, max_h);
      const int margin = static_cast<int>(18.0 * scale);
      const int max_x = std::max(static_cast<int>(mi.rcWork.left),
                                 static_cast<int>(mi.rcWork.right) - width);
      const int max_y = std::max(static_cast<int>(mi.rcWork.top),
                                 static_cast<int>(mi.rcWork.bottom) - height);
      x = std::clamp(static_cast<int>(mi.rcWork.right) - width - margin,
                     static_cast<int>(mi.rcWork.left), max_x);
      y = std::clamp(static_cast<int>(mi.rcWork.top) + margin,
                     static_cast<int>(mi.rcWork.top), max_y);
    }

    ::SetWindowPos(hwnd, HWND_TOPMOST, x, y, width, height, SWP_SHOWWINDOW);
    ::ShowWindow(hwnd, SW_SHOW);
    if (!has_ever_shown_ && (::IsIconic(hwnd) || !::IsWindowVisible(hwnd))) {
      ::ShowWindow(hwnd, SW_SHOW);
    }
    has_ever_shown_ = true;
    SyncScreenCaptureProtection();
    SetWindowCloaked(false);
    ::SetForegroundWindow(hwnd);
    RefreshFlutterViewAfterShow();
    in_assistant_mode_ = true;
    window_in_assistant_bounds_ = true;
    NotifyWindowVisibility(true);

    if (windows_channel_) {
      windows_channel_->InvokeMethod(
          "onAssistantModeChanged",
          std::make_unique<flutter::EncodableValue>(true));
    }
    return;
  }

  if (window_in_assistant_bounds_) {
    RECT rc{};
    if (::GetWindowRect(hwnd, &rc)) {
      assistant_rect_ = rc;
      has_assistant_rect_ = true;
    }
  }

  in_assistant_mode_ = false;
  ::SetWindowPos(hwnd, HWND_NOTOPMOST, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);

  if (hide_if_inactive) {
    allow_window_show_ = false;
    SetWindowCloaked(true);
    if (::IsWindowVisible(hwnd)) {
      ::ShowWindow(hwnd, SW_HIDE);
    }
    NotifyWindowVisibility(false);
    TrimWorkingSet();
  } else {
    allow_window_show_ = true;
    RestoreNormalPlacement();
    ::ShowWindow(hwnd, SW_SHOW);
    has_ever_shown_ = true;
    SyncScreenCaptureProtection();
    SetWindowCloaked(false);
    ::SetForegroundWindow(hwnd);
    RefreshFlutterViewAfterShow();
    NotifyWindowVisibility(true);
  }

  if (windows_channel_) {
    windows_channel_->InvokeMethod(
        "onAssistantModeChanged",
        std::make_unique<flutter::EncodableValue>(false));
  }
}

void FlutterWindow::ToggleAssistantMode() {
  HWND hwnd = GetHandle();
  if (!hwnd) return;
  if (in_assistant_mode_ && ::IsWindowVisible(hwnd)) {
    SetAssistantMode(false, true);
  } else {
    SetAssistantMode(true, false);
  }
}

void FlutterWindow::ShowMainWindow() {
  HWND hwnd = GetHandle();
  if (!hwnd) return;
  start_minimized_ = false;
  if (!first_frame_rendered_) {
    pending_show_main_ = true;
    pending_show_assistant_ = false;
    ::SetTimer(hwnd, kPendingShowFallbackTimerId, 400, nullptr);
    if (flutter_controller_) {
      flutter_controller_->ForceRedraw();
    }
    return;
  }
  pending_show_main_ = false;
  pending_show_assistant_ = false;
  ::KillTimer(hwnd, kPendingShowFallbackTimerId);

  if (in_assistant_mode_) {
    SetAssistantMode(false, false);
    return;
  }
  allow_window_show_ = true;
  if (window_in_assistant_bounds_) {
    RestoreNormalPlacement();
  }
  const bool was_visible = ::IsWindowVisible(hwnd) != FALSE;
  if (::IsIconic(hwnd)) {
    ::ShowWindow(hwnd, SW_RESTORE);
  } else if (!has_ever_shown_) {
    const int show_cmd = start_maximized_ ? SW_SHOWMAXIMIZED : SW_SHOWNORMAL;
    start_maximized_ = false;
    ::ShowWindow(hwnd, show_cmd);
  } else {
    ::ShowWindow(hwnd, SW_SHOW);
  }
  if (!has_ever_shown_ && (::IsIconic(hwnd) || !::IsWindowVisible(hwnd))) {
    ::ShowWindow(hwnd, SW_SHOWNORMAL);
  }
  has_ever_shown_ = true;
  SyncScreenCaptureProtection();
  SetWindowCloaked(false);
  ::SetForegroundWindow(hwnd);
  if (flutter_controller_ && flutter_controller_->view() &&
      ::GetForegroundWindow() == hwnd) {
    HWND child = flutter_controller_->view()->GetNativeWindow();
    if (child) {
      ::SetFocus(child);
    }
  }
  if (!was_visible) {
    RefreshFlutterViewAfterShow();
  } else if (flutter_controller_) {
    flutter_controller_->ForceRedraw();
  }
  NotifyWindowVisibility(true);
}

void FlutterWindow::HideToTray() {
  HWND hwnd = GetHandle();
  if (!hwnd) return;
  pending_show_main_ = false;
  pending_show_assistant_ = false;
  ::KillTimer(hwnd, kPendingShowFallbackTimerId);
  if (in_assistant_mode_) {
    SetAssistantMode(false, true);
  } else {
    SaveNormalPlacement();
    PersistNormalPlacement();
    allow_window_show_ = false;
    SetWindowCloaked(true);
    if (::IsWindowVisible(hwnd)) {
      ::ShowWindow(hwnd, SW_HIDE);
    }
    NotifyWindowVisibility(false);
    TrimWorkingSet();
  }
}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }
  cached_hwnd_ = GetHandle();
  if (start_minimized_) {
    SetWindowCloaked(true);
  }

  ApplyInitialMainWindowPlacement();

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

  windows_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "com.vaultpass.app/windows_native",
          &flutter::StandardMethodCodec::GetInstance());
  windows_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments());

        if (call.method_name() == "setScreenCaptureProtection") {
          ApplyScreenCaptureProtection(ReadBoolArg(args, "enabled", true));
          result->Success();
        } else if (call.method_name() == "setTrayBehavior") {
          minimize_to_tray_on_close_ = ReadBoolArg(args, "minimizeToTray", true);
          result->Success();
        } else if (call.method_name() == "setAssistantHotkey") {
          const bool ok =
              SetAssistantHotkeyEnabled(ReadBoolArg(args, "enabled", true));
          result->Success(flutter::EncodableValue(ok));
        } else if (call.method_name() == "setAssistantMode") {
          const bool active = ReadBoolArg(args, "active", false);
          const bool hide_if_inactive =
              ReadBoolArg(args, "hideIfInactive", false);
          SetAssistantMode(active, hide_if_inactive);
          result->Success();
        } else if (call.method_name() == "showMainWindow") {
          ShowMainWindow();
          result->Success();
        } else if (call.method_name() == "hideToTray") {
          HideToTray();
          result->Success();
        } else if (call.method_name() == "pushEnglishImeMode") {
          PushEnglishImeMode();
          result->Success();
        } else if (call.method_name() == "popImeMode") {
          PopImeMode();
          result->Success();
        } else if (call.method_name() == "sendIpcMessage") {
          static const std::string kEmptyString;
          int64_t conn_id = 0;
          bool valid_conn_id = true;
          if (args) {
            auto it = args->find(flutter::EncodableValue("connectionId"));
            if (it != args->end()) {
              if (const auto* i32 = std::get_if<int32_t>(&it->second)) {
                conn_id = *i32;
              } else if (const auto* i64 = std::get_if<int64_t>(&it->second)) {
                conn_id = *i64;
              } else {
                valid_conn_id = false;
              }
            }
          }
          if (!valid_conn_id) {
            result->Error("INVALID_ARGS",
                          "connectionId must be an integer");
            return;
          }
          const std::string* payload = FindStringArg(args, "payload");
          const bool sent = ipc_pipe_.SendMessageToClient(
              conn_id, payload ? *payload : kEmptyString);
          if (sent) {
            result->Success();
          } else {
            result->Error("IPC_SEND_FAILED",
                          "Failed to send message to browser IPC client");
          }
        } else if (call.method_name() == "hardwareKeyCapability") {
          const auto cap = VaultPassTpmKeystore::GetHardwareCapability();
          flutter::EncodableMap reply;
          reply[flutter::EncodableValue("supported")] =
              flutter::EncodableValue(cap.supported);
          reply[flutter::EncodableValue("backing")] =
              flutter::EncodableValue(cap.backing);
          result->Success(flutter::EncodableValue(reply));
        } else if (call.method_name() == "sealDekHardware") {
          static const std::string kEmptyString;
          const std::string* vault_id = FindStringArg(args, "vaultId");
          const std::string* dek_base64 = FindStringArg(args, "dekBase64");
          const auto sealed = VaultPassTpmKeystore::SealDek(
              vault_id ? *vault_id : kEmptyString,
              dek_base64 ? *dek_base64 : kEmptyString);
          if (sealed.ok) {
            flutter::EncodableMap reply;
            reply[flutter::EncodableValue("wrappedBase64")] =
                flutter::EncodableValue(sealed.wrapped_base64);
            reply[flutter::EncodableValue("ivBase64")] =
                flutter::EncodableValue("");
            reply[flutter::EncodableValue("backing")] =
                flutter::EncodableValue(sealed.backing);
            result->Success(flutter::EncodableValue(reply));
          } else {
            result->Error(sealed.error_code, sealed.error_message);
          }
        } else if (call.method_name() == "unsealDekHardware") {
          static const std::string kEmptyString;
          const std::string* vault_id = FindStringArg(args, "vaultId");
          const std::string* wrapped_base64 =
              FindStringArg(args, "wrappedBase64");
          const std::string* backing = FindStringArg(args, "backing");
          auto unsealed = VaultPassTpmKeystore::UnsealDek(
              vault_id ? *vault_id : kEmptyString,
              wrapped_base64 ? *wrapped_base64 : kEmptyString,
              backing ? *backing : kEmptyString);
          if (unsealed.ok) {
            flutter::EncodableMap reply;
            reply[flutter::EncodableValue("dekBase64")] =
                flutter::EncodableValue(unsealed.dek_base64);
            if (!unsealed.dek_base64.empty()) {
              ::SecureZeroMemory(unsealed.dek_base64.data(),
                                 unsealed.dek_base64.size());
            }
            result->Success(flutter::EncodableValue(reply));
          } else {
            result->Error(unsealed.error_code, unsealed.error_message);
          }
        } else if (call.method_name() == "deleteHardwareKey") {
          static const std::string kEmptyString;
          const std::string* vault_id = FindStringArg(args, "vaultId");
          const auto del = VaultPassTpmKeystore::DeleteKey(
              vault_id ? *vault_id : kEmptyString);
          if (del.ok) {
            result->Success();
          } else {
            result->Error(del.error_code, del.error_message);
          }
        } else if (call.method_name() == "getStartupDiagnostics") {
          flutter::EncodableMap diag;
          diag[flutter::EncodableValue("hotkeyRegistered")] =
              flutter::EncodableValue(hotkey_registered_);
          diag[flutter::EncodableValue("ipcPipeStarted")] =
              flutter::EncodableValue(ipc_pipe_started_);
          diag[flutter::EncodableValue("wtsRegistered")] =
              flutter::EncodableValue(wts_registered_);
          result->Success(flutter::EncodableValue(diag));
        } else if (call.method_name() == "getLaunchAtStartup") {
          result->Success(
              flutter::EncodableValue(GetLaunchAtStartupEnabled()));
        } else if (call.method_name() == "setLaunchAtStartup") {
          const bool ok = SetLaunchAtStartupEnabled(
              ReadBoolArg(args, "enabled", false));
          result->Success(flutter::EncodableValue(ok));
        } else if (call.method_name() == "setTrayMenuLabels") {
          static const std::string kEmptyString;
          const std::string* s_show = FindStringArg(args, "showMain");
          const std::string* s_asst = FindStringArg(args, "assistant");
          const std::string* s_lock = FindStringArg(args, "lock");
          const std::string* s_exit = FindStringArg(args, "exit");
          const std::wstring show_main =
              Utf8ToWide(s_show ? *s_show : kEmptyString);
          const std::wstring assistant =
              Utf8ToWide(s_asst ? *s_asst : kEmptyString);
          const std::wstring lock = Utf8ToWide(s_lock ? *s_lock : kEmptyString);
          const std::wstring exit_label =
              Utf8ToWide(s_exit ? *s_exit : kEmptyString);
          if (!show_main.empty()) tray_label_show_main_ = show_main;
          if (!assistant.empty()) tray_label_assistant_ = assistant;
          if (!lock.empty()) tray_label_lock_ = lock;
          if (!exit_label.empty()) tray_label_exit_ = exit_label;
          result->Success();
        } else if (call.method_name() == "launchExternalUrl") {
          static const std::string kEmptyString;
          const std::string* url_ptr = FindStringArg(args, "url");
          const std::string& url = url_ptr ? *url_ptr : kEmptyString;
          const bool is_http =
              url.rfind("http://", 0) == 0 || url.rfind("https://", 0) == 0;
          bool has_unsafe_char = url.empty() || url.size() > 4096;
          if (!has_unsafe_char) {
            for (const unsigned char ch : url) {
              if (ch <= 0x20 || ch == 0x7F) {
                has_unsafe_char = true;
                break;
              }
            }
          }
          if (!is_http || has_unsafe_char) {
            result->Success(flutter::EncodableValue(false));
          } else {
            const int wide_len = ::MultiByteToWideChar(
                CP_UTF8, 0, url.c_str(), -1, nullptr, 0);
            if (wide_len <= 1) {
              result->Success(flutter::EncodableValue(false));
            } else {
              std::wstring url_wide(static_cast<size_t>(wide_len), L'\0');
              ::MultiByteToWideChar(
                  CP_UTF8, 0, url.c_str(), -1, url_wide.data(), wide_len);
              HINSTANCE exec_res = ::ShellExecuteW(
                  GetHandle(), L"open", url_wide.c_str(), nullptr, nullptr,
                  SW_SHOWNORMAL);
              const bool launched =
                  reinterpret_cast<INT_PTR>(exec_res) > 32;
              result->Success(flutter::EncodableValue(launched));
            }
          }
        } else {
          result->NotImplemented();
        }
      });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // Enable tray icon, global assistant hotkey, and session lock events.
  // Screen capture affinity is controlled by Dart settings once loaded so
  // remote/virtual display adapters are never blacked out unintentionally.
  taskbar_created_msg_ = ::RegisterWindowMessageW(L"TaskbarCreated");
  InitSystemTray();
  if (!tray_added_ && GetHandle()) {
    tray_retry_count_ = 0;
    ::SetTimer(GetHandle(), kTrayRetryTimerId, 1500, nullptr);
  }
  if (!SetAssistantHotkeyEnabled(true)) {
    ::OutputDebugStringA(
        "VaultPass: Failed to register global assistant hotkey.\n");
  }
  ipc_pipe_started_ = ipc_pipe_.Start(GetHandle(), kWmIpcQueue);
  if (!ipc_pipe_started_) {
    ::OutputDebugStringA("VaultPass: Failed to start browser IPC pipe.\n");
  }
  wts_registered_ =
      ::WTSRegisterSessionNotification(GetHandle(), NOTIFY_FOR_THIS_SESSION) !=
      FALSE;
  if (!wts_registered_) {
    ::OutputDebugStringA(
        "VaultPass: Failed to register WTS session lock notification.\n");
  }

  flutter_controller_->engine()->SetNextFrameCallback(
      [this]() { this->CompleteFirstFrameOrPendingShow(); });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();
  if (!start_minimized_ && GetHandle()) {
    ::SetTimer(GetHandle(), kPendingShowFallbackTimerId, 1500, nullptr);
  }

  return true;
}

void FlutterWindow::OnDestroy() {
  HWND hwnd_for_teardown = GetHandle() ? GetHandle() : cached_hwnd_;
  if (hwnd_for_teardown) {
    ::KillTimer(hwnd_for_teardown, kTrayRetryTimerId);
    ::KillTimer(hwnd_for_teardown, kPendingShowFallbackTimerId);
  }
  while (!ime_stack_.empty()) {
    PopImeMode();
  }
  ipc_pipe_.Stop();
  SetAssistantHotkeyEnabled(false);
  RemoveSystemTray();
  if (wts_registered_) {
    if (hwnd_for_teardown) {
      ::WTSUnRegisterSessionNotification(hwnd_for_teardown);
    }
    wts_registered_ = false;
  }
  cached_hwnd_ = nullptr;
  windows_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  if (taskbar_created_msg_ != 0 && message == taskbar_created_msg_) {
    tray_added_ = false;
    InitSystemTray();
    if (!tray_added_) {
      tray_retry_count_ = 0;
      ::SetTimer(hwnd, kTrayRetryTimerId, 1500, nullptr);
    } else {
      ::KillTimer(hwnd, kTrayRetryTimerId);
    }
    return 0;
  }

  switch (message) {
    case WM_DPICHANGED:
      if (applying_initial_placement_) {
        return 0;
      }
      break;
    case WM_WINDOWPOSCHANGING:
      if (!allow_window_show_) {
        auto* pos = reinterpret_cast<WINDOWPOS*>(lparam);
        if (pos != nullptr) {
          pos->flags &= ~static_cast<UINT>(SWP_SHOWWINDOW);
        }
      }
      break;
    case WM_TIMER:
      if (wparam == kTrayRetryTimerId) {
        if (tray_added_ || tray_retry_count_ >= kMaxTrayRetryCount) {
          ::KillTimer(hwnd, kTrayRetryTimerId);
        } else {
          ++tray_retry_count_;
          InitSystemTray();
          if (tray_added_) {
            ::KillTimer(hwnd, kTrayRetryTimerId);
          }
        }
        return 0;
      }
      if (wparam == kPendingShowFallbackTimerId) {
        ::KillTimer(hwnd, kPendingShowFallbackTimerId);
        CompleteFirstFrameOrPendingShow();
        return 0;
      }
      break;
    case WM_EXITSIZEMOVE:
      if (!window_in_assistant_bounds_ && has_ever_shown_ &&
          ::IsWindowVisible(hwnd)) {
        SaveNormalPlacement();
        PersistNormalPlacement();
      }
      break;
    case WM_CLOSE:
      if (!window_in_assistant_bounds_ && has_ever_shown_) {
        SaveNormalPlacement();
        PersistNormalPlacement();
      }
      if (minimize_to_tray_on_close_ && !allow_real_close_) {
        HideToTray();
        return 0;
      }
      break;
    case WM_SIZE:
      if (wparam == SIZE_MINIMIZED) {
        was_minimized_ = true;
        NotifyWindowVisibility(false);
        TrimWorkingSet();
      } else if ((wparam == SIZE_RESTORED || wparam == SIZE_MAXIMIZED) &&
                 ::IsWindowVisible(hwnd) && !window_cloaked_) {
        if (was_minimized_) {
          was_minimized_ = false;
          if (flutter_controller_) {
            flutter_controller_->ForceRedraw();
          }
        }
        if (!window_in_assistant_bounds_ && has_ever_shown_) {
          const bool now_maximized = (wparam == SIZE_MAXIMIZED);
          if (now_maximized != normal_maximized_) {
            SaveNormalPlacement();
            PersistNormalPlacement();
          }
        }
        NotifyWindowVisibility(true);
      }
      break;
    case WM_HOTKEY:
      if (static_cast<int>(wparam) == kAssistantHotkeyId) {
        ToggleAssistantMode();
        return 0;
      }
      break;
    case kWmWakeInstance:
      ShowMainWindow();
      return 0;
    case kWmInstallerExit:
      allow_real_close_ = true;
      ::PostMessageW(hwnd, WM_CLOSE, 0, 0);
      return 0;
    case WM_QUERYENDSESSION:
      return TRUE;
    case WM_ENDSESSION:
      if (wparam != FALSE) {
        if (!window_in_assistant_bounds_ && has_ever_shown_) {
          SaveNormalPlacement();
          PersistNormalPlacement();
        }
        allow_real_close_ = true;
        ::DestroyWindow(hwnd);
      }
      return 0;
    case kWmIpcQueue: {
      const auto events = ipc_pipe_.DrainEvents();
      if (windows_channel_) {
        for (const auto& ev : events) {
          if (ev.disconnected) {
            windows_channel_->InvokeMethod(
                "onIpcDisconnected",
                std::make_unique<flutter::EncodableValue>(ev.connection_id));
          } else {
            flutter::EncodableMap m;
            m[flutter::EncodableValue("connectionId")] =
                flutter::EncodableValue(ev.connection_id);
            m[flutter::EncodableValue("payload")] =
                flutter::EncodableValue(ev.payload);
            windows_channel_->InvokeMethod(
                "onIpcMessage",
                std::make_unique<flutter::EncodableValue>(m));
          }
        }
      }
      return 0;
    }
    case kWmTrayCallback:
      switch (lparam) {
        case WM_LBUTTONUP:
        case WM_LBUTTONDBLCLK:
          ShowMainWindow();
          return 0;
        case WM_RBUTTONUP:
        case WM_CONTEXTMENU:
          ShowTrayMenu();
          return 0;
      }
      break;
    case WM_FONTCHANGE:
      if (flutter_controller_ && flutter_controller_->engine()) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
    case WM_WTSSESSION_CHANGE:
      if (windows_channel_ &&
          (wparam == WTS_SESSION_LOCK || wparam == WTS_CONSOLE_DISCONNECT ||
           wparam == WTS_REMOTE_DISCONNECT)) {
        windows_channel_->InvokeMethod("onSystemSessionLocked", nullptr);
      }
      break;
    case WM_POWERBROADCAST:
      if (windows_channel_ && wparam == PBT_APMSUSPEND) {
        windows_channel_->InvokeMethod("onSystemSuspend", nullptr);
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
