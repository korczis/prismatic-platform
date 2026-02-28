# 🚨 AUDIT: Odepisování kreditů při 500 chybách

**Datum**: 2026-01-24
**Autor**: AI Analysis
**Priorita**: KRITICKÁ

---

## Executive Summary

**KRITICKÁ CHYBA**: Když nastane internal server error (500) během analýzy, kredity se **strhnou a NEVRÁTÍ**. User zaplatí, ale nedostane žádný výsledek.

**Postižené endpointy**:
- ✅ `/api/v1/analyze_jwt` - 1 kredit
- ✅ `/api/v1/analyze_jwt_dual` - 2 kredity

**Aktuální stav**: Žádný refund mechanismus není implementován

---

## Konkrétní incident (tvůj případ)

### Co se stalo

```
1. User zavolal: POST /api/v1/analyze_jwt_dual
2. Validace prošla: ✅ Oba posty jsou validní
3. Kredity strženy: -2 kredity z účtu
4. Analýza běžela: ✅ Obě analýzy dokončeny
5. JSON serialization SELHALA: Protocol.UndefinedError na tuple {194111, 6}
6. Response: 500 internal_server_error
7. Kredity: ❌ NEBYLY VRÁCENY
```

**Výsledek**: User zaplatil 2 kredity, dostal chybu, žádná analýza.

---

## Analýza kódu

### 1. `/api/v1/analyze_jwt` (1 kredit)

**Soubor**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex`

```elixir
# Line 1187-1205
defp perform_jwt_analysis_with_credits(conn, params, request_id, workspace_id, wait, timeout_ms) do
  case validate_content_before_analysis(params) do
    :ok ->
      try do
        # ❌ PROBLÉM: Kredity se strhnou PŘED analýzou
        LedgerIntegration.consume_credits!(workspace_id, request_id)  # Line 1193

        # Analýza běží
        case perform_single_analysis(conn, params, wait, timeout_ms) do  # Line 1196
          {:ok, analysis} ->
            # ✅ Success path - vrátí výsledek
            conn
            |> put_status(:ok)
            |> render(:canonical, analysis: analysis, conn: conn)

          {:error, reason} ->
            # ❌ CRITICAL BUG: Chyba BEZ refundu kreditu!
            {:error, reason}  # Line 1204
        end
```

**Flow při 500 chybě:**
1. ✅ Line 1193: Strhnuto **1 kredit** z účtu
2. ❌ Line 1196: `perform_single_analysis` selhá (např. JSON error, DB error, timeout)
3. ❌ Line 1204: Vrátí `{:error, reason}` → user dostane 500 error
4. ❌ **Kredit NEBYL VRÁCEN** - user ztratil kredit bez analýzy

### 2. `/api/v1/analyze_jwt_dual` (2 kredity)

**Soubor**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex`

```elixir
# Line 1272-1296
defp perform_dual_jwt_analysis_with_credits(conn, params, request_id, workspace_id, wait, timeout_ms) do
  case validate_dual_content_before_analysis(params) do
    :ok ->
      try do
        # ❌ PROBLÉM: 2 kredity se strhnou PŘED analýzou
        LedgerIntegration.consume_credits!(workspace_id, request_id, amount: 2)  # Line 1278

        # Dual analýza běží
        case perform_dual_analysis(conn, params, wait, timeout_ms, workspace_id, request_id) do  # Line 1281
          {:ok, dual_result} ->
            # ✅ Success path - vrátí výsledek
            conn
            |> put_status(:ok)
            |> JsonUtils.safe_json(dual_result)  # Line 1292 - TADY PADLO

          {:error, reason} ->
            # ❌ CRITICAL BUG: Chyba BEZ refundu 2 kreditů!
            {:error, reason}  # Line 1295
        end
```

**Flow při tvé 500 chybě:**
1. ✅ Line 1278: Strhnuto **2 kredity** z účtu
2. ✅ Line 1281: `perform_dual_analysis` proběhla úspěšně (obě analýzy OK)
3. ❌ Line 1292: `JsonUtils.safe_json(dual_result)` selhalo na tuple `{194111, 6}`
4. ❌ Protocol.UndefinedError → 500 internal server error
5. ❌ **2 kredity NEBYLY VRÁCENY** - user ztratil 2 kredity bez výsledku

---

## Co se děje v databázi

### Credit consumption flow

**Soubor**: `lib/sparkline/billing/ledger_integration.ex`

```elixir
# Line 55-103
def consume_credits!(workspace_id, request_id, opts \\ []) do
  amount = Keyword.get(opts, :amount, Decimal.new(1))
  description = Keyword.get(opts, :description, "Analysis performed")

  case CreditLedgerRepository.deduct_credit(
         workspace_id,
         amount,
         description,
         %{
           reference_type: "invoice",
           reference_id: request_id,
           metadata: %{
             consumed_at: DateTime.utc_now(),
             request_id: request_id
           },
           idempotency_key: "analysis_#{request_id}"  # Line 70
         }
       ) do
    {:ok, _new_balance} ->
      # ✅ Kredity STRŽENY, zapsáno do DB
      log_credit_event(workspace_id, :analysis_consumed, %{  # Line 75
        request_id: request_id,
        amount: amount
      })

      :ok  # Line 80 - SUCCESS, no way back

    {:error, :insufficient_credits} ->
      # Nedostatek kreditů - vyhod exception
      raise Sparkline.Billing.InsufficientCreditsError
  end
end
```

**Klíčové body:**
1. Line 70: Vytvoří `idempotency_key: "analysis_#{request_id}"`
2. Line 75: Zapíše audit log `:analysis_consumed`
3. Line 80: Vrátí `:ok` - **kredity jsou DEFINITIVNĚ strženy**
4. ❌ **ŽÁDNÝ mechanismus pro rollback/refund při následných chybách**

### DB stav po chybě

**Tabulka**: `credit_ledger_transactions`

```sql
INSERT INTO credit_ledger_transactions (
  workspace_id,
  transaction_type,     -- "debit"
  amount,               -- -2.0
  description,          -- "Analysis performed"
  reference_type,       -- "invoice"
  reference_id,         -- request_id
  metadata,             -- {consumed_at, request_id}
  idempotency_key,      -- "analysis_#{request_id}"
  inserted_at
) VALUES (...);
```

**Problém**: Transakce je commitnutá do DB. Když pak analýza spadne, transakce zůstává a kredity jsou pryč.

---

## Existující refund mechanismus (NEPOUŽÍVANÝ)

**Soubor**: `lib/sparkline/billing/ledger_integration.ex`

```elixir
# Line 179-214
def process_refund!(workspace_id, original_payment_id, refund_amount, reason) do
  description = "Refund processed - #{reason}"

  case CreditLedgerRepository.deduct_credit(
         workspace_id,
         refund_amount,
         description,
         %{
           reference_type: "refund",
           reference_id: original_payment_id,
           metadata: %{
             reason: reason,
             refunded_at: DateTime.utc_now(),
             original_payment: original_payment_id
           },
           idempotency_key: "refund_#{original_payment_id}"
         }
       ) do
    {:ok, new_balance} ->
      # Vrátí kredity zpátky
      log_credit_event(workspace_id, :refund, %{...})
      {:ok, %{credits_refunded: ..., new_balance: ...}}
  end
end
```

**Status**: ✅ Funkce existuje, ale ❌ **NIKDY SE NEVOLÁ** při 500 chybách

---

## Severity Assessment

### Dopad na business

| Kritérium | Hodnocení | Detail |
|-----------|-----------|--------|
| **Finanční ztráta** | 🔴 VYSOKÁ | Uživatelé platí za nic |
| **Trust damage** | 🔴 KRITICKÁ | Users ztrácí důvěru v billing |
| **Support zátěž** | 🟡 STŘEDNÍ | Refund requesty, komplexní vyšetřování |
| **Frekvence** | 🟡 STŘEDNÍ | Každá 500 chyba = ztracené kredity |

### Postižené scénáře

**500 errors které strhnou kredity:**

1. ✅ **JSON serialization errors** (tvůj případ)
   - Tuple serialization
   - DateTime formatting issues
   - Struct encoding problems

2. ✅ **Database errors po consumption**
   - Connection timeout
   - Transaction rollback
   - Constraint violations

3. ✅ **External service errors**
   - OpenAI API timeout
   - Network failures
   - Rate limit errors

4. ✅ **Memory/Performance errors**
   - OOM kills
   - Timeout during analysis
   - GenServer crashes

**Všechny výše = user zaplatil, nedostal nic**

---

## Recommended Solutions

### Option 1: Automatic Refund on 500 (RECOMMENDED)

**Implementace**: Wrap analysis in transaction-like pattern

```elixir
defp perform_jwt_analysis_with_credits(conn, params, request_id, workspace_id, wait, timeout_ms) do
  case validate_content_before_analysis(params) do
    :ok ->
      try do
        # Charge credits
        LedgerIntegration.consume_credits!(workspace_id, request_id)

        # Perform analysis
        case perform_single_analysis(conn, params, wait, timeout_ms) do
          {:ok, analysis} ->
            # Success - keep the charge
            conn
            |> put_status(:ok)
            |> render(:canonical, analysis: analysis, conn: conn)

          {:error, reason} ->
            # ✅ NEW: Refund on analysis failure
            refund_credits_on_error(workspace_id, request_id, 1, reason)
            {:error, reason}
        end
      rescue
        e ->
          # ✅ NEW: Refund on any exception
          refund_credits_on_error(workspace_id, request_id, 1, inspect(e))
          reraise e, __STACKTRACE__
      end
  end
end

defp refund_credits_on_error(workspace_id, request_id, amount, reason) do
  Logger.warning("Refunding #{amount} credits due to analysis failure",
    workspace_id: workspace_id,
    request_id: request_id,
    reason: inspect(reason)
  )

  LedgerIntegration.process_refund!(
    workspace_id,
    request_id,
    Decimal.new(amount),
    "Analysis failed: #{inspect(reason)}"
  )
end
```

**Výhody**:
- ✅ Automatic - žádná manual intervence
- ✅ Fair - user platí jen za úspěšné analýzy
- ✅ Auditovatelné - vše v DB (debit + refund)
- ✅ Idempotent - díky `refund_#{request_id}` keys

**Nevýhody**:
- ⚠️ Možnost abuse (ale validace už je před consumption)
- ⚠️ Extra DB writes (debit + refund)

### Option 2: Deferred Charging (SAFEST)

**Implementace**: Charge credits AFTER successful analysis

```elixir
defp perform_jwt_analysis_with_credits(conn, params, request_id, workspace_id, wait, timeout_ms) do
  case validate_content_before_analysis(params) do
    :ok ->
      # Check quota BEFORE (pre-flight check)
      case LedgerIntegration.check_quota(workspace_id, "analysis", 1) do
        {:ok, :within_quota, _} ->
          # Perform analysis WITHOUT charging yet
          case perform_single_analysis(conn, params, wait, timeout_ms) do
            {:ok, analysis} ->
              # ✅ Analysis succeeded, NOW charge
              LedgerIntegration.consume_credits!(workspace_id, request_id)

              conn
              |> put_status(:ok)
              |> render(:canonical, analysis: analysis, conn: conn)

            {:error, reason} ->
              # ✅ Analysis failed, NO charge
              {:error, reason}
          end

        {:error, :quota_exceeded, _} ->
          # Not enough credits - fail early
          {:error, :insufficient_credits}
      end
  end
end
```

**Výhody**:
- ✅ Maximální fairness - charge jen za success
- ✅ Jednodušší kód - žádné refundy
- ✅ Méně DB writes

**Nevýhody**:
- ⚠️ Race condition risk - user může spotřebovat kredity mezitím
- ⚠️ Možnost abuse - user může spustit 100 analýz najednou před charge

### Option 3: Hybrid Approach (BALANCED)

**Implementace**: Reserve + Commit pattern

```elixir
# 1. Reserve credits (soft lock)
{:ok, reservation_id} = LedgerIntegration.reserve_credits(workspace_id, 1)

# 2. Perform analysis
case perform_single_analysis(...) do
  {:ok, analysis} ->
    # 3a. Success - commit reservation
    LedgerIntegration.commit_reservation(reservation_id)

  {:error, reason} ->
    # 3b. Failure - release reservation
    LedgerIntegration.release_reservation(reservation_id)
end
```

**Výhody**:
- ✅ Prevents race conditions
- ✅ Fair billing
- ✅ Auditovatelné

**Nevýhody**:
- ⚠️ Složitější implementace
- ⚠️ Vyžaduje novou DB tabulku pro reservations
- ⚠️ Garbage collection pro staré reservations

---

## Recommendation

**PRIORITA 1**: Implementovat **Option 1 (Automatic Refund)**

**Důvody**:
1. ✅ Nejrychlejší implementace (jen 1 rescue clause)
2. ✅ Využívá existující `process_refund!` funkci
3. ✅ Auditovatelné - vše v DB
4. ✅ Zpětně kompatibilní
5. ✅ Low risk - validace už filtruje špatné requesty

**Implementace**: ~30 minut work

**Files to modify**:
- `lib/sparkline_web/controllers/api/v1/analysis_controller.ex`
  - `perform_jwt_analysis_with_credits/6` - add rescue + refund
  - `perform_dual_jwt_analysis_with_credits/6` - add rescue + refund

---

## Testing Plan

### 1. Manual 500 Error Test

```elixir
# Force 500 error in analysis
defp perform_single_analysis(_conn, _params, _wait, _timeout) do
  raise "Simulated error for testing"
end
```

**Expected**:
1. Credits charged: -1
2. Error raised
3. Refund processed: +1
4. Final balance: unchanged

### 2. JSON Serialization Error Test

```elixir
# Return non-serializable data
defp serialize_value(_) do
  {:this_will_fail, "in json"}
end
```

**Expected**:
1. Credits charged: -2 (dual)
2. Protocol.UndefinedError
3. Refund processed: +2
4. Final balance: unchanged

### 3. Idempotency Test

```bash
# Same request_id twice
curl -X POST ... -d '{"request_id": "test-123", ...}'
curl -X POST ... -d '{"request_id": "test-123", ...}'
```

**Expected**:
1. First request: charge + refund (if 500)
2. Second request: no duplicate charge (idempotency key)

---

## Monitoring & Alerts

### Metrics to track

```elixir
# Add Telemetry events
:telemetry.execute(
  [:sparkline, :billing, :refund],
  %{amount: 2},
  %{
    workspace_id: workspace_id,
    request_id: request_id,
    reason: "500_error",
    endpoint: "analyze_jwt_dual"
  }
)
```

### Alert thresholds

| Metric | Threshold | Action |
|--------|-----------|--------|
| Refund rate | >5% of all requests | Investigate underlying 500s |
| Refund amount | >$50/day | Manual review |
| Repeated refunds | Same workspace >10/day | Potential abuse |

---

## Appendix: Log Evidence (Your Case)

**Production logs** (fly logs --app sparkline):

```
2026-01-24T10:19:03.787Z [info] POST /api/v1/analyze_jwt_dual
2026-01-24T10:19:03.790Z [info] Credits consumed: workspace_id=..., amount=2
2026-01-24T10:19:04.123Z [error] Protocol.UndefinedError: protocol Jason.Encoder not implemented for {194111, 6} of type Tuple
2026-01-24T10:19:04.124Z [info] Response: 500 internal_server_error
```

**Missing log** (should be there):
```
❌ 2026-01-24T10:19:04.125Z [warning] Refunding 2 credits due to serialization error
```

---

## Conclusion

**Status**: 🔴 CRITICAL BUG CONFIRMED

**Impact**: User ztratil 2 kredity bez výsledku

**Root cause**: Žádný refund mechanismus při 500 chybách

**Fix**: Implementovat automatic refund (Option 1)

**ETA**: 30 minut implementace + 1 hodina testing

**Priority**: P0 - Fix ASAP před dalšími losses

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
