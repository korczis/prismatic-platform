# FallbackController DodoClient Error Handling Fix

## BRAVO SQUAD MISSION: COMPLETE ✅

### Problem Solved
FallbackController was crashing with `FunctionClauseError` because it didn't match error shapes returned by DodoClient, particularly:
- `{:error, %{code: "api_error", message: "..."}}`
- `{:error, %{code: "...", message: "...", details: %{...}}}`

### Solution Implemented

#### 1. Added Pattern Matching for DodoClient Error Maps
```elixir
# Handles: {:error, %{code: "api_error", message: "Failed to deserialize..."}}
def call(conn, {:error, %{code: code, message: message}})
def call(conn, {:error, %{code: code, message: message, details: details}})
```

#### 2. Added DodoClient-Specific Error Atoms
```elixir
def call(conn, {:error, :missing_checkout_url})  # → 502
def call(conn, {:error, :payment_not_found})      # → 404
def call(conn, {:error, :webhook_secret_missing}) # → 500
```

#### 3. Added Req Library Error Handling
```elixir
# Network errors (timeouts, connection refused, etc.)
def call(conn, {:error, %Req.TransportError{reason: reason}}) # → 502

# HTTP response errors from upstream
def call(conn, {:error, %Req.Response{status: status, body: body}})
```

#### 4. Intelligent HTTP Status Mapping
Created `map_error_code_to_status/1` helper that maps error codes to appropriate HTTP statuses:

| Error Code | HTTP Status | Description |
|------------|-------------|-------------|
| `api_error` | 422 | Validation/deserialization errors |
| `validation_error` | 422 | Data validation failed |
| `misconfigured_dodo_api_key` | 500 | Configuration error |
| `parse_error` | 502 | Upstream response parsing failed |
| `payment_not_found` | 404 | Resource not found |
| Unknown codes | 502 | Default for upstream errors |

### Files Modified
- `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline_web/controllers/fallback_controller.ex`

### Files Created
- `/Users/linhnguyen/dev/prismatic-platform/sparkline/test/sparkline_web/controllers/fallback_controller_dodo_errors_test.exs` (13 comprehensive tests)

### Test Results
✅ All 13 tests passing
✅ Compilation successful with `--warnings-as-errors`
✅ No FunctionClauseError crashes

### Error Response Format
All errors now return consistent JSON structure:
```json
{
  "error": {
    "code": "error_code",
    "message": "User-friendly message",
    "details": {...}  // optional, when available
  }
}
```

### Key Improvements
1. **No More 500 Errors for Known Patterns** - Proper status codes returned
2. **Stable API Responses** - No FunctionClauseError crashes
3. **Clear Error Messages** - User-friendly messages for all error types
4. **Upstream Error Isolation** - 502 Bad Gateway for upstream issues
5. **Comprehensive Coverage** - Handles all DodoClient error patterns

## Mission Status: COMPLETE ✅

The FallbackController now properly handles ALL error patterns from DodoClient and returns appropriate HTTP status codes. No more crashes, no more generic 500 errors for known patterns.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
