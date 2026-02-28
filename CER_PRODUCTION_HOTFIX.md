# CER Vetting Production Hotfix

**Date**: 2025-12-06
**Issue**: Production vetting timeout for ICO 28433203
**Solution**: Timeout protection and graceful degradation

## 🚨 IMMEDIATE HOTFIX IMPLEMENTED

### Files Modified

1. **apps/prismatic_cer/lib/prismatic_cer/vetting.ex**
   - Added Task-based timeout wrapper for `vet_supplier/2`
   - Default timeout: 30s for comprehensive, 15s for standard
   - Returns cached results on timeout if available
   - Changed `Task.await_many` to `Task.yield_many` with shorter timeouts (5s comprehensive, 3s standard)

2. **apps/prismatic_cer/lib/prismatic_cer/beneficial_ownership.ex**
   - Reduced per-source timeout from 10s to 3s maximum
   - Better handling of task timeouts with brutal kill

## 🔥 Production Deployment Steps

### 1. Hot Code Reload (Zero Downtime)

```bash
# On production server
cd /app

# Pull the changes
git pull origin main

# Compile the changed modules
MIX_ENV=prod mix compile

# Connect to running node
./bin/prismatic remote

# In IEx, reload the modules
iex> r PrismaticCer.Vetting
iex> r PrismaticCer.BeneficialOwnership
```

### 2. Alternative: Rolling Restart

```bash
# If hot reload doesn't work, do rolling restart
fly deploy --strategy rolling
```

## ✅ Testing Verification

### Test the Fix Locally

```elixir
# Test with short timeout (should return timeout error)
{:ok, result} = PrismaticCer.vet_supplier("28433203",
  depth: :standard,
  timeout: 3_000
)

# Test with normal timeout
{:ok, result} = PrismaticCer.vet_supplier("28433203",
  depth: :comprehensive,
  timeout: 15_000
)
```

### Production Test

```bash
# Test via API endpoint
curl -X POST https://prismatic-prod.fly.dev/api/cer/vet \
  -H "Content-Type: application/json" \
  -d '{"ico": "28433203", "depth": "comprehensive"}'

# Expected: Should return within 30 seconds with either:
# - Full result if APIs respond
# - Timeout error with clear message
# - Cached result marked as partial
```

## 📊 What This Fixes

### Before
- Vetting would hang indefinitely
- UI appeared frozen with no feedback
- Process would eventually timeout after 90+ seconds
- No graceful degradation

### After
- Maximum wait time: 30 seconds (comprehensive), 15 seconds (standard)
- Individual source timeout: 3 seconds
- Returns cached results when available on timeout
- Clear error messages for users
- Graceful degradation with partial data

## 🔍 Root Cause

The issue was caused by:
1. `Task.await_many` with 90-second timeout in `gather_vetting_data`
2. Each beneficial ownership source query could take up to 10 seconds
3. No timeout protection on the main vetting function
4. Cross-border verification (EBR) likely timing out or hanging

## 🚀 Long-Term Solutions (To Implement)

### 1. Background Job Processing

```elixir
defmodule PrismaticCer.VettingJob do
  use Oban.Worker, queue: :vetting, max_attempts: 3

  @impl Oban.Worker
  def perform(%{args: %{"ico" => ico, "depth" => depth}}) do
    case PrismaticCer.Vetting.do_vet_supplier_internal(ico, depth: depth) do
      {:ok, result} ->
        # Notify via WebSocket
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "cer:vetting:#{ico}",
          {:vetting_complete, result}
        )
        :ok
      {:error, reason} ->
        {:error, reason}
    end
  end
end
```

### 2. Progressive Enhancement UI

```javascript
// Show progress as sources complete
Phoenix.LiveView.pushEvent("vetting_progress", {
  ico: "28433203",
  sources_completed: ["ares", "commercial_register"],
  sources_pending: ["ebr", "tax_authority"],
  progress: 50
});
```

### 3. Circuit Breakers for Each Source

```elixir
defp query_single_source(:ebr, ico, timeout) do
  CircuitBreaker.call(:ebr, fn ->
    EBR.get_ownership_structure(ico, "CZ", timeout: timeout)
  end)
end
```

## 📈 Monitoring & Alerts

Add these metrics to production monitoring:

```elixir
# Datadog/CloudWatch metrics
:telemetry.execute(
  [:prismatic_cer, :vetting, :timeout],
  %{count: 1},
  %{ico: ico, depth: depth, timeout_ms: timeout}
)

# Alert thresholds
- Vetting timeout rate > 10%
- Average vetting duration > 10s
- Any source consistently timing out
```

## ✨ User Communication

Update the UI to show clear feedback:

```html
<!-- While vetting is in progress -->
<div class="animate-pulse">
  <p>Ověřování probíhá... (může trvat až 30 sekund)</p>
  <p>Verifying... (may take up to 30 seconds)</p>
</div>

<!-- On timeout -->
<div class="bg-yellow-50 p-4 rounded">
  <p>Ověření trvalo příliš dlouho. Zkuste to prosím později.</p>
  <p>Verification took too long. Please try again later.</p>
</div>
```

## 🎯 Success Criteria

- [ ] Vetting completes within 30 seconds or returns clear error
- [ ] No UI freezing or hanging
- [ ] Users receive appropriate feedback
- [ ] Cached results available as fallback
- [ ] No production errors or crashes

## 📞 Escalation

If issues persist after hotfix:
1. Check external API status (ARES, Justice.cz, EBR)
2. Review CloudWatch/Datadog logs for specific timeout sources
3. Consider temporarily disabling comprehensive vetting
4. Implement emergency cache-only mode

---

**Hotfix Status**: READY FOR DEPLOYMENT
**Risk Level**: LOW (timeout protection only, no logic changes)
**Rollback Plan**: Revert timeout changes if issues occur

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
