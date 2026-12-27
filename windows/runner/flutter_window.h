#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <shellapi.h>
#include <imm.h>

#include <memory>
#include <string>
#include <vector>

#include "win32_window.h"
#include "windows_ipc_pipe.h"

// A window that hosts the VaultPass Flutter view plus Windows native integration.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project,
                         bool start_minimized = false);
  virtual ~FlutterWindow();

  static constexpr UINT kWmWakeInstance = WM_APP + 102;

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  void ApplyScreenCaptureProtection(bool enabled);
  void SyncScreenCaptureProtection();
  void SetWindowCloaked(bool cloaked);
  void RefreshFlutterViewAfterShow();
  void CompleteFirstFrameOrPendingShow();
  void InitSystemTray();
  void RemoveSystemTray();
  void ShowTrayMenu();
  bool SetAssistantHotkeyEnabled(bool enabled);
  void SetAssistantMode(bool active, bool hide_if_inactive);
  void ToggleAssistantMode();
  void ShowMainWindow();
  void HideToTray();
  void NotifyWindowVisibility(bool visible);
  void TrimWorkingSet();
  void SaveNormalPlacement();
  void RestoreNormalPlacement();
  void ApplyInitialMainWindowPlacement();
  bool LoadPersistedNormalPlacement(RECT* out_rect, bool* out_maximized);
  void PersistNormalPlacement();
  HWND GetImeTargetWindow();
  void PushEnglishImeMode();
  void PopImeMode();
  bool GetLaunchAtStartupEnabled();
  bool SetLaunchAtStartupEnabled(bool enabled);
  std::wstring GetCurrentExecutablePath();
  static std::wstring Utf8ToWide(const std::string& utf8);

  struct SavedImeState {
    bool valid = false;
    bool open = false;
    bool has_conversion = false;
    DWORD conversion = 0;
    DWORD sentence = 0;
  };

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Native Windows channel (capture affinity, lock events, tray, assistant, keystore).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      windows_channel_;
  bool wts_registered_ = false;
  bool ipc_pipe_started_ = false;
  bool tray_added_ = false;
  UINT taskbar_created_msg_ = 0;
  NOTIFYICONDATAW tray_icon_{};
  bool hotkey_registered_ = false;
  bool minimize_to_tray_on_close_ = true;
  bool allow_real_close_ = false;
  bool in_assistant_mode_ = false;
  bool window_in_assistant_bounds_ = false;
  bool window_visible_ = true;
  bool start_minimized_ = false;
  bool first_frame_rendered_ = false;
  bool allow_window_show_ = true;
  bool pending_show_main_ = false;
  bool pending_show_assistant_ = false;
  bool window_cloaked_ = false;
  bool has_ever_shown_ = false;
  bool desired_capture_protection_ = false;
  bool applied_capture_protection_ = false;
  bool was_minimized_ = false;
  int tray_retry_count_ = 0;
  bool has_saved_placement_ = false;
  WINDOWPLACEMENT normal_placement_{};
  bool applying_initial_placement_ = false;
  bool start_maximized_ = false;
  bool normal_maximized_ = false;
  bool has_normal_screen_rect_ = false;
  RECT last_normal_screen_rect_{};
  RECT initial_centered_rect_{};
  RECT last_persisted_rect_{};
  bool last_persisted_maximized_ = false;
  bool has_persisted_placement_ = false;
  bool has_assistant_rect_ = false;
  RECT assistant_rect_{};
  std::wstring tray_label_show_main_ = L"\u6253\u5F00 VaultPass \u4E3B\u7A97\u53E3";
  std::wstring tray_label_assistant_ =
      L"\u60AC\u6D6E\u5FEB\u6377\u52A9\u624B (Ctrl+Alt+V)";
  std::wstring tray_label_lock_ = L"\u7ACB\u5373\u9501\u5B9A\u4FDD\u9669\u5E93";
  std::wstring tray_label_exit_ = L"\u9000\u51FA VaultPass";
  HWND cached_hwnd_ = nullptr;
  std::vector<SavedImeState> ime_stack_;
  VaultPassIpcPipeServer ipc_pipe_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
