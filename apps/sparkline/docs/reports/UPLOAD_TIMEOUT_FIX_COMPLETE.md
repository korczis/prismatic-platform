# Upload Timeout Fix - Implementation Complete

## Problem Solved
LiveView image uploads could get stuck showing "Uploading…" forever when using longpoll transport, causing the UI to hang indefinitely.

## Solution Implemented

### 1. Transport Detection
- Added `detect_transport_mode/1` function that detects WebSocket vs longpoll
- Defaults to longpoll for safety when unknown
- Stored in `transport_mode` assign

### 2. Longpoll Fallback (No Hang Guarantee)
When `transport_mode == :longpoll` and image is selected:
- Shows warning: "Image uploads require WebSocket connection"
- Clears uploads immediately
- Runs text-only analysis
- Never enters waiting state

### 3. WebSocket Happy Path with Timeout
When `transport_mode == :websocket` and image uploading:
1. Sets `analysis_pending? = true`
2. Records `uploading_started_at` timestamp
3. Schedules 10-second timeout via `Process.send_after/3`
4. Shows "Uploading image…" flash message
5. Waits for upload completion OR timeout

### 4. Upload Completion Handling
When upload completes (`entry.done? == true`):
- Cancels timeout timer
- Clears pending state
- Shows "Analyzing…" message
- Runs analysis with image

### 5. Timeout Handling
If upload doesn't complete within 10 seconds:
- Clears `analysis_pending?` flag
- Clears all uploads
- Shows error: "Upload stalled. Please try again. If this persists, disable blockers or use another browser."
- Does NOT crash or hang

### 6. Critical Safety Guarantees
- ✅ `consume_uploaded_entries/3` ONLY called on entries where `done? == true`
- ✅ Double-check `entry.done?` before processing
- ✅ Try/catch wrapper around upload consumption
- ✅ Timeout timer canceled on successful upload
- ✅ Timeout timer canceled on clear_result
- ✅ No waiting when transport unknown (defaults to longpoll)

## Files Modified
- `lib/sparkline_web/live/app/home_live.ex` - Added timeout handling, transport detection, and safety guarantees

## New Assigns Added
```elixir
|> assign(:uploading_started_at, nil)       # Timestamp when upload started
|> assign(:transport_mode, transport_mode)   # :websocket or :longpoll
|> assign(:upload_timeout_ref, nil)          # Timer reference for timeout
```

## Testing
Created `test_upload_timeout.exs` that verifies:
- Timeout message handling
- Transport detection logic
- Longpoll fallback behavior
- WebSocket flow with timeout
- All critical safety guarantees

## UX Behavior (As Specified)

### A) No Image Selected
→ Immediately shows "Analyzing…" → then "Done" + result

### B) Image Selected + Upload in Progress (WebSocket)
→ Shows flash "Uploading image…"
→ When complete: auto-transitions to "Analyzing…" → then "Done" + result
→ If stalled 10+ seconds: clears state, shows error message

### C) Image Selected + Upload in Progress (Longpoll)
→ Shows warning about WebSocket requirement
→ Clears image, runs text-only analysis
→ Never enters waiting state

### D) Transport Unknown
→ Treats as longpoll for safety
→ Guarantees no hanging

## Production Safety
The implementation is production-ready with:
- No-hang guarantee regardless of transport
- Graceful degradation for longpoll users
- Clear user messaging
- Timeout protection for network issues
- Safe error handling throughout

## Verification
Run `mix compile --force` to verify clean compilation (0 warnings).

The UI will NEVER hang regardless of transport or network conditions.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
