use std::io::{self, Read, Write};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::thread;

use windows_sys::Win32::Foundation::{
    CloseHandle, GetLastError, LocalFree, ERROR_ACCESS_DENIED, ERROR_BROKEN_PIPE,
    ERROR_FILE_NOT_FOUND, ERROR_IO_PENDING, ERROR_PIPE_BUSY, ERROR_PIPE_NOT_CONNECTED,
    GENERIC_READ, GENERIC_WRITE, HANDLE, INVALID_HANDLE_VALUE, WAIT_OBJECT_0,
};
use windows_sys::Win32::Security::Authorization::ConvertSidToStringSidW;
use windows_sys::Win32::Security::{GetTokenInformation, TokenUser, TOKEN_QUERY, TOKEN_USER};
use windows_sys::Win32::Storage::FileSystem::{
    CreateFileW, ReadFile, WriteFile, FILE_ATTRIBUTE_NORMAL, FILE_FLAG_OVERLAPPED, OPEN_EXISTING,
    SECURITY_ANONYMOUS, SECURITY_SQOS_PRESENT,
};
use windows_sys::Win32::System::IO::{CancelIoEx, GetOverlappedResult, OVERLAPPED};
use windows_sys::Win32::System::Pipes::WaitNamedPipeW;
use windows_sys::Win32::System::Threading::{
    CreateEventW, GetCurrentProcess, OpenProcessToken, ResetEvent, SetEvent,
    WaitForMultipleObjects, INFINITE,
};

const MAX_FRAME_BYTES: usize = 1024 * 1024;
const RETAIN_FRAME_BUF_BYTES: usize = 64 * 1024;

/// Reads a Native Messaging frame into [buf] starting at offset 4, reserving `[0..4]`
/// for the little-endian length prefix when forwarding to the desktop pipe.
fn read_frame_into<R: Read>(reader: &mut R, buf: &mut Vec<u8>) -> io::Result<Option<usize>> {
    let mut len_buf = [0u8; 4];
    match reader.read_exact(&mut len_buf) {
        Ok(()) => {}
        Err(e) if e.kind() == io::ErrorKind::UnexpectedEof => return Ok(None),
        Err(e) => return Err(e),
    }
    let len = u32::from_le_bytes(len_buf) as usize;
    if len == 0 || len > MAX_FRAME_BYTES {
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "Invalid Native Messaging frame length",
        ));
    }
    buf.resize(4 + len, 0);
    buf[..4].copy_from_slice(&len_buf);
    reader.read_exact(&mut buf[4..4 + len])?;
    Ok(Some(len))
}

pub fn read_frame<R: Read>(reader: &mut R) -> io::Result<Option<Vec<u8>>> {
    let mut len_buf = [0u8; 4];
    match reader.read_exact(&mut len_buf) {
        Ok(()) => {}
        Err(e) if e.kind() == io::ErrorKind::UnexpectedEof => return Ok(None),
        Err(e) => return Err(e),
    }
    let len = u32::from_le_bytes(len_buf) as usize;
    if len == 0 || len > MAX_FRAME_BYTES {
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "Invalid Native Messaging frame length",
        ));
    }
    let mut buf = vec![0u8; len];
    reader.read_exact(&mut buf)?;
    Ok(Some(buf))
}

pub fn write_frame<W: Write>(writer: &mut W, payload: &[u8]) -> io::Result<()> {
    if payload.len() > MAX_FRAME_BYTES {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "Native Messaging frame too large",
        ));
    }
    let len_bytes = (payload.len() as u32).to_le_bytes();
    writer.write_all(&len_bytes)?;
    writer.write_all(payload)?;
    writer.flush()
}

fn write_framed_slice<W: Write>(writer: &mut W, framed: &[u8]) -> io::Result<()> {
    if framed.len() < 4 || framed.len() - 4 > MAX_FRAME_BYTES {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "Native Messaging frame too large",
        ));
    }
    writer.write_all(framed)?;
    writer.flush()
}

pub fn current_user_sid() -> io::Result<String> {
    let mut token: HANDLE = std::ptr::null_mut();
    let ok = unsafe { OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &mut token) };
    if ok == 0 {
        return Err(io::Error::last_os_error());
    }

    let mut needed = 0u32;
    unsafe { GetTokenInformation(token, TokenUser, std::ptr::null_mut(), 0, &mut needed) };
    if needed == 0 {
        let err = io::Error::last_os_error();
        unsafe { CloseHandle(token) };
        return Err(err);
    }

    let word_count = (needed as usize).div_ceil(std::mem::size_of::<usize>());
    let mut buf = vec![0usize; word_count];
    let ok2 = unsafe {
        GetTokenInformation(
            token,
            TokenUser,
            buf.as_mut_ptr().cast(),
            needed,
            &mut needed,
        )
    };
    unsafe { CloseHandle(token) };
    if ok2 == 0 {
        return Err(io::Error::last_os_error());
    }

    let token_user = unsafe { &*(buf.as_ptr() as *const TOKEN_USER) };
    let mut sid_wide: *mut u16 = std::ptr::null_mut();
    let ok3 = unsafe { ConvertSidToStringSidW(token_user.User.Sid, &mut sid_wide) };
    if ok3 == 0 || sid_wide.is_null() {
        return Err(io::Error::last_os_error());
    }

    let mut len = 0usize;
    unsafe {
        while *sid_wide.add(len) != 0 {
            len += 1;
        }
        let slice = std::slice::from_raw_parts(sid_wide, len);
        let sid = String::from_utf16_lossy(slice);
        LocalFree(sid_wide.cast());
        Ok(sid)
    }
}

struct SendHandle(HANDLE);
unsafe impl Send for SendHandle {}
unsafe impl Sync for SendHandle {}

impl Drop for SendHandle {
    fn drop(&mut self) {
        if !self.0.is_null() && self.0 != INVALID_HANDLE_VALUE {
            unsafe { CloseHandle(self.0) };
            self.0 = INVALID_HANDLE_VALUE;
        }
    }
}

fn connect_desktop_pipe(sid: &str) -> io::Result<SendHandle> {
    let pipe_str = format!("\\\\.\\pipe\\VaultPass_Desktop_IPC_{}_v1\0", sid);
    let wide: Vec<u16> = pipe_str.encode_utf16().collect();
    let start = std::time::Instant::now();
    let deadline = std::time::Duration::from_millis(2000);

    for attempt in 0..5 {
        let handle = unsafe {
            CreateFileW(
                wide.as_ptr(),
                GENERIC_READ | GENERIC_WRITE,
                0,
                std::ptr::null(),
                OPEN_EXISTING,
                FILE_ATTRIBUTE_NORMAL
                    | FILE_FLAG_OVERLAPPED
                    | SECURITY_SQOS_PRESENT
                    | SECURITY_ANONYMOUS,
                std::ptr::null_mut(),
            )
        };
        if handle != INVALID_HANDLE_VALUE && !handle.is_null() {
            return Ok(SendHandle(handle));
        }
        let err = unsafe { GetLastError() };
        if err == ERROR_PIPE_BUSY && attempt < 4 {
            let elapsed = start.elapsed();
            if elapsed >= deadline {
                return Err(io::Error::from_raw_os_error(err as i32));
            }
            let remaining_ms = (deadline - elapsed).as_millis().clamp(50, 1500) as u32;
            unsafe { WaitNamedPipeW(wide.as_ptr(), remaining_ms) };
            continue;
        }
        return Err(io::Error::from_raw_os_error(err as i32));
    }
    Err(io::Error::new(
        io::ErrorKind::NotConnected,
        "Unable to open VaultPass desktop pipe",
    ))
}

fn is_pipe_eof_error(err: u32) -> bool {
    err == ERROR_BROKEN_PIPE || err == ERROR_PIPE_NOT_CONNECTED
}

fn pipe_read_exact(
    handle: HANDLE,
    ev: HANDLE,
    stop_ev: HANDLE,
    dst: &mut [u8],
    allow_eof_at_start: bool,
) -> io::Result<bool> {
    let mut offset = 0usize;
    while offset < dst.len() {
        unsafe { ResetEvent(ev) };
        let mut ov: OVERLAPPED = unsafe { std::mem::zeroed() };
        ov.hEvent = ev;
        let mut read = 0u32;
        let ok = unsafe {
            ReadFile(
                handle,
                dst[offset..].as_mut_ptr(),
                (dst.len() - offset) as u32,
                &mut read,
                &mut ov,
            )
        };
        if ok == 0 {
            let err = unsafe { GetLastError() };
            if err != ERROR_IO_PENDING {
                if allow_eof_at_start && offset == 0 && is_pipe_eof_error(err) {
                    return Ok(false);
                }
                return Err(io::Error::from_raw_os_error(err as i32));
            }
            let waits = [ev, stop_ev];
            let wait = unsafe { WaitForMultipleObjects(2, waits.as_ptr(), 0, INFINITE) };
            if wait != WAIT_OBJECT_0 {
                unsafe {
                    CancelIoEx(handle, &ov);
                    let mut cancelled = 0u32;
                    GetOverlappedResult(handle, &ov, &mut cancelled, 1);
                }
                return Ok(false);
            }
            let ok2 = unsafe { GetOverlappedResult(handle, &ov, &mut read, 0) };
            if ok2 == 0 {
                let err2 = unsafe { GetLastError() };
                if allow_eof_at_start && offset == 0 && is_pipe_eof_error(err2) {
                    return Ok(false);
                }
                return Err(io::Error::from_raw_os_error(err2 as i32));
            }
            if read == 0 {
                if allow_eof_at_start && offset == 0 {
                    return Ok(false);
                }
                return Err(io::Error::new(
                    io::ErrorKind::UnexpectedEof,
                    "Unexpected EOF reading pipe frame",
                ));
            }
        } else if read == 0 {
            if allow_eof_at_start && offset == 0 {
                return Ok(false);
            }
            return Err(io::Error::new(
                io::ErrorKind::UnexpectedEof,
                "Unexpected EOF reading pipe frame",
            ));
        }
        offset += read as usize;
    }
    Ok(true)
}

fn pipe_write_exact(
    handle: HANDLE,
    ev: HANDLE,
    stop_ev: HANDLE,
    src: &[u8],
) -> io::Result<()> {
    const WRITE_TIMEOUT_MS: u32 = 5000;
    let mut offset = 0usize;
    while offset < src.len() {
        unsafe { ResetEvent(ev) };
        let mut ov: OVERLAPPED = unsafe { std::mem::zeroed() };
        ov.hEvent = ev;
        let mut written = 0u32;
        let ok = unsafe {
            WriteFile(
                handle,
                src[offset..].as_ptr(),
                (src.len() - offset) as u32,
                &mut written,
                &mut ov,
            )
        };
        if ok == 0 {
            let err = unsafe { GetLastError() };
            if err != ERROR_IO_PENDING {
                return Err(io::Error::from_raw_os_error(err as i32));
            }
            let waits = [ev, stop_ev];
            let wait = unsafe { WaitForMultipleObjects(2, waits.as_ptr(), 0, WRITE_TIMEOUT_MS) };
            if wait != WAIT_OBJECT_0 {
                unsafe {
                    CancelIoEx(handle, &ov);
                    let mut cancelled = 0u32;
                    GetOverlappedResult(handle, &ov, &mut cancelled, 1);
                }
                return Err(io::Error::new(
                    io::ErrorKind::TimedOut,
                    "Timed out or stopped while writing to desktop pipe",
                ));
            }
            let ok2 = unsafe { GetOverlappedResult(handle, &ov, &mut written, 0) };
            if ok2 == 0 {
                return Err(io::Error::last_os_error());
            }
        }
        if written == 0 {
            return Err(io::Error::new(
                io::ErrorKind::WriteZero,
                "Zero bytes written to desktop pipe",
            ));
        }
        offset += written as usize;
    }
    Ok(())
}

fn pipe_read_frame_into(
    handle: HANDLE,
    ev: HANDLE,
    stop_ev: HANDLE,
    buf: &mut Vec<u8>,
) -> io::Result<Option<usize>> {
    let mut len_buf = [0u8; 4];
    if !pipe_read_exact(handle, ev, stop_ev, &mut len_buf, true)? {
        return Ok(None);
    }
    let len = u32::from_le_bytes(len_buf) as usize;
    if len == 0 || len > MAX_FRAME_BYTES {
        return Err(io::Error::new(
            io::ErrorKind::InvalidData,
            "Invalid pipe frame length",
        ));
    }
    buf.resize(4 + len, 0);
    buf[..4].copy_from_slice(&len_buf);
    if !pipe_read_exact(handle, ev, stop_ev, &mut buf[4..4 + len], false)? {
        return Err(io::Error::new(
            io::ErrorKind::UnexpectedEof,
            "Truncated pipe frame payload",
        ));
    }
    Ok(Some(len))
}

fn shrink_frame_buf_if_large(buf: &mut Vec<u8>) {
    if buf.capacity() > RETAIN_FRAME_BUF_BYTES {
        buf.clear();
        buf.shrink_to(RETAIN_FRAME_BUF_BYTES);
    }
}

pub fn classify_pipe_connect_error(err: &io::Error) -> (&'static str, String) {
    match err.raw_os_error() {
        Some(c) if c == ERROR_FILE_NOT_FOUND as i32 => (
            "APP_NOT_RUNNING",
            "VaultPass Desktop is not running".to_string(),
        ),
        Some(c) if c == ERROR_ACCESS_DENIED as i32 => (
            "PIPE_ACCESS_DENIED",
            "Access denied connecting to VaultPass Desktop pipe".to_string(),
        ),
        Some(c) if c == ERROR_PIPE_BUSY as i32 => (
            "PIPE_BUSY",
            "VaultPass Desktop IPC pipe is busy".to_string(),
        ),
        _ => (
            "PIPE_CONNECT_ERROR",
            format!("Failed to connect to VaultPass Desktop pipe: {}", err),
        ),
    }
}

pub fn format_error_frame(code: &str, message: &str) -> Vec<u8> {
    let escape = |s: &str| -> String {
        let mut out = String::with_capacity(s.len());
        for ch in s.chars() {
            match ch {
                '\\' => out.push_str("\\\\"),
                '"' => out.push_str("\\\""),
                '\r' => out.push_str("\\r"),
                '\n' => out.push_str("\\n"),
                c if c.is_control() => out.push(' '),
                c => out.push(c),
            }
        }
        out
    };
    format!(
        "{{\"type\":\"error\",\"code\":\"{}\",\"message\":\"{}\"}}",
        escape(code),
        escape(message)
    )
    .into_bytes()
}

fn emit_error_frame_stdout(code: &str, message: &str) {
    let mut stdout = io::stdout().lock();
    let frame = format_error_frame(code, message);
    if let Err(err) = write_frame(&mut stdout, &frame) {
        eprintln!("vaultpass-nmh: failed to write error frame ({}): {}", code, err);
    }
}

fn main() {
    let sid = match current_user_sid() {
        Ok(s) => s,
        Err(e) => {
            emit_error_frame_stdout("SID_ERROR", &e.to_string());
            std::process::exit(1);
        }
    };

    let pipe = match connect_desktop_pipe(&sid) {
        Ok(h) => Arc::new(h),
        Err(e) => {
            let (code, msg) = classify_pipe_connect_error(&e);
            {
                let mut stdin = io::stdin().lock();
                if let Err(read_err) = read_frame(&mut stdin) {
                    eprintln!("vaultpass-nmh: stdin drain failed on connect error: {}", read_err);
                }
            }
            emit_error_frame_stdout(code, &msg);
            std::process::exit(1);
        }
    };

    let raw_stop_ev = unsafe { CreateEventW(std::ptr::null(), 1, 0, std::ptr::null()) };
    if raw_stop_ev.is_null() {
        let err = io::Error::last_os_error();
        emit_error_frame_stdout("EVENT_INIT_ERROR", &format!("CreateEventW failed: {}", err));
        std::process::exit(1);
    }
    let write_ev = unsafe { CreateEventW(std::ptr::null(), 1, 0, std::ptr::null()) };
    if write_ev.is_null() {
        let err = io::Error::last_os_error();
        eprintln!("vaultpass-nmh: writer CreateEventW failed: {}", err);
        emit_error_frame_stdout(
            "EVENT_INIT_ERROR",
            &format!("Writer event initialization failed: {}", err),
        );
        std::process::exit(1);
    }

    let stop_ev = Arc::new(SendHandle(raw_stop_ev));
    let stopped = Arc::new(AtomicBool::new(false));

    let pipe_for_reader = Arc::clone(&pipe);
    let stop_ev_for_reader = Arc::clone(&stop_ev);
    let stopped_for_reader = Arc::clone(&stopped);
    let reader_handle = thread::spawn(move || {
        let read_ev = unsafe { CreateEventW(std::ptr::null(), 1, 0, std::ptr::null()) };
        if read_ev.is_null() {
            let err = io::Error::last_os_error();
            eprintln!("vaultpass-nmh: reader CreateEventW failed: {}", err);
            emit_error_frame_stdout(
                "EVENT_INIT_ERROR",
                &format!("Reader event initialization failed: {}", err),
            );
            std::process::exit(1);
        }
        let mut stdout = io::stdout().lock();
        let mut reader_fault = false;
        let mut frame_buf = Vec::new();
        loop {
            match pipe_read_frame_into(pipe_for_reader.0, read_ev, stop_ev_for_reader.0, &mut frame_buf) {
                Ok(Some(len)) => {
                    if let Err(err) = write_framed_slice(&mut stdout, &frame_buf[..4 + len]) {
                        eprintln!("vaultpass-nmh: stdout write_frame failed: {}", err);
                        reader_fault = true;
                        break;
                    }
                    shrink_frame_buf_if_large(&mut frame_buf);
                }
                Ok(None) => break,
                Err(err) => {
                    eprintln!("vaultpass-nmh: pipe_read_frame failed: {}", err);
                    let frame = format_error_frame(
                        "PIPE_READ_ERROR",
                        &format!("Desktop pipe read error: {}", err),
                    );
                    if let Err(werr) = write_frame(&mut stdout, &frame) {
                        eprintln!("vaultpass-nmh: failed to emit PIPE_READ_ERROR: {}", werr);
                    }
                    reader_fault = true;
                    break;
                }
            }
        }
        if let Err(err) = stdout.flush() {
            eprintln!("vaultpass-nmh: stdout flush failed: {}", err);
        }
        unsafe { CloseHandle(read_ev) };
        if reader_fault {
            std::process::exit(1);
        }
        if !stopped_for_reader.load(Ordering::Acquire) {
            // Desktop exited or closed the pipe: terminate cleanly instead of blocking on stdin forever.
            std::process::exit(0);
        }
    });

    let mut had_error = false;
    {
        let mut stdin = io::stdin().lock();
        let mut frame_buf = Vec::new();
        loop {
            match read_frame_into(&mut stdin, &mut frame_buf) {
                Ok(Some(len)) => {
                    if let Err(err) =
                        pipe_write_exact(pipe.0, write_ev, stop_ev.0, &frame_buf[..4 + len])
                    {
                        eprintln!("vaultpass-nmh: pipe_write_frame failed: {}", err);
                        had_error = true;
                        break;
                    }
                    shrink_frame_buf_if_large(&mut frame_buf);
                }
                Ok(None) => break,
                Err(err) => {
                    eprintln!("vaultpass-nmh: stdin read_frame failed: {}", err);
                    had_error = true;
                    break;
                }
            }
        }
        unsafe { CloseHandle(write_ev) };
    }

    stopped.store(true, Ordering::Release);
    unsafe {
        SetEvent(stop_ev.0);
        CancelIoEx(pipe.0, std::ptr::null());
    }
    if let Err(panic_payload) = reader_handle.join() {
        eprintln!("vaultpass-nmh: reader thread panicked: {:?}", panic_payload);
        had_error = true;
    }
    drop(pipe);
    drop(stop_ev);
    if had_error {
        std::process::exit(1);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Cursor;

    #[test]
    fn native_messaging_framing_round_trip_and_bounds() {
        let mut buf = Vec::new();
        write_frame(&mut buf, b"{\"cmd\":\"status\"}").unwrap();
        write_frame(&mut buf, b"{\"cmd\":\"ping\"}").unwrap();

        let mut cursor = Cursor::new(buf);
        assert_eq!(
            read_frame(&mut cursor).unwrap().as_deref(),
            Some(b"{\"cmd\":\"status\"}".as_slice())
        );
        assert_eq!(
            read_frame(&mut cursor).unwrap().as_deref(),
            Some(b"{\"cmd\":\"ping\"}".as_slice())
        );
        assert_eq!(read_frame(&mut cursor).unwrap(), None);

        // Reject oversized frame header
        let mut bad = Cursor::new((MAX_FRAME_BYTES as u32 + 1).to_le_bytes().to_vec());
        assert!(read_frame(&mut bad).is_err());
    }

    #[test]
    fn resolves_current_windows_user_sid() {
        let sid = current_user_sid().unwrap();
        assert!(sid.starts_with("S-1-"), "Unexpected SID: {}", sid);
    }

    #[test]
    fn classifies_pipe_connect_errors_and_escapes_error_frames() {
        assert_eq!(
            classify_pipe_connect_error(&io::Error::from_raw_os_error(
                ERROR_FILE_NOT_FOUND as i32
            ))
            .0,
            "APP_NOT_RUNNING"
        );
        assert_eq!(
            classify_pipe_connect_error(&io::Error::from_raw_os_error(
                ERROR_ACCESS_DENIED as i32
            ))
            .0,
            "PIPE_ACCESS_DENIED"
        );
        assert_eq!(
            classify_pipe_connect_error(&io::Error::from_raw_os_error(
                ERROR_PIPE_BUSY as i32
            ))
            .0,
            "PIPE_BUSY"
        );
        assert_eq!(
            classify_pipe_connect_error(&io::Error::from_raw_os_error(9999)).0,
            "PIPE_CONNECT_ERROR"
        );

        let frame = format_error_frame("PIPE_READ_ERROR", "bad \"quote\" \\\nline");
        let text = String::from_utf8(frame).unwrap();
        assert_eq!(
            text,
            "{\"type\":\"error\",\"code\":\"PIPE_READ_ERROR\",\"message\":\"bad \\\"quote\\\" \\\\\\nline\"}"
        );
    }
}
