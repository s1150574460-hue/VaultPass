#ifndef RUNNER_WINDOWS_IPC_PIPE_H_
#define RUNNER_WINDOWS_IPC_PIPE_H_

#include <windows.h>

#include <atomic>
#include <condition_variable>
#include <cstdint>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <unordered_map>
#include <vector>

struct IpcPipeEvent {
  int64_t connection_id = 0;
  bool disconnected = false;
  std::string payload;
};

class VaultPassIpcPipeServer {
 public:
  VaultPassIpcPipeServer() = default;
  ~VaultPassIpcPipeServer();

  bool Start(HWND target_hwnd, UINT notify_message);
  void Stop();
  bool SendMessageToClient(int64_t connection_id, const std::string& payload);
  std::vector<IpcPipeEvent> DrainEvents();
  std::wstring pipe_name() const { return pipe_name_; }

 private:
  struct ClientEntry {
    ~ClientEntry() {
      if (write_ev != nullptr) {
        ::CloseHandle(write_ev);
        write_ev = nullptr;
      }
      if (pipe != INVALID_HANDLE_VALUE) {
        ::CloseHandle(pipe);
        pipe = INVALID_HANDLE_VALUE;
      }
    }

    int64_t id = 0;
    HANDLE pipe = INVALID_HANDLE_VALUE;
    HANDLE write_ev = nullptr;
    std::vector<BYTE> write_buf;
    std::mutex write_mutex;
  };

  void AcceptLoop(HANDLE initial_pipe, PSECURITY_DESCRIPTOR sd);
  void ClientReaderLoop(std::shared_ptr<ClientEntry> client);
  void PushEvent(IpcPipeEvent ev);
  static bool QueryCurrentUserSid(std::wstring& out_sid);
  static bool ReadExactOverlapped(HANDLE pipe, HANDLE read_ev, HANDLE stop_event,
                                  void* buf, DWORD len);
  static bool WriteExactOverlapped(HANDLE pipe, HANDLE write_ev,
                                   HANDLE stop_event, const void* buf,
                                   DWORD len);

  HWND target_hwnd_ = nullptr;
  UINT notify_message_ = 0;
  std::wstring user_sid_;
  std::wstring pipe_name_;

  std::atomic<bool> running_{false};
  std::atomic<bool> notify_pending_{false};
  HANDLE stop_event_ = nullptr;
  std::thread accept_thread_;

  std::mutex reader_count_mutex_;
  std::condition_variable reader_cv_;
  int active_readers_ = 0;

  std::atomic<int64_t> next_conn_id_{1};
  std::mutex clients_mutex_;
  std::unordered_map<int64_t, std::shared_ptr<ClientEntry>> clients_;

  std::mutex events_mutex_;
  std::vector<IpcPipeEvent> pending_events_;
};

#endif  // RUNNER_WINDOWS_IPC_PIPE_H_
