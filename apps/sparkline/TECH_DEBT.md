# Sparkline Tech Debt

## Resolved Issues

### ✅ Cross-App Dependency Violations (2025-01-27)

**Problem**: Sparkline had direct dependencies on PrismaticPerimeter, violating umbrella app architecture principles.

**Resolution**: Introduced boundary interface pattern with:
- `Sparkline.Perimeter.ExternalRiskProvider` - Behavior defining the contract
- `Sparkline.Perimeter.DefaultRiskProvider` - Default implementation using only internal modules
- Configuration via Application env to allow swapping implementations

**Files Modified**:
- Created: `lib/sparkline/perimeter/external_risk_provider.ex`
- Created: `lib/sparkline/perimeter/default_risk_provider.ex`
- Updated: `lib/sparkline/perimeter/unified_scorer.ex` (removed PrismaticPerimeter imports)
- Updated: `lib/sparkline_web/live/perimeter_live/risk_scorecard.ex` (removed PrismaticPerimeter imports)
- Updated: `config/config.exs` (added provider configuration)

**Future Extension**:
When a shared core is extracted (e.g., `prismatic_perimeter_core`), PrismaticPerimeter can implement the `ExternalRiskProvider` behavior, and Sparkline can be configured to use it without code changes:

```elixir
# In PrismaticPerimeter app
defmodule PrismaticPerimeter.RiskProvider do
  @behaviour Sparkline.Perimeter.ExternalRiskProvider

  # Implement all callbacks using real PrismaticPerimeter modules
  def get_attack_surface(domain) do
    PrismaticPerimeter.AttackSurface.Monitor.get_current(domain)
  end
  # ... etc
end

# In config
config :sparkline, :external_risk_provider, PrismaticPerimeter.RiskProvider
```

This maintains clean separation while allowing future integration.

## Pending Issues

### Test Updates Required

The UnifiedScorer tests need updating to work with the new architecture. The tests currently call functions that have been refactored. This is a follow-up task.

### Missing Modules

Several modules referenced in the codebase are not yet implemented:
- `Sparkline.Perimeter.Monitoring.AlertingEngine`
- `Sparkline.Billing.LedgerIntegration`
- `Parallel` module (for parallel processing)
- `CSV` module (for CSV encoding)

These should either be implemented or their references removed/replaced with existing functionality.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
