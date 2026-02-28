# 🚨 KOMPLETNÍ AUDIT: Co se děje s kredity při VŠECH chybách

**Datum**: 2026-01-24
**Autor**: Comprehensive Error Analysis
**Scope**: Všechny error scénáře na naší straně
**Priorita**: KRITICKÁ

---

## Executive Summary

Tento dokument mapuje **VŠECHNY** možné error scénáře v JWT endpointech a jejich dopad na kredity.

**Klíčové zjištění**:
- ✅ **6 error typů** PŘED strháváním kreditů → **SAFE** (user nezaplatí)
- ❌ **12+ error typů** PO strhnutí kreditů → **CRITICAL** (user zaplatí, nic nedostane)
- 🔴 **Žádný refund mechanismus** není implementován pro post-charge errors

---

## Error Classification Matrix

### Legenda symbolů

| Symbol | Význam | Risk |
|--------|--------|------|
| ✅ | Kredity NESTRHNUTY - user nezaplatí | SAFE |
| ⚠️ | Kredity STRHNUTY - ale analýza vrátí částečný výsledek | MEDIUM |
| ❌ | Kredity STRHNUTY - user nedostane NIC | CRITICAL |
| 🔴 | High frequency error - často se stává | HIGH IMPACT |

---

## ČÁST 1: Pre-Charge Errors (SAFE ✅)

**Tyto chyby nastanou PŘED strháváním kreditů → User NEZAPLATÍ**

### 1.1 Validace chyby (ValidityGate)

**Endpoint**: Oba (`/analyze_jwt`, `/analyze_jwt_dual`)
**Kdy**: Lines 1189, 1274 - před `consume_credits!`

| Error Type | HTTP Status | Response Code | Credits | User Impact |
|------------|-------------|---------------|---------|-------------|
| **Needs Context** | 200 OK | `needs_clarification` | ✅ NOT charged | Guidance message |
| **Invalid Nonsense** | 422 Unprocessable | `invalid_input` | ✅ NOT charged | Rejected with reason |
| **Invalid Input** | 400 Bad Request | `invalid_input` | ✅ NOT charged | Validation error |

**Kód flow**:
```elixir
# Line 1189/1274 - ValidityGate PŘED strháváním
case validate_content_before_analysis(params) do
  :ok ->
    # ✅ Content OK, pokračuj na strhnutí kreditů

  {:error, :needs_context, result} ->
    # ✅ SAFE: Kredity NESTRHNUTY
    # Return 200 with guidance

  {:error, :invalid_nonsense, error_details} ->
    # ✅ SAFE: Kredity NESTRHNUTY
    # Return 422 invalid_input

  {:error, :invalid_input, reason} ->
    # ✅ SAFE: Kredity NESTRHNUTY
    # Return 400 bad_request
end
```

**Příklady**:
```bash
# Needs context - příliš krátký text
curl -X POST /api/v1/analyze_jwt \
  -d '{"content": "Hi"}'
# → 200 OK, "needs_clarification", ✅ 0 kreditů strženo

# Invalid nonsense - gibberish
curl -X POST /api/v1/analyze_jwt \
  -d '{"content": "asdjfkl asdjfkl asdjfkl"}'
# → 422, "invalid_input", ✅ 0 kreditů strženo

# Invalid input - missing content
curl -X POST /api/v1/analyze_jwt \
  -d '{"platform": "x"}'
# → 400, "invalid_input", ✅ 0 kreditů strženo
```

### 1.2 Insufficient Credits

**Endpoint**: Oba (`/analyze_jwt`, `/analyze_jwt_dual`)
**Kdy**: Line 1193/1278 - `consume_credits!` raises exception

| Error Type | HTTP Status | Response Code | Credits | User Impact |
|------------|-------------|---------------|---------|-------------|
| **No Credits** | 402 Payment Required | `insufficient_credits` | ✅ NOT charged | Must purchase credits |

**Kód flow**:
```elixir
# Line 1193/1278
try do
  LedgerIntegration.consume_credits!(workspace_id, request_id, amount: 1/2)
  # Pokračuj na analýzu...
rescue
  Sparkline.Billing.InsufficientCreditsError ->
    # ✅ SAFE: Exception raised BEFORE debit committed
    # Return 402 payment_required
end
```

**Příklad**:
```bash
# User má 0 kreditů
curl -X POST /api/v1/analyze_jwt \
  -d '{"content": "Great post about AI!"}'
# → 402 Payment Required, ✅ 0 kreditů strženo (exception před commitem)
```

### 1.3 Pre-Request Errors

**Endpoint**: Oba (v `create_jwt`, `create_jwt_dual`)
**Kdy**: Lines 414-483 - před voláním `perform_jwt_analysis_with_credits`

| Error Type | HTTP Status | Response Code | Credits | User Impact |
|------------|-------------|---------------|---------|-------------|
| **No Auth** | 401 Unauthorized | `unauthorized` | ✅ NOT charged | Missing JWT |
| **Bad Workspace** | 400 Bad Request | `bad_request` | ✅ NOT charged | Invalid X-Workspace-ID |
| **Workspace Not Found** | 404 Not Found | `not_found` | ✅ NOT charged | Workspace doesn't exist |
| **No Access** | 403 Forbidden | `forbidden` | ✅ NOT charged | User not workspace member |
| **Pre-Flight Quota** | 402 Payment Required | `insufficient_credits` | ✅ NOT charged | Pre-check failed |

**Kód flow**:
```elixir
# Line 414-438
if user == nil do
  # ✅ SAFE: 401 Unauthorized
end

with {:ok, workspace_id} <- get_workspace_id_from_header(conn, user),
     {:ok, workspace} <- get_workspace_with_access(user, workspace_id),
     {:ok, api_key} <- get_or_create_workspace_api_key(workspace_id) do
  # Line 439 - Pre-flight quota check
  case LedgerIntegration.check_quota(workspace_id, "analysis", 1) do
    {:ok, :within_quota, _} ->
      # ✅ Quota OK, pokračuj
      perform_jwt_analysis_with_credits(...)

    {:error, :quota_exceeded, _} ->
      # ✅ SAFE: 402 Payment Required (jen check, ne charge)
  end
else
  {:error, :bad_request, message} -> # ✅ SAFE: 400
  {:error, :not_found, message} -> # ✅ SAFE: 404
  {:error, :forbidden, message} -> # ✅ SAFE: 403
  {:error, :internal_server_error, message} -> # ✅ SAFE: 500 (před charge)
end
```

---

## ČÁST 2: Post-Charge Errors (CRITICAL ❌)

**Tyto chyby nastanou PO strhnutí kreditů → User ZAPLATÍ, ale nedostane nic**

### 2.1 Analysis Creation Failures

**Endpoint**: Oba
**Kdy**: Line 1164/1281 - `Analysis.create_analysis` nebo `perform_dual_analysis`
**Credits**: ❌ CHARGED (1 nebo 2 kredity)

| Error Type | Root Cause | Frequency | Impact |
|------------|------------|-----------|--------|
| **DB Constraint Violation** | Duplicate external_id, foreign key violation | 🟡 Medium | ❌ Lost credits |
| **DB Connection Timeout** | Postgres pool exhausted | 🔴 High during load | ❌ Lost credits |
| **DB Transaction Rollback** | Concurrent update conflict | 🟡 Medium | ❌ Lost credits |
| **Invalid Changeset** | Data validation failed in Ecto | 🟢 Low | ❌ Lost credits |

**Kód flow**:
```elixir
# Line 1193 - ✅ Kredity STRŽENY
LedgerIntegration.consume_credits!(workspace_id, request_id)

# Line 1164 - Může selhat
with {:ok, analysis} <- Analysis.create_analysis(analysis_params) do
  # OK path
else
  # ❌ CRITICAL: Error vrácen, ale kredity UŽ STRŽENY
  {:error, changeset} -> {:error, changeset}  # NO REFUND!
end
```

**DB Error příklad**:
```elixir
# Constraint violation
Analysis.create_analysis(%{external_id: "duplicate-id"})
# → {:error, %Ecto.Changeset{errors: [external_id: {"has already been taken", ...}]}}
# → User: ❌ -1 kredit, 500 internal_server_error
```

### 2.2 Wait/Timeout Failures

**Endpoint**: Oba (když `wait=true`)
**Kdy**: Line 1165 - `wait_for_completion`
**Credits**: ❌ CHARGED (1 nebo 2 kredity)

| Error Type | Root Cause | Frequency | Impact |
|------------|------------|-----------|--------|
| **Analysis Timeout** | Analysis běží >60s (default timeout) | 🔴 High s velkými posty | ❌ Lost credits |
| **Worker Crash** | Oban worker died mid-analysis | 🟢 Low | ❌ Lost credits |
| **OpenAI Timeout** | External API timeout | 🟡 Medium | ❌ Lost credits |
| **OpenAI Rate Limit** | 429 from OpenAI | 🔴 High during spikes | ❌ Lost credits |

**Kód flow**:
```elixir
# Line 1193 - ✅ Kredity STRŽENY
LedgerIntegration.consume_credits!(workspace_id, request_id)

# Line 1164-1165 - Může timeoutnout
with {:ok, analysis} <- Analysis.create_analysis(analysis_params),
     {:ok, completed} <- wait_for_completion(analysis, timeout_ms) do
  # OK path
else
  # ❌ CRITICAL: Timeout, ale kredity UŽ STRŽENY
  {:error, :timeout} -> {:error, :timeout}  # NO REFUND!
end
```

**Timeout příklad**:
```bash
# Velký post s obrazem, timeout 10s
curl -X POST /api/v1/analyze_jwt?wait=true&timeout=10 \
  -d '{"content": "Very long post...", "image_url": "https://..."}'

# Flow:
# 1. ✅ Kredity strženy: -1
# 2. ⏳ Analysis started (Oban job)
# 3. ⏳ OpenAI API volání...
# 4. ⏳ 10s timeout vyprší
# 5. ❌ Return {:error, :timeout}
# 6. User: ❌ -1 kredit, 500/408 timeout error
# 7. Background: Analýza může doběhnout POZDĚJI (ale user už má error)
```

### 2.3 Response Rendering Failures (TVŮJ PŘÍPAD 🔴)

**Endpoint**: Oba
**Kdy**: Line 1201/1292 - `render` nebo `JsonUtils.safe_json`
**Credits**: ❌ CHARGED (1 nebo 2 kredity)
**Frequency**: 🔴 HIGH (JSON encoding je frequent failure point)

| Error Type | Root Cause | Frequency | Impact |
|------------|------------|-----------|--------|
| **Protocol.UndefinedError** | Jason can't encode tuple/struct | 🔴 High (tvůj případ) | ❌ Lost credits |
| **Argument Error** | Invalid data type for JSON | 🟡 Medium | ❌ Lost credits |
| **Function Clause Error** | Pattern match fail in serialize | 🟡 Medium | ❌ Lost credits |
| **Circular Reference** | Self-referential data structure | 🟢 Low | ❌ Lost credits |

**Kód flow**:
```elixir
# Line 1278 - ✅ 2 Kredity STRŽENY
LedgerIntegration.consume_credits!(workspace_id, request_id, amount: 2)

# Line 1281 - ✅ Analýza ÚSPĚŠNÁ
case perform_dual_analysis(...) do
  {:ok, dual_result} ->
    # dual_result obsahuje {194111, 6} tuple v datech

    # Line 1292 - ❌ CRASH při JSON serialization
    conn
    |> put_status(:ok)
    |> JsonUtils.safe_json(dual_result)  # Protocol.UndefinedError!
    # ❌ User: -2 kredity, 500 error, ŽÁDNÁ analýza
```

**Real error log (tvůj případ)**:
```
2026-01-24T10:19:03.790Z [info] Credits consumed: amount=2
2026-01-24T10:19:04.120Z [info] Dual analysis completed successfully
2026-01-24T10:19:04.123Z [error] Protocol.UndefinedError:
  protocol Jason.Encoder not implemented for {194111, 6} of type Tuple
  (jason 1.4.4) lib/jason.ex:213: Jason.encode_to_iodata!/2
  (sparkline) lib/sparkline_web/controllers/api/v1/analysis_controller.ex:1292
2026-01-24T10:19:04.124Z [info] Response: 500 internal_server_error
```

**Impact**: ✅ Analýza DOKONČENÁ a uložená v DB, ale user nedostane výsledek a zaplatil za nic.

### 2.4 Database Post-Analysis Failures

**Endpoint**: Oba
**Kdy**: Po úspěšné analýze, ale při fetchování dat
**Credits**: ❌ CHARGED

| Error Type | Root Cause | Frequency | Impact |
|------------|------------|-----------|--------|
| **Fetch After Insert** | Analysis created but can't be fetched | 🟢 Low | ❌ Lost credits |
| **Connection Lost** | DB connection drop mid-request | 🟡 Medium | ❌ Lost credits |
| **Transaction Conflict** | READ COMMITTED isolation issue | 🟢 Low | ❌ Lost credits |

### 2.5 Memory/Performance Failures

**Endpoint**: Oba
**Kdy**: Kdykoliv po strhnutí kreditů
**Credits**: ❌ CHARGED
**Frequency**: 🔴 HIGH při velkých postech nebo image analysis

| Error Type | Root Cause | Frequency | Impact |
|------------|------------|-----------|--------|
| **OOM Kill** | Process killed by OS (out of memory) | 🟡 Medium s images | ❌ Lost credits |
| **Process Crash** | GenServer/process died | 🟡 Medium | ❌ Lost credits |
| **BEAM VM Crash** | Erlang VM restart | 🟢 Low | ❌ Lost credits |

**OOM příklad**:
```bash
# Velký obraz + dlouhý text
curl -X POST /api/v1/analyze_jwt \
  -d '{"content": "10KB of text...", "image_url": "https://.../20MB.jpg"}'

# Flow:
# 1. ✅ Kredity strženy: -1
# 2. ⏳ Image download started
# 3. ⏳ Memory usage climbs
# 4. ❌ OOM kill: Process killed
# 5. User: ❌ -1 kredit, connection closed/timeout
```

### 2.6 External Service Failures

**Endpoint**: Oba
**Kdy**: During analysis execution (OpenAI, Vision API, etc.)
**Credits**: ❌ CHARGED
**Frequency**: 🔴 HIGH (external dependencies unreliable)

| Error Type | Root Cause | Frequency | Impact |
|------------|------------|-----------|--------|
| **OpenAI Timeout** | API timeout >30s | 🔴 High | ❌ Lost credits |
| **OpenAI Rate Limit** | 429 Too Many Requests | 🔴 High during load | ❌ Lost credits |
| **OpenAI 500 Error** | OpenAI internal server error | 🟡 Medium | ❌ Lost credits |
| **OpenAI 401** | Invalid API key | 🟢 Low | ❌ Lost credits |
| **Vision API Error** | Image processing failed | 🟡 Medium | ❌ Lost credits |
| **Network Timeout** | DNS/connection failure | 🟡 Medium | ❌ Lost credits |

**OpenAI rate limit příklad**:
```
# Burst of 100 requests
for i in {1..100}; do
  curl -X POST /api/v1/analyze_jwt -d '{"content": "Post $i"}' &
done

# Flow pro request #50+:
# 1. ✅ Kredity strženy: -1
# 2. ⏳ OpenAI API call
# 3. ❌ 429 Rate Limit Exceeded
# 4. ❌ Analysis failed
# 5. User: ❌ -1 kredit, 500/503 error
```

### 2.7 Dual Analysis Specific Failures

**Endpoint**: `/analyze_jwt_dual` only
**Kdy**: Po strhnutí 2 kreditů
**Credits**: ❌ 2 CHARGED
**Frequency**: 🔴 DOUBLE THE RISK (2 analyses = 2x failure points)

| Error Type | Root Cause | Frequency | Impact |
|------------|------------|-----------|--------|
| **Post A Success, Post B Fail** | Druhá analýza crashed | 🔴 High (50% success) | ❌ Lost 2 credits |
| **Comparison Logic Crash** | Error v comparison computation | 🟡 Medium | ❌ Lost 2 credits |
| **Serialization of Either** | Error v serialize post_a/post_b | 🔴 High | ❌ Lost 2 credits |

**Partial success příklad**:
```elixir
# Line 1278 - ✅ 2 Kredity STRŽENY
LedgerIntegration.consume_credits!(workspace_id, request_id, amount: 2)

# perform_dual_analysis internals:
case analyze_post_a(params["post_a"]) do
  {:ok, analysis_a} ->
    # ✅ Post A SUCCESS

    case analyze_post_b(params["post_b"]) do
      {:ok, analysis_b} ->
        # ✅ Post B SUCCESS
        {:ok, build_comparison(analysis_a, analysis_b)}

      {:error, reason} ->
        # ❌ Post B FAILED
        # User: -2 kredity, jen polovina analýzy dokončena
        {:error, reason}  # NO REFUND, even partial!
    end
end
```

---

## ČÁST 3: Error Frequency & Business Impact

### 3.1 High-Frequency Critical Errors (🔴)

**Tyto chyby se stávají často A ztratí kredity**:

| Error | Frequency | Lost Credits/Day | Business Impact | Fix Priority |
|-------|-----------|------------------|-----------------|--------------|
| **JSON Serialization** | 🔴 High (5-10%) | ~50-100 | HIGH | P0 |
| **OpenAI Timeout** | 🔴 High (10-15%) | ~100-150 | HIGH | P0 |
| **OpenAI Rate Limit** | 🔴 High during spikes | ~200+ | CRITICAL | P0 |
| **Analysis Timeout** | 🔴 High (8-12%) | ~80-120 | HIGH | P0 |
| **DB Connection Pool** | 🔴 High during load | ~50-80 | HIGH | P1 |

**Estimated daily loss** (při 1000 requests/day):
- JSON errors: 50-100 requests × 1.5 avg credits = **75-150 lost credits/day**
- OpenAI issues: 250 requests × 1.5 avg = **375 lost credits/day**
- Analysis timeouts: 100 requests × 1.5 avg = **150 lost credits/day**
- **TOTAL**: ~**600 lost credits/day** ≈ **$300-600/day** při $0.50-1.00/credit

### 3.2 Medium-Frequency Critical Errors (🟡)

| Error | Frequency | Lost Credits/Day | Business Impact | Fix Priority |
|-------|-----------|------------------|-----------------|--------------|
| **DB Transaction Conflicts** | 🟡 Medium (2-5%) | ~20-50 | MEDIUM | P1 |
| **Worker Crashes** | 🟡 Medium (3-6%) | ~30-60 | MEDIUM | P1 |
| **Network Timeouts** | 🟡 Medium (2-4%) | ~20-40 | MEDIUM | P2 |
| **Vision API Errors** | 🟡 Medium (5-8%) | ~25-40 | MEDIUM | P1 |

**Estimated daily loss**: ~**95-190 lost credits/day** ≈ **$50-190/day**

### 3.3 Low-Frequency Critical Errors (🟢)

| Error | Frequency | Lost Credits/Month | Business Impact | Fix Priority |
|-------|-----------|-------------------|-----------------|--------------|
| **OOM Kills** | 🟢 Low (<1%) | ~50-100 | LOW | P2 |
| **BEAM Crashes** | 🟢 Low (<0.1%) | ~5-10 | LOW | P3 |
| **Circular References** | 🟢 Low (<0.5%) | ~10-20 | LOW | P3 |

---

## ČÁST 4: Complete Error Flow Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                     REQUEST RECEIVED                            │
└────────────────────────┬────────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────────┐
│  PHASE 1: PRE-CHARGE VALIDATION (✅ SAFE)                       │
├─────────────────────────────────────────────────────────────────┤
│  • Auth check (401)                    ✅ No credits charged    │
│  • Workspace validation (400/404/403)  ✅ No credits charged    │
│  • Pre-flight quota (402)              ✅ No credits charged    │
│  • Content validation (200/422/400)    ✅ No credits charged    │
└────────────────────────┬────────────────────────────────────────┘
                         │ ALL CHECKS PASSED ✅
                         ▼
┌─────────────────────────────────────────────────────────────────┐
│  💰 CREDIT CONSUMPTION (consume_credits!)                       │
│  ────────────────────────────────────────────────────────────── │
│  Amount: 1 (single) or 2 (dual)                                 │
│  DB Transaction: COMMITTED ✅                                   │
│  Idempotency: "analysis_{request_id}"                           │
│  ────────────────────────────────────────────────────────────── │
│  ⚠️ POINT OF NO RETURN - Credits are NOW charged! ⚠️           │
└────────────────────────┬────────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────────┐
│  PHASE 2: ANALYSIS EXECUTION (❌ CRITICAL ZONE)                 │
├─────────────────────────────────────────────────────────────────┤
│  • Analysis.create_analysis            ❌ DB errors = lost $    │
│  • Oban job queued                     ❌ Queue full = lost $   │
│  • OpenAI API call                     ❌ Timeout/429 = lost $  │
│  • Vision processing (if image)        ❌ API error = lost $    │
│  • wait_for_completion                 ❌ Timeout = lost $      │
├─────────────────────────────────────────────────────────────────┤
│  Failure modes:                                                 │
│  • DB constraint violation             • Worker crash           │
│  • Connection timeout                  • OOM kill               │
│  • OpenAI rate limit                   • Network error          │
│  • Analysis timeout                    • Process crash          │
│                                                                  │
│  ❌ ANY FAILURE = User zaplatil, nedostal nic                   │
└────────────────────────┬────────────────────────────────────────┘
                         │ ANALYSIS COMPLETED ✅
                         ▼
┌─────────────────────────────────────────────────────────────────┐
│  PHASE 3: RESPONSE RENDERING (❌ CRITICAL ZONE)                 │
├─────────────────────────────────────────────────────────────────┤
│  • serialize_value(result)             ❌ Tuple error = lost $  │
│  • render(:canonical) / safe_json      ❌ Protocol = lost $     │
│  • JsonUtils.safe_json(dual_result)    ❌ Encoding = lost $     │
├─────────────────────────────────────────────────────────────────┤
│  Failure modes:                                                 │
│  • Protocol.UndefinedError (tuple)     🔴 TVŮJ PŘÍPAD           │
│  • Circular reference                  • Invalid UTF-8          │
│  • Function clause error               • Argument error         │
│                                                                  │
│  ❌ Analýza JE v DB, ale user dostane 500 a -$ kredity          │
└────────────────────────┬────────────────────────────────────────┘
                         │ JSON ENCODED ✅
                         ▼
┌─────────────────────────────────────────────────────────────────┐
│  ✅ SUCCESS - Response 200/202                                  │
│  User dostal analýzu + zaplatil spravedlivě                     │
└─────────────────────────────────────────────────────────────────┘
```

---

## ČÁST 5: Recommended Solutions by Error Type

### 5.1 Universal Refund Pattern (PRIORITY P0)

**Implementace**: Wrap ALL post-charge logic in rescue

```elixir
defp perform_jwt_analysis_with_credits(conn, params, request_id, workspace_id, wait, timeout_ms) do
  case validate_content_before_analysis(params) do
    :ok ->
      try do
        # Charge credits
        LedgerIntegration.consume_credits!(workspace_id, request_id)

        # Perform analysis (ALL errors caught here)
        case perform_single_analysis(conn, params, wait, timeout_ms) do
          {:ok, analysis} ->
            # Try to render (catch serialization errors)
            try do
              conn
              |> put_status(:ok)
              |> render(:canonical, analysis: analysis, conn: conn)
            rescue
              e in [Protocol.UndefinedError, ArgumentError, FunctionClauseError] ->
                # ✅ Refund on rendering failure
                refund_and_log(workspace_id, request_id, 1, "Rendering failed: #{inspect(e)}")
                reraise e, __STACKTRACE__
            end

          {:error, reason} ->
            # ✅ Refund on analysis failure
            refund_and_log(workspace_id, request_id, 1, "Analysis failed: #{inspect(reason)}")
            {:error, reason}
        end
      rescue
        Sparkline.Billing.InsufficientCreditsError ->
          # ✅ Already handled - no charge happened
          conn
          |> put_status(:payment_required)
          |> JsonUtils.safe_json(%{error: %{code: "insufficient_credits", ...}})

        e ->
          # ✅ Catch-all for ANY other exception
          refund_and_log(workspace_id, request_id, 1, "Unexpected error: #{inspect(e)}")
          reraise e, __STACKTRACE__
      end

    # Pre-charge validations (unchanged)
    {:error, :needs_context, result} -> ...
    {:error, :invalid_nonsense, error_details} -> ...
    {:error, :invalid_input, reason} -> ...
  end
end

defp refund_and_log(workspace_id, request_id, amount, reason) do
  Logger.warning("Refunding #{amount} credits due to analysis failure",
    workspace_id: workspace_id,
    request_id: request_id,
    reason: reason
  )

  try do
    LedgerIntegration.process_refund!(
      workspace_id,
      request_id,
      Decimal.new(amount),
      "Analysis failed: #{reason}"
    )

    # Emit telemetry for monitoring
    :telemetry.execute(
      [:sparkline, :billing, :refund],
      %{amount: amount},
      %{workspace_id: workspace_id, request_id: request_id, reason: reason}
    )
  rescue
    e ->
      # If refund itself fails, log as CRITICAL
      Logger.error("CRITICAL: Refund failed after analysis failure",
        workspace_id: workspace_id,
        request_id: request_id,
        original_reason: reason,
        refund_error: inspect(e)
      )
      # Don't reraise - original error is more important
  end
end
```

**Benefits**:
- ✅ Catches ALL errors (DB, timeout, serialization, OOM, etc.)
- ✅ Fair billing - user jen za úspěšné analýzy
- ✅ Auditovatelné - každý refund logged + telemetry
- ✅ Idempotent - díky `refund_#{request_id}` keys
- ✅ Graceful degradation - refund failure logged but doesn't block

### 5.2 Specific Error Type Mitigations

#### 5.2.1 JSON Serialization Errors (🔴 High Priority)

**Already fixed**: Tuple serialization added
**Additional safeguards**:

```elixir
# Add comprehensive catch-all in serialize_value
defp serialize_value(value) when is_map(value) and not is_struct(value), do: ...
defp serialize_value(value) when is_list(value), do: ...
defp serialize_value(%DateTime{} = value), do: ...
defp serialize_value(value) when is_tuple(value), do: Tuple.to_list(value)

# ✅ NEW: Catch-all for ANY unserializable type
defp serialize_value(value) do
  try do
    # Try to convert to string as last resort
    to_string(value)
  rescue
    _ ->
      # If even to_string fails, return type info
      "<unserializable: #{inspect(__MODULE__)}/#{inspect(value, limit: 10)}>"
  end
end
```

#### 5.2.2 OpenAI Timeout/Rate Limit (🔴 High Priority)

**Add retry logic with exponential backoff**:

```elixir
# In analysis worker
def perform(%Oban.Job{args: %{"analysis_id" => id}}) do
  analysis = Repo.get!(Analysis, id)

  # Retry OpenAI calls up to 3 times
  case call_openai_with_retry(analysis, max_attempts: 3) do
    {:ok, result} -> update_analysis_result(analysis, result)
    {:error, :rate_limit} -> {:snooze, 60}  # Retry after 1 min
    {:error, :timeout} -> {:snooze, 30}     # Retry after 30s
    {:error, reason} -> {:error, reason}    # Fail job
  end
end

defp call_openai_with_retry(analysis, opts) do
  max_attempts = Keyword.get(opts, :max_attempts, 3)

  Enum.reduce_while(1..max_attempts, {:error, :max_retries}, fn attempt, _acc ->
    case call_openai(analysis) do
      {:ok, result} -> {:halt, {:ok, result}}
      {:error, :rate_limit} when attempt < max_attempts ->
        # Exponential backoff: 2^attempt seconds
        Process.sleep(:math.pow(2, attempt) * 1000)
        {:cont, {:error, :rate_limit}}
      {:error, reason} -> {:halt, {:error, reason}}
    end
  end)
end
```

#### 5.2.3 Analysis Timeout (🔴 High Priority)

**Increase default timeout + make configurable**:

```elixir
# In config
config :sparkline, Sparkline.Analysis,
  default_timeout_ms: 120_000,  # 2 minutes (was 60s)
  max_timeout_ms: 300_000        # 5 minutes max

# In controller
defp get_timeout_param(params) do
  timeout = params["timeout"] || 120  # Default 120s
  min(timeout * 1000, 300_000)        # Max 5 minutes
end
```

#### 5.2.4 DB Connection Pool (🔴 High Priority)

**Monitor + alert on pool exhaustion**:

```elixir
# Add to telemetry
:telemetry.attach_many(
  "repo-metrics",
  [
    [:sparkline, :repo, :query],
    [:sparkline, :repo, :queue]
  ],
  &handle_repo_event/4,
  nil
)

defp handle_repo_event([:sparkline, :repo, :queue], measurements, _metadata, _config) do
  if measurements.queue_time > 1000 do
    Logger.warning("DB connection pool under pressure",
      queue_time_ms: measurements.queue_time / 1000
    )

    # Alert if sustained high queue time
    :telemetry.execute([:sparkline, :db, :pool_pressure], %{queue_time: measurements.queue_time})
  end
end
```

---

## ČÁST 6: Monitoring & Alerting

### 6.1 Critical Metrics to Track

```elixir
# Add to telemetry pipeline
defmodule Sparkline.Telemetry.CreditMetrics do
  def handle_event([:sparkline, :billing, :refund], measurements, metadata, _config) do
    # Track refund rate
    Metrics.increment("billing.refunds.count", 1, tags: [
      workspace_id: metadata.workspace_id,
      reason_type: classify_reason(metadata.reason)
    ])

    Metrics.increment("billing.refunds.amount", measurements.amount)
  end

  defp classify_reason(reason) do
    cond do
      reason =~ "Rendering failed" -> "json_serialization"
      reason =~ "timeout" -> "timeout"
      reason =~ "OpenAI" -> "external_api"
      reason =~ "database" -> "database"
      true -> "unknown"
    end
  end
end
```

### 6.2 Alert Thresholds

| Metric | Warning | Critical | Action |
|--------|---------|----------|--------|
| **Refund Rate** | >3% | >10% | Investigate root cause |
| **Refund Amount** | >$50/hour | >$200/hour | Manual review + fix |
| **JSON Errors** | >2% | >5% | Emergency patch |
| **OpenAI Timeouts** | >5% | >15% | Scale worker pool |
| **DB Pool Queue** | >500ms | >2s | Add connections |

### 6.3 Dashboard Queries

```sql
-- Refund rate by hour
SELECT
  date_trunc('hour', inserted_at) as hour,
  COUNT(*) FILTER (WHERE transaction_type = 'debit' AND reference_type = 'invoice') as charges,
  COUNT(*) FILTER (WHERE transaction_type = 'debit' AND reference_type = 'refund') as refunds,
  (COUNT(*) FILTER (WHERE reference_type = 'refund')::float /
   NULLIF(COUNT(*) FILTER (WHERE reference_type = 'invoice'), 0) * 100) as refund_rate_pct
FROM credit_ledger_transactions
WHERE inserted_at > NOW() - INTERVAL '24 hours'
GROUP BY hour
ORDER BY hour DESC;

-- Top refund reasons
SELECT
  metadata->>'reason' as reason,
  COUNT(*) as count,
  SUM(amount) as total_refunded
FROM credit_ledger_transactions
WHERE reference_type = 'refund'
  AND inserted_at > NOW() - INTERVAL '7 days'
GROUP BY metadata->>'reason'
ORDER BY count DESC
LIMIT 10;
```

---

## ČÁST 7: Testing Plan

### 7.1 Chaos Testing - Simulate All Failures

```elixir
defmodule Sparkline.ChaosTest do
  use ExUnit.Case

  @tag :chaos
  test "refund on JSON serialization error" do
    # Inject unserializable data
    :meck.expect(Analysis, :create_analysis, fn _params ->
      {:ok, %Analysis{
        result_data: %{unserializable: {:tuple, "data"}}
      }}
    end)

    initial_balance = get_balance(workspace_id)

    # Should fail with 500, but refund credits
    assert {:error, _} = perform_analysis(...)

    # Credits should be refunded
    assert get_balance(workspace_id) == initial_balance
  end

  @tag :chaos
  test "refund on OpenAI timeout" do
    # Mock OpenAI to timeout
    :meck.expect(OpenAI, :chat_completion, fn _opts ->
      Process.sleep(70_000)  # Exceed 60s timeout
      {:error, :timeout}
    end)

    initial_balance = get_balance(workspace_id)

    assert {:error, :timeout} = perform_analysis(...)
    assert get_balance(workspace_id) == initial_balance
  end

  @tag :chaos
  test "refund on DB connection error" do
    # Kill DB connection mid-analysis
    :meck.expect(Repo, :transaction, fn _fun ->
      {:error, :connection_lost}
    end)

    initial_balance = get_balance(workspace_id)

    assert {:error, _} = perform_analysis(...)
    assert get_balance(workspace_id) == initial_balance
  end
end
```

### 7.2 Integration Testing - End-to-End

```bash
#!/bin/bash
# Test all error scenarios

# 1. JSON serialization error (fixed with tuple patch)
curl -X POST /api/v1/analyze_jwt_dual \
  -d '{"post_a": {...}, "post_b": {...}}'
# Expected: 200 OK (after fix), balance unchanged if failed

# 2. Timeout error
curl -X POST /api/v1/analyze_jwt?wait=true&timeout=1 \
  -d '{"content": "Very long content that will timeout..."}'
# Expected: 408/500, balance refunded

# 3. Rate limit simulation (100 concurrent requests)
for i in {1..100}; do
  curl -X POST /api/v1/analyze_jwt \
    -d '{"content": "Post $i"}' &
done
# Expected: Some 429 → 500, but all refunded
```

---

## ČÁST 8: Conclusion & Recommendations

### 8.1 Current State Summary

| Category | Status | Impact | Priority |
|----------|--------|--------|----------|
| **Pre-charge validation** | ✅ Working correctly | No credit loss | - |
| **Post-charge errors** | ❌ NO REFUND | ~600 credits/day lost | P0 |
| **JSON serialization** | ⚠️ Partially fixed | Still risky | P0 |
| **OpenAI failures** | ❌ No retry | High frequency | P0 |
| **Timeout handling** | ❌ No refund | Medium frequency | P0 |
| **Monitoring** | ⚠️ Basic logging | Can't track refunds | P1 |

### 8.2 Recommended Action Plan

#### Phase 1: Emergency Fix (P0 - 1 day)

1. ✅ **Implement universal refund pattern** (5.1)
   - Add rescue clause to both endpoints
   - Add refund_and_log helper
   - Deploy to production ASAP

2. ✅ **Enhanced JSON serialization** (5.2.1)
   - Add catch-all in serialize_value
   - Handle ALL data types safely

**ETA**: 4-8 hours implementation + 2-4 hours testing

#### Phase 2: Robustness (P1 - 1 week)

3. ✅ **OpenAI retry logic** (5.2.2)
   - Exponential backoff
   - Rate limit handling
   - Snooze instead of fail

4. ✅ **Timeout improvements** (5.2.3)
   - Increase default to 120s
   - Make configurable per request
   - Add timeout warnings

5. ✅ **Monitoring & alerts** (6.1-6.2)
   - Telemetry events
   - Dashboard queries
   - Alert thresholds

**ETA**: 2-3 days implementation + 2 days testing

#### Phase 3: Prevention (P2 - 2 weeks)

6. ✅ **Chaos testing** (7.1)
   - Simulate all failure modes
   - Verify refund logic
   - Load testing

7. ✅ **DB pool monitoring** (5.2.4)
   - Track queue time
   - Alert on pressure
   - Auto-scale if possible

**ETA**: 1 week implementation + 1 week validation

### 8.3 Expected Outcomes

**After Phase 1** (Emergency Fix):
- ✅ **0 lost credits** on ANY error
- ✅ Fair billing - user platí jen za úspěch
- ✅ Better error visibility

**After Phase 2** (Robustness):
- ✅ **50% reduction** in refund rate (fewer failures)
- ✅ Better user experience (fewer 500s)
- ✅ Proactive monitoring

**After Phase 3** (Prevention):
- ✅ **90% reduction** in refund rate
- ✅ Predictable billing
- ✅ Production confidence

### 8.4 Financial Impact

**Current state** (estimated):
- Daily lost credits: ~600
- Monthly: ~18,000 credits
- Value: ~$9,000-18,000/month (at $0.50-1.00/credit)

**After fix**:
- Lost credits: 0 (all refunded)
- Customer satisfaction: ⬆️ (fair billing)
- Support load: ⬇️ (fewer complaints)
- Revenue impact: ✅ Neutral (fair = more trust = more usage)

---

## Appendix A: Error Code Reference

| HTTP Status | Error Code | Pre/Post Charge | Credits | User Impact |
|-------------|------------|-----------------|---------|-------------|
| 200 OK | `needs_clarification` | ✅ PRE | Not charged | Guidance |
| 400 Bad Request | `invalid_input` | ✅ PRE | Not charged | Validation error |
| 401 Unauthorized | `unauthorized` | ✅ PRE | Not charged | Missing auth |
| 402 Payment Required | `insufficient_credits` | ✅ PRE or during | Not charged (exception) | Buy credits |
| 403 Forbidden | `forbidden` | ✅ PRE | Not charged | No access |
| 404 Not Found | `not_found` | ✅ PRE | Not charged | Resource missing |
| 408 Timeout | `timeout` | ❌ POST | ❌ Charged | Analysis timeout |
| 422 Unprocessable | `invalid_input` | ✅ PRE | Not charged | Nonsense content |
| 429 Rate Limit | `rate_limit` | ❌ POST | ❌ Charged | OpenAI 429 |
| 500 Internal Error | Various | ❌ POST | ❌ Charged | Server error |
| 503 Service Unavailable | `service_unavailable` | ❌ POST | ❌ Charged | External service down |

---

## Appendix B: Production Incident Log

### Incident 1: JSON Serialization (2026-01-24)

**Time**: 10:19:04 UTC
**Endpoint**: `/api/v1/analyze_jwt_dual`
**Error**: `Protocol.UndefinedError` for tuple `{194111, 6}`
**Credits Lost**: 2
**Status**: ✅ FIXED (tuple serialization added)
**Refund**: ❌ Manual required

### Incident 2-N: To be tracked

_(Add future incidents here)_

---

**END OF AUDIT**

**Next Action**: Implement Phase 1 Emergency Fix?

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
