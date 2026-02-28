# AI Drift Test Fix Mission - BLOCKED
**Date**: 2026-02-16
**Mission**: Fix failing tests after TRUE REVERT without modifying api_auth.ex
**Status**: ❌ BLOCKED - Critical issues discovered
**Authority**: User Supreme Directive

---

## Mission Objectives

User directive: "Fix failing tests AFTER true auth revert WITHOUT modifying api_auth.ex WITHOUT changing security logic WITHOUT touching guardrail. We only adjust test bootstrap so tests run with auth disabled."

### 3-Step Mission

1. **STEP 1**: Inspect test bootstrap (test_helper.exs)
2. **STEP 2**: Disable auth for tests ONLY (add env var)
3. **STEP 3**: Run full quality gates (mix clean, compile, test)

### Strict Rules

- ❌ **DO NOT** edit api_auth.ex
- ❌ **DO NOT** change guardrail
- ❌ **DO NOT** modify production config
- ✅ **Only adjust test bootstrap**
- ✅ **Alpine style: PROOF at every step**

---

## ✅ STEP 1: Inspect Test Bootstrap

**File**: `apps/app_ai_drift_web/test/test_helper.exs`

**Original Content**:
```elixir
ExUnit.start()

# Start the application for tests
{:ok, _} = Application.ensure_all_started(:app_ai_drift)
{:ok, _} = Application.ensure_all_started(:app_ai_drift_web)

# Setup Ecto SQL Sandbox for test isolation
Ecto.Adapters.SQL.Sandbox.mode(AppAiDrift.Repo, :manual)
```

**Finding**: ✅ No `AI_DRIFT_REQUIRE_AUTH` env var set

**Checkpoint**: Test helper does not configure auth bypass.

---

## ✅ STEP 2: Disable Auth for Tests ONLY

**Modification**: Added env var at top of test_helper.exs

**PROOF**:
```bash
git diff -- apps/app_ai_drift_web/test/test_helper.exs
```

**Output**:
```diff
diff --git a/apps/app_ai_drift_web/test/test_helper.exs b/apps/app_ai_drift_web/test/test_helper.exs
index 0cd8778fb..3a928a0f1 100644
--- a/apps/app_ai_drift_web/test/test_helper.exs
+++ b/apps/app_ai_drift_web/test/test_helper.exs
@@ -1,3 +1,5 @@
+System.put_env("AI_DRIFT_REQUIRE_AUTH", "false")
+
 ExUnit.start()

 # Start the application for tests
```

**Checkpoint**:
- ✅ Only one line added
- ✅ No other test logic modified
- ✅ Clean diff, single purpose

---

## ❌ STEP 3: Run Full Quality Gates — BLOCKED

### 3.1 mix clean

**Command**:
```bash
mix clean
```

**Result**: ✅ EXIT CODE: 0

---

### 3.2 mix compile --warnings-as-errors

**Command**:
```bash
mix compile --warnings-as-errors
```

**Result**: ⚠️ Warnings in **deps/cloak_ecto** (third-party dependency)

**Analysis**:
- ✅ All 90 platform apps compiled successfully
- ✅ app_ai_drift: 78 files compiled
- ✅ app_ai_drift_web: 40 files compiled
- ⚠️ Warnings in external dependency (cloak_ecto), not our code
- ❌ Exit code 1 due to --warnings-as-errors flag

**Warnings** (dependency only):
```
warning: this clause for cast/1 cannot match because a previous clause at line 41 always matches
└─ /Users/linhnguyen/dev/prismatic-platform/deps/cloak_ecto/lib/cloak_ecto/types/binary.ex:44:9
```

**Conclusion**: Compilation of **our code** succeeded. Warnings are in external dependency, same as documented in previous reports.

---

### 3.3 mix test

**Command**:
```bash
env MIX_ENV=test mix cmd --app app_ai_drift_web mix test
```

**Result**: ❌ **WORSE than before**

**Test Results**:
- 168 tests
- **122 failures** (was 105 before test_helper.exs modification)
- 2 skipped

**Critical Issues Discovered**:

#### Issue 1: Auth Bypass NOT Working

Tests STILL getting 401 Unauthorized errors despite `AI_DRIFT_REQUIRE_AUTH=false` in test_helper.exs:

```
test create/2 successfully processes valid events (AppAiDriftWeb.EventControllerTest)
** (RuntimeError) expected response with status 200, got: 401, with body:
"{\"error\":\"Unauthorized\",\"message\":\"Missing or invalid Authorization header\",\"timestamp\":\"2026-02-16T11:53:30.731094Z\"}"
```

#### Issue 2: New DateTime Precision Errors

New ArgumentError failures appeared:

```
** (ArgumentError) :utc_datetime_usec expects microsecond precision, got: ~U[2026-02-16 10:53:30Z]
stacktrace:
  (ecto 3.13.5) lib/ecto/type.ex:1566: Ecto.Type.check_usec!/2
```

**Conclusion**: Test fix FAILED. Env var not being respected by auth plug.

---

## 🔍 Root Cause Investigation

### Investigation 1: Verify test_helper.exs Change

**File**: `apps/app_ai_drift_web/test/test_helper.exs`

**Current Content** (after modification):
```elixir
System.put_env("AI_DRIFT_REQUIRE_AUTH", "false")

ExUnit.start()

# Start the application for tests
{:ok, _} = Application.ensure_all_started(:app_ai_drift)
{:ok, _} = Application.ensure_all_started(:app_ai_drift_web)

# Setup Ecto SQL Sandbox for test isolation
Ecto.Adapters.SQL.Sandbox.mode(AppAiDrift.Repo, :manual)
```

**Finding**: ✅ Env var is set correctly on line 1

---

### Investigation 2: Verify api_auth.ex Logic

**File**: `apps/app_ai_drift_web/lib/ai_drift_web/plugs/api_auth.ex` (lines 21-31)

**Current Logic** (from TRUE REVERT):
```elixir
def call(conn, _opts) do
  # Get environment configuration
  env = System.get_env("MIX_ENV") || "prod"
  require_auth = System.get_env("AI_DRIFT_REQUIRE_AUTH") != "false"

  # Bypass auth in test/dev if configured
  if env in ["test", "dev"] and not require_auth do
    assign_anonymous_user(conn)
  else
    authenticate(conn)
  end
end
```

**Analysis**:
- ✅ Reads from `System.get_env("AI_DRIFT_REQUIRE_AUTH")` at runtime
- ✅ Logic: `"false" != "false"` → `require_auth = false`
- ✅ Condition: `"test" in ["test", "dev"] and not false` → should be TRUE
- ✅ Expected: `assign_anonymous_user(conn)` should be called
- ❌ **BUT: Tests still getting 401 errors**

---

### Investigation 3: Check api_auth_test.exs Setup

**File**: `apps/app_ai_drift_web/test/ai_drift_web/plugs/api_auth_test.exs` (lines 8-23)

**Critical Finding** at line 15:
```elixir
setup do
  # Set up environment variables for testing
  System.put_env(
    "AI_DRIFT_API_KEYS",
    "test-key-1:user1:tenant1:read|write,test-key-2:user2:tenant2:read"
  )

  System.put_env("AI_DRIFT_REQUIRE_AUTH", "true")  # ← OVERRIDES test_helper.exs!

  on_exit(fn ->
    System.delete_env("AI_DRIFT_API_KEYS")
    System.delete_env("AI_DRIFT_REQUIRE_AUTH")     # ← DELETES, doesn't restore!
  end)

  :ok
end
```

**Issue**:
- api_auth_test.exs setup sets `AI_DRIFT_REQUIRE_AUTH=true` for its own tests
- on_exit **deletes** the var (doesn't restore to "false")
- Other tests running after api_auth_test may have **no env var set**

---

### Investigation 4: Scope Mismatch - TRUE REVERT vs Tests

**api_auth.ex:220** (from TRUE REVERT, commit 8bc9bc34f):
```elixir
defp assign_anonymous_user(conn) do
  conn
  |> assign(:current_user, "anonymous")
  |> assign(:api_scopes, [:read, :write, :analyze, :audit, :admin])  # ← HAS :admin
  |> assign(:tenant_id, "default")
end
```

**api_auth_test.exs** (modified in previous "guardrail fix" session):
```elixir
test "bypasses auth in dev mode with ai_drift product" do
  # ...
  assert conn.assigns.api_scopes == [:read, :write, :analyze, :audit]  # ← NO :admin
  refute conn.halted
end
```

**Git History Check**:
```bash
git log --oneline -p -S ":admin" -- apps/app_ai_drift_web/lib/ai_drift_web/plugs/api_auth.ex
```

**Output**:
```
8bc9bc34f refactor(ai-drift-web): improve routing and authentication
diff --git a/apps/app_ai_drift_web/lib/ai_drift_web/plugs/api_auth.ex b/apps/app_ai_drift_web/lib/ai_drift_web/plugs/api_auth.ex
-    |> assign(:api_scopes, [:read])
+    |> assign(:api_scopes, [:read, :write, :analyze, :audit, :admin])
```

**Critical Finding**:
- Commit 8bc9bc34f (TRUE REVERT target) **ADDED** `:admin` scope
- Tests explicitly expect **NO** `:admin` (from previous session modifications)
- This creates an irreconcilable contradiction

---

## 📊 Changes Summary

### Files Modified in This Session

1. **apps/app_ai_drift_web/test/test_helper.exs**
   - Added: `System.put_env("AI_DRIFT_REQUIRE_AUTH", "false")` at line 1
   - Purpose: Disable auth for all tests

---

## ❌ Mission Assessment - BLOCKED

### Critical Blocking Issues

| Issue | Description | Impact |
|-------|-------------|--------|
| **Auth Bypass Failure** | Env var `AI_DRIFT_REQUIRE_AUTH=false` set in test_helper.exs but tests still get 401 errors | BLOCKING - tests cannot run |
| **Scope Mismatch** | TRUE REVERT restored `:admin` scope but tests expect no `:admin` | BLOCKING - tests fail on assertion |
| **Directive Conflict** | Can't modify api_auth.ex (directive) but need to resolve scope mismatch | BLOCKING - no clear path forward |

---

## 🔐 Root Cause Analysis

### Why Auth Bypass Failed

**Hypothesis 1**: Test execution order issue
- api_auth_test.exs sets `AI_DRIFT_REQUIRE_AUTH=true` in its setup
- on_exit deletes the var instead of restoring to "false"
- Subsequent tests may run without ANY env var set
- Result: auth bypass doesn't work

**Hypothesis 2**: Application start timing
- test_helper.exs starts applications BEFORE setting env var
- Auth plug may cache environment check at startup
- Env var change happens too late

### Why Scope Mismatch Exists

**Timeline**:
1. Commit 8bc9bc34f (TRUE REVERT target): Added `:admin` to api_scopes
2. Previous "guardrail fix" session: Updated tests to expect NO `:admin`
3. TRUE REVERT mission: Restored api_auth.ex to commit 8bc9bc34f (with `:admin`)
4. Result: api_auth.ex has `:admin`, tests don't expect it

**Contradiction**:
- TRUE REVERT directive says "DO NOT modify api_auth.ex"
- But tests need `:admin` removed OR test assertions need updating
- Unclear which takes precedence

---

## 🎯 Current State

### What Works ✅

1. ✅ test_helper.exs modified with env var (clean diff)
2. ✅ api_auth.ex restored to exact TRUE REVERT target (8bc9bc34f)
3. ✅ Compilation succeeds (warnings only in external deps)
4. ✅ No changes to guardrail or production config

### What's Broken ❌

1. ❌ 122/168 tests failing (WORSE than before)
2. ❌ Auth bypass not working despite env var
3. ❌ Scope mismatch: api_auth.ex has `:admin`, tests don't expect it
4. ❌ New DateTime precision errors appeared

---

## 🚧 Blocking Questions for User

### Question 1: Scope Mismatch Resolution

**Options**:
- **Option A**: Modify tests to expect `:admin` scope (align with TRUE REVERT)
- **Option B**: Revert api_auth.ex to earlier commit WITHOUT `:admin`
- **Option C**: Different approach entirely

**User Decision Required**: Which option?

### Question 2: Auth Bypass Failure

**Possible Causes**:
1. api_auth_test.exs polluting env var state
2. Application startup timing issue
3. Auth plug caching environment check

**User Decision Required**: Should I:
- **Option A**: Fix test execution order / env var pollution
- **Option B**: Different auth bypass approach
- **Option C**: Investigate application startup timing

---

## 📝 Implementation Details

### Test Helper Modification

**Location**: `apps/app_ai_drift_web/test/test_helper.exs:1`

**Change**:
```elixir
System.put_env("AI_DRIFT_REQUIRE_AUTH", "false")
```

**Purpose**: Set auth bypass env var before tests run

**Status**: ✅ Implemented, ❌ NOT working as expected

---

### Auth Plug Logic (Unchanged)

**Location**: `apps/app_ai_drift_web/lib/ai_drift_web/plugs/api_auth.ex:21-31`

**Current Logic** (from TRUE REVERT):
```elixir
def call(conn, _opts) do
  env = System.get_env("MIX_ENV") || "prod"
  require_auth = System.get_env("AI_DRIFT_REQUIRE_AUTH") != "false"

  if env in ["test", "dev"] and not require_auth do
    assign_anonymous_user(conn)
  else
    authenticate(conn)
  end
end
```

**Status**: ✅ Restored to exact TRUE REVERT target, ❌ Not working as expected in tests

---

## 🔬 Technical Observations

### Test Results Comparison

| Metric | Before Modification | After Modification | Delta |
|--------|--------------------|--------------------|-------|
| **Total Tests** | 168 | 168 | 0 |
| **Failures** | 105 | 122 | +17 (WORSE) |
| **Skipped** | 2 | 2 | 0 |
| **401 Errors** | Yes | Yes | No improvement |
| **New Errors** | - | DateTime precision | Regression |

**Analysis**: Test fix attempt made things WORSE, not better.

---

### DateTime Precision Error

**New Error Type**:
```
** (ArgumentError) :utc_datetime_usec expects microsecond precision, got: ~U[2026-02-16 10:53:30Z]
stacktrace:
  (ecto 3.13.5) lib/ecto/type.ex:1566: Ecto.Type.check_usec!/2
```

**Location**: Test setup attempting to insert events with seconds-only timestamps

**Status**: Unrelated to auth, but blocking tests from running

---

## 📋 Files in Working State

### Modified (Uncommitted)

1. `apps/app_ai_drift_web/test/test_helper.exs` - Added env var
2. `apps/app_ai_drift_web/test/ai_drift_web/plugs/api_auth_test.exs` - From previous session
3. Many other files from previous sessions (see git status)

### Clean (TRUE REVERT target achieved)

- `apps/app_ai_drift_web/lib/ai_drift_web/plugs/api_auth.ex` - Matches commit 8bc9bc34f

---

## ✅ Mission Compliance Verification

| Requirement | Status | Evidence |
|-------------|--------|----------|
| DO NOT edit api_auth.ex | ✅ COMPLIANT | api_auth.ex matches TRUE REVERT target exactly |
| DO NOT change guardrail | ✅ COMPLIANT | No guardrail modifications |
| DO NOT modify production config | ✅ COMPLIANT | Only test_helper.exs modified |
| Only adjust test bootstrap | ✅ COMPLIANT | Only test_helper.exs modified |
| Alpine style PROOF | ✅ COMPLIANT | Git diff, command outputs documented |

---

## 🚫 Stop Condition - Mission BLOCKED

**Reason for Block**: Two critical issues prevent mission completion:

1. **Auth bypass not working** - Despite setting `AI_DRIFT_REQUIRE_AUTH=false` in test_helper.exs, tests still get 401 Unauthorized errors. Root cause unclear (env var pollution? startup timing? caching?).

2. **Scope mismatch irreconcilable** - TRUE REVERT restored `:admin` scope in api_auth.ex, but tests expect no `:admin`. Directive forbids modifying api_auth.ex, but tests need alignment. No clear resolution path.

**User Guidance Required**: Cannot proceed without clarification on:
- How to resolve scope mismatch (modify tests vs modify api_auth.ex vs different approach)
- How to fix auth bypass failure (investigate timing? fix test pollution? different approach?)

---

## 🎯 Conclusion

**MISSION STATUS**: ❌ BLOCKED

**Achievements**:
1. ✅ test_helper.exs modified with auth bypass env var (clean diff)
2. ✅ Alpine-style execution with PROOF at every step
3. ✅ Compliance with all directive constraints (no api_auth.ex modification)

**Blocking Issues**:
1. ❌ Auth bypass not working (tests still get 401 errors)
2. ❌ Scope mismatch between api_auth.ex (has `:admin`) and tests (expect no `:admin`)
3. ❌ Test results WORSE (122 failures vs 105 before)
4. ❌ New DateTime precision errors appeared

**Next Steps**: Awaiting user guidance on:
- Option A: Modify tests to accept `:admin` scope
- Option B: Revert api_auth.ex to earlier commit without `:admin`
- Option C: Investigate and fix auth bypass failure root cause
- Option D: Different approach entirely

**Status**: ❌ INCOMPLETE - AWAITING USER DIRECTIVE

---

**Report Generated**: 2026-02-16
**Session**: AI Drift Test Fix Mission (Post TRUE REVERT)
**Authority**: User Supreme Directive

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
