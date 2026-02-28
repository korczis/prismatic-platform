# Perimeter MVP - Product Separation Guidelines

**Document Version**: 1.0.0
**Last Updated**: 2026-01-25
**Status**: ACTIVE
**Authority**: Strategic Command

---

## Overview

The Perimeter MVP encompasses the logical separation and boundary enforcement for the Perimeter product within the Prismatic platform monorepo. This document defines the scope, boundaries, and operational guidelines for maintaining clean separation.

## GitLab Milestones

The Perimeter MVP combines the following milestone streams:

| Milestone | ID | Scope | Status |
|-----------|-----|-------|--------|
| **Perimeter Risk-Q4** | 6240099 | Risk scoring and assessment engine | ✅ Active |
| **Perimeter Evidence-Q4** | 6240100 | Evidence management and correlation | ✅ Active |
| **Perimeter Compliance-Q4** | 6240101 | NIS2/ZKB compliance framework | ✅ Active |
| **Perimeter Monitoring** | 6250432 | Continuous monitoring dashboard | ✅ Active |

## Product Boundaries

### Allowed Directories for Perimeter Commits

**Perimeter Core (29+ files)**:
```
apps/prismatic_perimeter/              # Main Perimeter app
apps/prismatic_perimeter_core/         # Core Perimeter logic
sparkline/lib/sparkline/perimeter/     # Perimeter modules
sparkline/test/**/perimeter*           # Perimeter tests
docs/perimeter/                        # Perimeter documentation
```

**Perimeter Web (6+ files)**:
```
sparkline/lib/sparkline_web/live/perimeter_live/
sparkline/lib/sparkline_web/controllers/*perimeter*
sparkline/lib/sparkline_web/api_specs/perimeter_spec.ex
```

**Perimeter-Specific Tests**:
```
test/**/*perimeter*
apps/prismatic_perimeter/test/
apps/prismatic_perimeter_core/test/
```

### Forbidden Directories for Perimeter Commits

**Platform Infrastructure**:
```
apps/prismatic_core/                   # Core platform logic
apps/prismatic_agents/                 # AIAD agent runtime
sparkline/lib/sparkline/analysis/      # Analysis engine
sparkline/lib/sparkline/decision/      # Decision engine
sparkline/lib/sparkline/intelligence/  # Intelligence engine
```

**Other Products**:
```
apps/prismatic_visitor_intelligence/   # HAWKEYE product
sparkline/lib/sparkline/auth/          # Authentication (shared)
sparkline/lib/sparkline/billing/       # Billing (shared)
```

### Shared Components (Requires Justification)

These require `Shared-Reason:` trailer in commit message:

```
sparkline/lib/sparkline/core/shared/   # Shared utilities
sparkline/lib/sparkline/auth/          # Authentication
sparkline/lib/sparkline/billing/       # Billing system
config/                                # Configuration files
priv/                                  # Application resources
```

## Commit Scope Rules

### Required Commit Format

```
scope: Brief description of change

[Optional body describing the change in more detail]

[Required trailers for cross-scope commits]
```

### Valid Scopes

| Scope | Purpose | Path Patterns |
|-------|---------|---------------|
| `perimeter:` | Perimeter product changes | `apps/prismatic_perimeter*`, `**/perimeter**` |
| `platform:` | Platform infrastructure | `apps/prismatic_(?!perimeter)`, Core systems |
| `shared:` | Shared components | `auth/`, `billing/`, `core/shared/`, `config/` |
| `aiad:` | AIAD tooling updates | `.aiad/`, `apps/prismatic_agents/` |
| `ci:` | CI/CD configuration | `.gitlab-ci.yml`, `scripts/ci/` |

### Cross-Scope Override Trailers

For emergency changes affecting multiple products:

```
Cross-Scope-Override: true
Justification: Emergency fix for production memory leak
Approved-By: platform-team
Ticket: INCIDENT-2026-001
```

### Shared Component Trailers

For changes to shared infrastructure:

```
Shared-Reason: Update authentication to support new compliance requirements
```

## Boundary Enforcement

### AIAD Access Rules

**✅ ALLOWED**: Access through facade
```elixir
alias Sparkline.AIAD.Facade
result = Facade.execute_task(agent_id, task_params)
```

**❌ FORBIDDEN**: Direct AIAD runtime access
```elixir
# This will trigger boundary violation
import PrismaticAgents.Runtime
```

### Cross-Product Access Rules

**✅ ALLOWED**: Facade-based access
```elixir
# Perimeter accessing Platform features
alias Sparkline.Platform.Facade
analysis = Facade.analyze_content(content)

# Platform accessing Perimeter features
alias Sparkline.Perimeter.Facade
risk_score = Facade.get_risk_score(entity_id)
```

**❌ FORBIDDEN**: Direct imports
```elixir
# This will trigger boundary violation
import Sparkline.Analysis.Scorer        # Perimeter → Platform
import Sparkline.Perimeter.RiskScore    # Platform → Perimeter
```

## Examples of Forbidden Changes

### Cross-Scope Without Trailers
```bash
# WRONG - will be rejected
git commit -m "perimeter: Fix bug by updating platform auth module"
# Files: sparkline/lib/sparkline/perimeter/risk.ex + sparkline/lib/sparkline/auth/tokens.ex
```

### Missing Shared-Reason
```bash
# WRONG - will be rejected
git commit -m "shared: Update authentication middleware"
# Missing required Shared-Reason trailer
```

### Direct AIAD Import
```elixir
# WRONG - will be rejected by boundary checker
defmodule Sparkline.Perimeter.Analyzer do
  import PrismaticAgents.Runtime  # Direct AIAD access

  def analyze_entity(entity) do
    execute_task("analyzer", entity)
  end
end
```

## Examples of Correct Changes

### Proper Perimeter Commit
```bash
git commit -m "perimeter: Add continuous monitoring for ZKB compliance

Implements real-time monitoring dashboard for compliance status.
Addresses milestone 6250432 requirements."

# Files: all under sparkline/lib/sparkline/perimeter/
```

### Emergency Cross-Scope
```bash
git commit -m "platform: Emergency fix for memory leak affecting all products

Cross-Scope-Override: true
Justification: Production memory leak in shared auth module affecting all users
Approved-By: platform-team
Ticket: INCIDENT-2026-001"

# Files: sparkline/lib/sparkline/auth/ + sparkline/lib/sparkline/perimeter/
```

### Shared Component Update
```bash
git commit -m "shared: Update authentication to support MFA

Shared-Reason: Both Perimeter and Platform require MFA for compliance"

# Files: sparkline/lib/sparkline/auth/
```

### Proper AIAD Access
```elixir
defmodule Sparkline.Perimeter.Analyzer do
  alias Sparkline.AIAD.Facade

  def analyze_entity(entity) do
    Facade.execute_task("entity_analyzer", %{
      entity: entity,
      analysis_type: "compliance_check"
    })
  end
end
```

## Verification Commands

### Check File Scope
```bash
./scripts/verify_commit_scope.sh --check-scope lib/sparkline/perimeter/new_feature.ex
# Output: Required scope: perimeter
```

### Validate Commit Message
```bash
./scripts/verify_commit_scope.sh --commit-msg .git/COMMIT_EDITMSG
```

### Check Boundary Violations
```bash
./scripts/check_boundaries.sh --all
./scripts/check_boundaries.sh --perimeter
./scripts/check_boundaries.sh --aiad
```

### Generate Boundary Report
```bash
./scripts/check_boundaries.sh --report perimeter_boundaries.json
```

## Migration Guidelines

### Phase 1: Current State (Complete)
- ✅ Commit scope enforcement
- ✅ Boundary checking scripts
- ✅ AIAD facade implementation
- ✅ Documentation and guidelines

### Phase 2: Cleanup (In Progress)
- Eliminate existing boundary violations
- Implement missing facade modules
- Update import statements to use facades
- Add comprehensive test coverage

### Phase 3: Physical Separation (Future)
- Create `products/` directory structure
- Move Perimeter apps to dedicated directory
- Optional: Extract as separate repository
- Maintain shared AIAD access

## Tooling Support

### Git Hooks
- **commit-msg**: Validates scope and trailers
- **pre-commit**: Runs boundary checks

### CI/CD Integration
- Boundary validation in merge requests
- Automated violation reporting
- Block merges with violations

### Developer Tools
- Scope verification script
- Boundary checker with fix suggestions
- Violation reporting dashboard

---

## Contact

**Team**: Platform Architecture
**Scope**: Perimeter MVP (Milestones 6240099, 6240100, 6240101, 6250432)
**Authority**: Strategic Command

For questions or boundary rule changes, contact the Platform Architecture team.

---

*This document defines the operational boundaries for the Perimeter MVP. All development must follow these guidelines to maintain clean product separation while preserving AIAD functionality.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
