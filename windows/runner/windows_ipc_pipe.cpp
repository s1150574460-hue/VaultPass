#include "windows_ipc_pipe.h"

#include <sddl.h>

#include <cstring>

namespace {
constexpr DWORD kMaxFrameBytes = 1048576;
constexpr DWORD kPipeBufferBytes = 65536;
constexpr DWORD kWriteTimeoutMs = 2000;
constexpr size_t kMaxClients = 16;
constexpr size_t kMaxPendingEvents = 256;
}  // namespace

VaultPassIpcPipeServer::~VaultPassIpcPipeServer() { Stop(); }

bool VaultPassIpcPipeServer::QueryCurrentUserSid(std::wstring& out_sid) {
  HANDLE token = nullptr;
  if (!::OpenProcessToken(::GetCurrentProcess(), TOKEN_QUERY, &token)) {
    return false;
  }
  DWORD len = 0;
  ::GetTokenInformation(token, TokenUser, nullptr, 0, &len);
  if (len == 0) {
    ::CloseHandle(token);
    return false;
  }
  std::vector<BYTE> buf(len);
  if (!::GetTokenInformation(token, TokenUser, buf.data(), len, &len)) {
    ::CloseHandle(token);
    return false;
  }
  ::CloseHandle(token);

  const auto* user = reinterpret_cast<const TOKEN_USER*>(buf.data());
  LPWSTR sid_str = nullptr;
  if (!::ConvertSidToStringSidW(user->User.Sid, &sid_str) || !sid_str) {
    return false;
  }
  out_sid.assign(sid_str);
  ::LocalFree(sid_str);
  return !out_sid.empty();
}

bool VaultPassIpcPipeServer::Start(HWND target_hwnd, UINT notify_message) {
  if (running_.load()) return true;
  if (!QueryCurrentUserSid(user_sid_)) {
    return false;
  }
  target_hwnd_ = target_hwnd;
  notify_message_ = notify_message;
  pipe_name_ = L"\\\\.\\pipe\\VaultPass_Desktop_IPC_" + user_sid_ + L"_v1";

  const std::wstring sddl =
      L"D:P(A;;GA;;;" + user_sid_ + L")S:(ML;;NW;;;ME)";
  PSECURITY_DESCRIPTOR sd = nullptr;
  if (!::ConvertStringSecurityDescriptorToSecurityDescriptorW(
          sddl.c_str(), SDDL_REVISION_1, &sd, nullptr)) {
    ::OutputDebugStringA(
        "VaultPass: Failed to create SDDL security descriptor for IPC pipe.\n");
    return false;
  }

  SECURITY_ATTRIBUTES sa{};
  sa.nLength = sizeof(SECURITY_ATTRIBUTES);
  sa.lpSecurityDescriptor = sd;
  sa.bInheritHandle = FALSE;

  // Fail closed if another process already owns the pipe name.
  HANDLE initial_pipe = ::CreateNamedPipeW(
      pipe_name_.c_str(),
      PIPE_ACCESS_DUPLEX | FILE_FLAG_OVERLAPPED |
          FILE_FLAG_FIRST_PIPE_INSTANCE,
      PIPE_TYPE_BYTE | PIPE_READMODE_BYTE | PIPE_WAIT |
          PIPE_REJECT_REMOTE_CLIENTS,
      PIPE_UNLIMITED_INSTANCES, kPipeBufferBytes, kPipeBufferBytes, 0, &sa);
  const DWORD pipe_err = ::GetLastError();
  if (initial_pipe == INVALID_HANDLE_VALUE) {
    ::LocalFree(sd);
    ::OutputDebugStringA(
        pipe_err == ERROR_ACCESS_DENIED
            ? "VaultPass: IPC pipe name already occupied; failing closed.\n"
            : "VaultPass: Failed to create initial IPC pipe instance.\n");
    return false;
  }

  stop_event_ = ::CreateEventW(nullptr, TRUE, FALSE, nullptr);
  if (!stop_event_) {
    ::CloseHandle(initial_pipe);
    ::LocalFree(sd);
    return false;
  }

  notify_pending_.store(false);
  running_.store(true);
  accept_thread_ =
      std::thread(&VaultPassIpcPipeServer::AcceptLoop, this, initial_pipe, sd);
  return true;
}

void VaultPassIpcPipeServer::Stop() {
  if (!running_.exchange(false)) {
    notify_pending_.store(false);
    if (stop_event_) {
      ::SetEvent(stop_event_);
    }
    if (accept_thread_.joinable()) {
      accept_thread_.join();
    }
    if (stop_event_) {
      ::CloseHandle(stop_event_);
      stop_event_ = nullptr;
    }
    return;
  }
  if (stop_event_) {
    ::SetEvent(stop_event_);
  }
  if (accept_thread_.joinable()) {
    accept_thread_.join();
  }

  std::vector<std::shared_ptr<ClientEntry>> clients_snapshot;
  {
    std::lock_guard<std::mutex> lock(clients_mutex_);
    clients_snapshot.reserve(clients_.size());
    for (const auto& kv : clients_) {
      clients_snapshot.push_back(kv.second);
    }
  }
  for (const auto& client : clients_snapshot) {
    std::lock_guard<std::mutex> write_lock(client->write_mutex);
    if (client->pipe != INVALID_HANDLE_VALUE) {
      ::CancelIoEx(client->pipe, nullptr);
    }
  }

  {
    std::unique_lock<std::mutex> reader_lock(reader_count_mutex_);
    reader_cv_.wait(reader_lock, [this]() { return active_readers_ == 0; });
  }

  {
    std::lock_guard<std::mutex> lock(clients_mutex_);
    clients_.clear();
  }
  notify_pending_.store(false);

  if (stop_event_) {
    ::CloseHandle(stop_event_);
    stop_event_ = nullptr;
  }
}

void VaultPassIpcPipeServer::PushEvent(IpcPipeEvent ev) {
  {
    std::lock_guard<std::mutex> lock(events_mutex_);
    if (!ev.disconnected && pending_events_.size() >= kMaxPendingEvents) {
      return;
    }
    pending_events_.push_back(std::move(ev));
  }
  if (!notify_pending_.exchange(true)) {
    if (!target_hwnd_ || !::IsWindow(target_hwnd_) ||
        !::PostMessageW(target_hwnd_, notify_message_, 0, 0)) {
      notify_pending_.store(false);
    }
  }
}

std::vector<IpcPipeEvent> VaultPassIpcPipeServer::DrainEvents() {
  std::lock_guard<std::mutex> lock(events_mutex_);
  notify_pending_.store(false);
  std::vector<IpcPipeEvent> out;
  out.swap(pending_events_);
  return out;
}

bool VaultPassIpcPipeServer::ReadExactOverlapped(HANDLE pipe, HANDLE read_ev,
                                                 HANDLE stop_event, void* buf,
                                                 DWORD len) {
  if (!read_ev || pipe == INVALID_HANDLE_VALUE) return false;
  BYTE* dst = static_cast<BYTE*>(buf);
  DWORD offset = 0;

  while (offset < len) {
    ::ResetEvent(read_ev);
    OVERLAPPED ov{};
    ov.hEvent = read_ev;
    DWORD read = 0;
    const BOOL res =
        ::ReadFile(pipe, dst + offset, len - offset, &read, &ov);
    if (!res) {
      const DWORD err = ::GetLastError();
      if (err != ERROR_IO_PENDING) {
        return false;
      }
      HANDLE waits[2] = {read_ev, stop_event};
      const DWORD wait_rc = ::WaitForMultipleObjects(2, waits, FALSE, INFINITE);
      if (wait_rc != WAIT_OBJECT_0) {
        ::CancelIoEx(pipe, &ov);
        DWORD cancelled_bytes = 0;
        ::GetOverlappedResult(pipe, &ov, &cancelled_bytes, TRUE);
        return false;
      }
      if (!::GetOverlappedResult(pipe, &ov, &read, FALSE) || read == 0) {
        return false;
      }
    } else if (read == 0) {
      return false;
    }
    offset += read;
  }

  return true;
}

bool VaultPassIpcPipeServer::WriteExactOverlapped(HANDLE pipe, HANDLE write_ev,
                                                  HANDLE stop_event,
                                                  const void* buf, DWORD len) {
  if (!write_ev || pipe == INVALID_HANDLE_VALUE) return false;
  const BYTE* src = static_cast<const BYTE*>(buf);
  DWORD offset = 0;

  while (offset < len) {
    ::ResetEvent(write_ev);
    OVERLAPPED ov{};
    ov.hEvent = write_ev;
    DWORD written = 0;
    const BOOL res =
        ::WriteFile(pipe, src + offset, len - offset, &written, &ov);
    if (!res) {
      const DWORD err = ::GetLastError();
      if (err != ERROR_IO_PENDING) {
        return false;
      }
      if (stop_event) {
        HANDLE waits[2] = {write_ev, stop_event};
        const DWORD wait_rc =
            ::WaitForMultipleObjects(2, waits, FALSE, kWriteTimeoutMs);
        if (wait_rc != WAIT_OBJECT_0) {
          ::CancelIoEx(pipe, &ov);
          DWORD cancelled_bytes = 0;
          ::GetOverlappedResult(pipe, &ov, &cancelled_bytes, TRUE);
          return false;
        }
      } else {
        const DWORD wait_rc = ::WaitForSingleObject(write_ev, kWriteTimeoutMs);
        if (wait_rc != WAIT_OBJECT_0) {
          ::CancelIoEx(pipe, &ov);
          DWORD cancelled_bytes = 0;
          ::GetOverlappedResult(pipe, &ov, &cancelled_bytes, TRUE);
          return false;
        }
      }
      if (!::GetOverlappedResult(pipe, &ov, &written, FALSE)) {
        return false;
      }
    }
    if (written == 0) {
      return false;
    }
    offset += written;
  }

  return true;
}

bool VaultPassIpcPipeServer::SendMessageToClient(int64_t connection_id,
                                                 const std::string& payload) {
  if (!running_.load() || payload.empty() || payload.size() > kMaxFrameBytes) {
    return false;
  }
  std::shared_ptr<ClientEntry> client;
  {
    std::lock_guard<std::mutex> lock(clients_mutex_);
    auto it = clients_.find(connection_id);
    if (it == clients_.end()) return false;
    client = it->second;
  }
  if (!client) return false;

  std::lock_guard<std::mutex> write_lock(client->write_mutex);
  if (client->pipe == INVALID_HANDLE_VALUE || !client->write_ev) return false;

  const uint32_t len = static_cast<uint32_t>(payload.size());
  const size_t frame_size = 4 + static_cast<size_t>(len);
  auto& frame = client->write_buf;
  frame.resize(frame_size);
  frame[0] = static_cast<BYTE>(len & 0xFF);
  frame[1] = static_cast<BYTE>((len >> 8) & 0xFF);
  frame[2] = static_cast<BYTE>((len >> 16) & 0xFF);
  frame[3] = static_cast<BYTE>((len >> 24) & 0xFF);
  if (len > 0) {
    std::memcpy(frame.data() + 4, payload.data(), len);
  }
  const bool ok =
      WriteExactOverlapped(client->pipe, client->write_ev, stop_event_,
                           frame.data(), static_cast<DWORD>(frame_size));
  if (frame.capacity() > kPipeBufferBytes && frame_size <= 4096) {
    std::vector<BYTE>().swap(frame);
  }
  return ok;
}

void VaultPassIpcPipeServer::ClientReaderLoop(
    std::shared_ptr<ClientEntry> client) {
  struct ReaderGuard {
    VaultPassIpcPipeServer* server;
    ~ReaderGuard() {
      {
        std::lock_guard<std::mutex> lock(server->reader_count_mutex_);
        if (server->active_readers_ > 0) {
          server->active_readers_--;
        }
      }
      server->reader_cv_.notify_all();
    }
  } guard{this};

  HANDLE read_ev = ::CreateEventW(nullptr, TRUE, FALSE, nullptr);
  if (read_ev) {
    while (running_.load()) {
      BYTE len_buf[4]{};
      if (!ReadExactOverlapped(client->pipe, read_ev, stop_event_, len_buf,
                               4)) {
        break;
      }
      const uint32_t msg_len = static_cast<uint32_t>(len_buf[0]) |
                               (static_cast<uint32_t>(len_buf[1]) << 8) |
                               (static_cast<uint32_t>(len_buf[2]) << 16) |
                               (static_cast<uint32_t>(len_buf[3]) << 24);
      if (msg_len == 0 || msg_len > kMaxFrameBytes) {
        break;
      }
      std::string payload(msg_len, '\0');
      if (!ReadExactOverlapped(client->pipe, read_ev, stop_event_,
                               payload.data(), msg_len)) {
        break;
      }

      IpcPipeEvent ev;
      ev.connection_id = client->id;
      ev.disconnected = false;
      ev.payload = std::move(payload);
      PushEvent(std::move(ev));
    }
    ::CloseHandle(read_ev);
  }

  {
    std::lock_guard<std::mutex> write_lock(client->write_mutex);
    if (client->pipe != INVALID_HANDLE_VALUE) {
      ::DisconnectNamedPipe(client->pipe);
      ::CloseHandle(client->pipe);
      client->pipe = INVALID_HANDLE_VALUE;
    }
  }
  {
    std::lock_guard<std::mutex> lock(clients_mutex_);
    auto it = clients_.find(client->id);
    if (it != clients_.end() && it->second.get() == client.get()) {
      clients_.erase(it);
    }
  }

  if (running_.load()) {
    IpcPipeEvent disc;
    disc.connection_id = client->id;
    disc.disconnected = true;
    PushEvent(std::move(disc));
  }
}

void VaultPassIpcPipeServer::AcceptLoop(HANDLE initial_pipe,
                                        PSECURITY_DESCRIPTOR sd) {
  SECURITY_ATTRIBUTES sa{};
  sa.nLength = sizeof(SECURITY_ATTRIBUTES);
  sa.lpSecurityDescriptor = sd;
  sa.bInheritHandle = FALSE;

  HANDLE connect_ev = ::CreateEventW(nullptr, TRUE, FALSE, nullptr);
  if (!connect_ev) {
    if (initial_pipe != INVALID_HANDLE_VALUE) {
      ::CloseHandle(initial_pipe);
    }
    ::LocalFree(sd);
    return;
  }

  HANDLE pending_initial = initial_pipe;
  while (running_.load()) {
    HANDLE pipe = INVALID_HANDLE_VALUE;
    if (pending_initial != INVALID_HANDLE_VALUE) {
      pipe = pending_initial;
      pending_initial = INVALID_HANDLE_VALUE;
    } else {
      pipe = ::CreateNamedPipeW(
          pipe_name_.c_str(), PIPE_ACCESS_DUPLEX | FILE_FLAG_OVERLAPPED,
          PIPE_TYPE_BYTE | PIPE_READMODE_BYTE | PIPE_WAIT |
              PIPE_REJECT_REMOTE_CLIENTS,
          PIPE_UNLIMITED_INSTANCES, kPipeBufferBytes, kPipeBufferBytes, 0, &sa);
      if (pipe == INVALID_HANDLE_VALUE) {
        ::WaitForSingleObject(stop_event_, 250);
        continue;
      }
    }

    ::ResetEvent(connect_ev);
    OVERLAPPED ov{};
    ov.hEvent = connect_ev;
    BOOL connected = ::ConnectNamedPipe(pipe, &ov);
    if (!connected) {
      const DWORD err = ::GetLastError();
      if (err == ERROR_IO_PENDING) {
        HANDLE waits[2] = {connect_ev, stop_event_};
        const DWORD wait_rc =
            ::WaitForMultipleObjects(2, waits, FALSE, INFINITE);
        if (wait_rc != WAIT_OBJECT_0) {
          ::CancelIoEx(pipe, &ov);
          DWORD dummy = 0;
          ::GetOverlappedResult(pipe, &ov, &dummy, TRUE);
          ::CloseHandle(pipe);
          break;
        }
        DWORD dummy = 0;
        connected = ::GetOverlappedResult(pipe, &ov, &dummy, FALSE);
      } else if (err == ERROR_PIPE_CONNECTED) {
        connected = TRUE;
      }
    }

    if (!connected || !running_.load()) {
      ::CloseHandle(pipe);
      continue;
    }

    HANDLE write_ev = ::CreateEventW(nullptr, TRUE, FALSE, nullptr);
    if (!write_ev) {
      ::DisconnectNamedPipe(pipe);
      ::CloseHandle(pipe);
      continue;
    }

    auto client = std::make_shared<ClientEntry>();
    client->id = next_conn_id_.fetch_add(1);
    client->pipe = pipe;
    client->write_ev = write_ev;

    {
      std::lock_guard<std::mutex> lock(clients_mutex_);
      if (clients_.size() >= kMaxClients) {
        ::DisconnectNamedPipe(pipe);
        ::CloseHandle(pipe);
        client->pipe = INVALID_HANDLE_VALUE;
        continue;
      }
      clients_[client->id] = client;
    }

    {
      std::lock_guard<std::mutex> rlock(reader_count_mutex_);
      active_readers_++;
    }
    std::thread(&VaultPassIpcPipeServer::ClientReaderLoop, this, client)
        .detach();
  }

  if (pending_initial != INVALID_HANDLE_VALUE) {
    ::CloseHandle(pending_initial);
    pending_initial = INVALID_HANDLE_VALUE;
  }
  ::CloseHandle(connect_ev);
  ::LocalFree(sd);
}
