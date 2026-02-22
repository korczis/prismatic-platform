# DEV Console Login BadMapError Fix

## Issue Summary
**Error**: `(BadMapError) expected a map, got: {%Sparkline.Workspace.Workspace{...}, "owner"}`
**Location**: `lib/sparkline_web/controllers/dev_sparkline_console_controller.ex:127` in `login/2`
**Root Cause**: The controller was treating the result of `Workspace.list_user_workspaces/1` as a plain workspace struct, but it actually returns tuples of `{workspace, role}`.

## Investigation Findings

The `Workspace.list_user_workspaces/1` function (in `lib/sparkline/workspace.ex`) returns:
```elixir
select: {w, m.role}  # Returns tuples, not just workspaces
```

The controller was incorrectly accessing the tuple as if it were a struct:
```elixir
# BEFORE (incorrect):
[workspace | _] ->
  put_session(:dev_workspace_id, workspace.id)  # BadMapError!
```

## Fix Applied

### 1. Pattern Matching Fix in `register/2` (Line 77)
```elixir
# AFTER (correct):
[{workspace, _role} | _] ->
  put_session(:dev_workspace_id, workspace.id)  # Works!
```

### 2. Pattern Matching Fix in `login/2` (Line 124)
```elixir
# AFTER (correct):
[{workspace, _role} | _] ->
  put_session(:dev_workspace_id, workspace.id)  # Works!
```

### 3. Helper Function Added (Lines 297-304)
```elixir
defp unwrap_workspace(result) do
  case result do
    {%WorkspaceSchema{} = workspace, _role} -> workspace
    %WorkspaceSchema{} = workspace -> workspace
    other -> raise ArgumentError, "unexpected workspace result: #{inspect(other)}"
  end
end
```

### 4. Regression Test Added
Added comprehensive test in `test/sparkline_web/controllers/dev_sparkline_console_controller_test.exs`:
- Tests successful login with workspace tuple handling
- Verifies session data is correctly set
- Ensures no BadMapError occurs

## Verification

### Test Results
```bash
# All 11 tests pass
DEV_CONSOLE_ENABLED=true mix test test/sparkline_web/controllers/dev_sparkline_console_controller_test.exs
```

### Manual Verification Script
```bash
DEV_CONSOLE_ENABLED=true mix run test_dev_console_login.exs
```

## Files Modified

1. **lib/sparkline_web/controllers/dev_sparkline_console_controller.ex**
   - Fixed pattern matching in `register/2` (line 77)
   - Fixed pattern matching in `login/2` (line 124)
   - Added `unwrap_workspace/1` helper (lines 297-304)

2. **test/sparkline_web/controllers/dev_sparkline_console_controller_test.exs**
   - Added "successfully logs in user with workspace tuple handling" test
   - Ensures regression prevention

## Impact

- **Before**: DEV console login would crash with BadMapError
- **After**: DEV console login works correctly, properly handling workspace tuples
- **Backward Compatible**: Yes, changes are minimal and focused
- **Risk**: Low - only affects DEV console, not production code

## Deployment Notes

No special deployment steps required. The fix:
- Only affects development console (requires `Mix.env() == :dev` and `DEV_CONSOLE_ENABLED=true`)
- Is backward compatible
- Has comprehensive test coverage

## Prevention

To prevent similar issues in the future:
1. Always check the return type of repository functions
2. Use pattern matching to destructure tuples/complex types
3. Add tests that specifically verify data structure handling
4. Consider using `@spec` annotations to make return types explicit

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
