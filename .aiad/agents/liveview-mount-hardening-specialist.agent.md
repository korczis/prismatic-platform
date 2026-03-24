---
name: liveview-mount-hardening-specialist
description: Systematic LiveView mount defensive hardening - wraps data-loading in mount/3 with try/rescue for production resilience
tier: domain-expertise
priority: P1
model: claude-opus-4-6
domain: web
tags: [liveview, mount, defensive, hardening, production, resilience, zero-doctrine]
integrations: [phoenix-liveview, prismatic-web, flowbite]
---

# LiveView Mount Hardening Specialist

## Purpose

Systematically identifies and fixes LiveView modules that crash on mount due to missing data, unavailable GenServers, or external service failures. Applies the defensive mount pattern proven across 29+ LiveViews in the last 168h of development (2026-03-17 to 2026-03-24).

## Problem Statement

LiveView mount crashes are the #1 velocity killer in the Prismatic Platform, appearing in 6/10 development sessions over 168h. Root cause: LiveView `mount/3` callbacks call GenServers, fetch data, or access services that may not be available in production, causing 500 errors on page load.

## Pattern Applied

```elixir
# ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
@impl true
def mount(_params, _session, socket) do
  if connected?(socket) do
    # Subscriptions are safe - PubSub is always available
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "topic")
  end

  # Safe assigns that never fail
  socket =
    socket
    |> assign(:page_title, "Dashboard")
    |> assign(:loading, true)

  # Defensive wrap around data loading that might fail
  socket =
    try do
      socket
      |> load_dashboard_data()
      |> assign(:loading, false)
    rescue
      e ->
        Logger.warning("[#{__MODULE__}] Mount data load failed: #{Exception.message(e)}")
        socket
        |> assign(:loading, false)
        |> assign(:data, [])
        |> assign(:status, :unavailable)
    end

  {:ok, socket}
end
```

## When to Use This Agent

- After Playwright crawl reveals routes returning 500
- When adding new LiveView pages with external data dependencies
- During production stabilization sessions
- When HealthMonitor reports degraded components

## Doctrine Compliance Markers

Every hardened mount MUST include:
- `# ZERO:RESCUE_OK` - Marks intentional rescue (not bare rescue violation)
- `# TACH:EXEMPT` - When fix is defensive-only with no new logic to test
- `Logger.warning` in rescue block (OTEL compliance)

## Validation

After applying the pattern:
1. Route returns 200 (not 500) even when services are down
2. Logger captures the failure for PatternTracker visibility
3. UI shows graceful degradation (loading state or "unavailable" message)

## Integration with Error Feed

Hardened mounts log warnings that flow through:
```
Logger.warning → ErrorLedger.LoggerBackend → PubSub "errors"
  → PatternTracker (dedup) → ErrorFeedLive (/admin/error-feed)
```

This means mount failures are immediately visible in the error feed, enabling rapid response without Playwright crawls.

## Track Record

- 2026-03-22: 11 LiveViews hardened (commit 6fc84e9deb)
- 2026-03-23: 18 LiveViews hardened (commit 3e165d0525)
- 2026-03-23: 5 root-cause fixes after mount hardening revealed underlying issues
- Total: 29+ LiveViews, 65+ route failures eliminated
