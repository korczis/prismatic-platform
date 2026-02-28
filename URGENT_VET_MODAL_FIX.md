# URGENT: VET Modal Production Fix

## Critical Issue Identified

**VET-20251207-019781 does NOT exist in the database** - this is why the modal crashes.

## Root Cause

1. The VET case `VET-20251207-019781` does not exist in production database
1. All recent VET cases are from December 6th (no December 7th cases yet)
1. The UI is somehow showing this non-existent VET ID to the user
1. When clicked, the system correctly returns "not found" but this appears as a crash

## Immediate Actions

### 1. Verify How Non-Existent ID Appears

The ID might appear from:

- **Client-side generation**: JavaScript generating IDs before saving
- **Optimistic UI**: Showing ID before database save completes
- **Failed save**: Vetting started but save failed
- **Cache inconsistency**: Cached list with non-existent entries

### 2. Deploy Defensive Fix (v136)

```elixir
# In apps/prismatic_web/lib/prismatic_web/live/cer/cer_dashboard_live.ex

# Add existence check before showing modal (line 157)
def handle_event("show_vetting_detail", %{"vetting_id" => vetting_id}, socket) do
  Logger.info("🔍 Attempting to show vetting detail for ID: #{vetting_id}")

  # Check if VET actually exists before proceeding
  case PrismaticCer.Vetting.get_vetting_by_id(vetting_id) do
    {:ok, vetting} ->
      # VET exists, show modal with data
      socket =
        socket
        |> assign(:vetting_loading, false)  # No loading needed, we have data
        |> assign(:show_vetting_modal, true)
        |> assign(:selected_vetting, vetting)
        |> assign(:vetting_error, nil)
        |> assign(:last_vetting_id, vetting_id)

      {:noreply, socket}

    {:error, :not_found} ->
      # VET doesn't exist, show error but don't crash
      Logger.warning("⚠️  VET not found: #{vetting_id}")

      socket =
        socket
        |> put_flash(:error, "Vetting case #{vetting_id} not found. It may not have been created yet.")
        |> assign(:show_vetting_modal, false)  # Don't show modal
        |> assign(:vetting_error, nil)

      {:noreply, socket}

    {:error, reason} ->
      # Other error, show modal with error message
      Logger.error("❌ Error loading VET #{vetting_id}: #{inspect(reason)}")

      socket =
        socket
        |> assign(:vetting_loading, false)
        |> assign(:show_vetting_modal, true)  # Show modal with error
        |> assign(:selected_vetting, nil)
        |> assign(:vetting_error, "Unable to load vetting details: #{inspect(reason)}")
        |> put_flash(:error, "Error loading vetting details")

      {:noreply, socket}
  end
end
```

### 3. Filter Out Non-Existent VETs from Display

```elixir
# In load_tab_data for vetting tab (line 474)
defp load_tab_data(socket, "vetting") do
  # Load recent vettings from database
  vettings = PrismaticCer.Vetting.list_recent_vettings(limit: 20)

  # Verify each VET actually exists (defensive check)
  verified_vettings = Enum.filter(vettings, fn vetting ->
    case PrismaticCer.Vetting.get_vetting_by_id(vetting.id) do
      {:ok, _} -> true
      _ ->
        Logger.warning("Filtering out non-existent VET from display: #{vetting.id}")
        false
    end
  end)

  assign(socket, :vettings, verified_vettings)
end
```

### 4. Investigation Script

Run this to find the issue:

```elixir
# Check for today's vetting attempts
recent = PrismaticCer.Schema.VettingResult.list_recent(limit: 100)
today = Enum.filter(recent, fn v ->
  String.starts_with?(v.id, "VET-20251207")
end)

IO.puts("VETs from today: #{length(today)}")
Enum.each(today, fn v -> IO.puts("- #{v.id}") end)

# Check if ID generation is working
test_id = "VET-#{Date.utc_today() |> Date.to_iso8601(:basic)}-#{:rand.uniform(999_999) |> Integer.to_string() |> String.pad_leading(6, "0")}"
IO.puts("Generated test ID: #{test_id}")
```

## Deployment Steps

1. Apply defensive fix to prevent crash
1. Deploy as hotfix v136
1. Monitor logs for "VET not found" warnings
1. Investigate how non-existent IDs appear in UI
1. Fix root cause in v137

## Prevention

1. **Never display VET IDs that don't exist in database**
1. **Add database constraint to prevent orphan references**
1. **Improve error UX for not found cases**
1. **Add monitoring for VET creation failures**

## Testing

```bash
# Test that non-existent VETs don't crash
curl -X POST https://prismatic-prod.fly.dev/api/test \
  -d '{"action": "show_vetting_detail", "vetting_id": "VET-99999999-999999"}'

# Should return graceful error, not crash
```

## Status

- **Root Cause**: VET doesn't exist in database
- **Fix**: Add defensive checks before modal display
- **Deploy**: v136 hotfix ready
- **ETA**: 15 minutes to production

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
