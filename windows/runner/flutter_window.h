#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <shellapi.h>
#include <imm.h>

#include <memory>
#include <vector>

#include "win32_window.h"
#include "windows_ipc_pipe.h"

// A window that hosts the VaultPass Flutter view plus Windows native integration.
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
  void ApplyScreenCaptureProtection(bool enabled);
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
  HWND GetImeTargetWindow();
  void PushEnglishImeMode();
  void PopImeMode();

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
  bool tray_added_ = false;
  UINT taskbar_created_msg_ = 0;
  NOTIFYICONDATAW tray_icon_{};
  bool hotkey_registered_ = false;
  bool minimize_to_tray_on_close_ = true;
  bool allow_real_close_ = false;
  bool in_assistant_mode_ = false;
  bool window_in_assistant_bounds_ = false;
  bool window_visible_ = true;
  bool has_saved_placement_ = false;
  WINDOWPLACEMENT normal_placement_{};
  bool has_assistant_rect_ = false;
  RECT assistant_rect_{};
  std::vector<SavedImeState> ime_stack_;
  VaultPassIpcPipeServer ipc_pipe_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
