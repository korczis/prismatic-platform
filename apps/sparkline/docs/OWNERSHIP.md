# Ownership Matrix - Sparkline Platform & Perimeter Product

**Last Updated**: 2026-01-24
**Status**: ENFORCED
**Enforcement**: CODEOWNERS + GitLab CI + Git Hooks

---

## Overview

This document defines the ownership boundaries between the Perimeter product and the Sparkline platform within the monorepo structure. Ownership determines:

- **Code review requirements**
- **Merge approval authority**
- **Architectural decision rights**
- **Maintenance responsibilities**

---

## Team Definitions

| Team | Responsibility | Contact | GitLab Handle |
|------|---------------|---------|---------------|
| **@perimeter-team** | Perimeter MVP development | perimeter@company.com | @perimeter-team |
| **@platform-team** | Platform infrastructure | platform@company.com | @platform-team |
| **@security-team** | Security reviews (virtual team) | security@company.com | @platform-team + security lead |

---

## Ownership Matrix

### Perimeter Product (Exclusive Ownership)

| Component | Path Pattern | Owner | Approval Required | Notes |
|-----------|-------------|-------|-------------------|-------|
| **Core Logic** | `lib/sparkline/perimeter/**` | @perimeter-team | 1 from team | Risk scoring, compliance, monitoring |
| **Web UI** | `lib/sparkline_web/live/perimeter_live/**` | @perimeter-team | 1 from team | LiveView dashboards |
| **Controllers** | `lib/sparkline_web/controllers/perimeter*` | @perimeter-team | 1 from team | API endpoints |
| **Tests** | `test/**/*perimeter*` | @perimeter-team | 1 from team | Unit and integration tests |
| **Documentation** | `docs/perimeter/**` | @perimeter-team | 1 from team | Product documentation |
| **Migrations** | `priv/repo/migrations/*perimeter*` | @perimeter-team | 1 from team | Database changes |

**Milestone Mapping**:
- 6240099: Risk scoring (`lib/sparkline/perimeter/risk_*.ex`)
- 6240100: Evidence management (`lib/sparkline/perimeter/evidence/**`)
- 6240101: ZKB compliance (`lib/sparkline/perimeter/compliance/**`)
- 6250432: Continuous monitoring (`lib/sparkline/perimeter/monitoring/**`)

### Platform Infrastructure (Exclusive Ownership)

| Component | Path Pattern | Owner | Approval Required | Notes |
|-----------|-------------|-------|-------------------|-------|
| **Auth** | `lib/sparkline/auth/**` | @platform-team | 1 from team | Authentication system |
| **Billing** | `lib/sparkline/billing/**` | @platform-team | 1 from team | Credit and billing |
| **Core** | `lib/sparkline/core/**` | @platform-team | 1 from team | Core utilities |
| **Analysis** | `lib/sparkline/analysis/**` | @platform-team | 1 from team | Analysis engine |
| **Intelligence** | `lib/sparkline/intelligence/**` | @platform-team | 1 from team | AI/ML systems |
| **AIAD** | `.aiad/**` | @platform-team | 1 from team | AI-assisted dev tools |
| **Claude** | `.claude/**` | @platform-team | 1 from team | Claude integration |
| **CI/CD** | `.gitlab-ci.yml` | @platform-team | 1 from team | Pipeline configuration |
| **Deployment** | `fly*.toml`, `Dockerfile` | @platform-team | 1 from team | Deployment configs |

### Shared Components (Joint Ownership)

| Component | Path Pattern | Owners | Approval Required | Notes |
|-----------|-------------|--------|-------------------|-------|
| **Router** | `lib/sparkline_web/router.ex` | Both teams | 1 from each | Route definitions |
| **Config** | `config/**` | Both teams | 1 from each | Application config |
| **Mix Config** | `mix.exs`, `mix.lock` | Both teams | 1 from each | Dependencies |
| **Shared Core** | `lib/sparkline/core/shared/**` | Both teams | 1 from each | Shared utilities |
| **DB Structure** | `priv/repo/structure.sql` | Both teams | 1 from each | Schema changes |

### Security-Sensitive Components

| Component | Path Pattern | Owners | Approval Required | Notes |
|-----------|-------------|--------|-------------------|-------|
| **Guardian** | `lib/sparkline/auth/guardian.ex` | @platform-team + @security-team | 1 from each | JWT auth |
| **Auth Plugs** | `lib/sparkline_web/plugs/auth*` | @platform-team + @security-team | 1 from each | Auth middleware |
| **Secrets** | `.env*`, `config/prod.secret.exs` | @platform-team + @security-team | 1 from each + audit | Environment secrets |

---

## Approval Rules

### Standard Reviews

| Ownership Type | Required Approvals | Can Merge |
|---------------|-------------------|-----------|
| Single team | 1 from owning team | Team maintainers |
| Joint ownership | 1 from EACH team | Either team's maintainers |
| Security-sensitive | 1 from each team + security audit | Security lead only |

### Emergency Overrides

Emergency changes bypassing normal approval:

1. **Requirements**:
   - Production incident (P0/P1)
   - Security vulnerability
   - Data corruption risk

2. **Process**:
   - Add `EMERGENCY` label to MR
   - Include `JUSTIFICATION:` in description
   - Reference incident ticket

3. **Post-merge**:
   - Audit within 24 hours
   - Retroactive approval required
   - Incident post-mortem

---

## Cross-Boundary Rules

### Allowed Imports

| From | Can Import | Cannot Import |
|------|------------|---------------|
| **Perimeter modules** | - Own modules<br>- `Sparkline.Core`<br>- `Sparkline.Auth`<br>- `Sparkline.Billing` | - `Sparkline.Analysis`<br>- `Sparkline.Intelligence`<br>- Platform internals |
| **Platform modules** | - Own modules<br>- Shared infrastructure<br>- Public APIs | - `Sparkline.Perimeter.*` internals |
| **AIAD tools** | - All modules (read-only introspection) | - Direct writes without facade |

### Facade Modules

For controlled cross-boundary access:

```elixir
# Perimeter facade for platform access
defmodule Sparkline.Perimeter.Facade do
  @moduledoc "Public API for Perimeter product"

  def get_risk_score(entity_id), do: ...
  def get_compliance_status(entity_id), do: ...
end

# Platform facade for Perimeter access
defmodule Sparkline.Platform.Facade do
  @moduledoc "Platform services for products"

  def authenticate_request(conn), do: ...
  def consume_credits(workspace, amount), do: ...
end
```

---

## Enforcement Mechanisms

### 1. CODEOWNERS File
- **Location**: `/CODEOWNERS`
- **Integration**: GitLab automatically enforces
- **Updates**: Require both teams' approval

### 2. Git Hooks
- **commit-msg**: Enforces scope prefixes
- **Installation**: `cp scripts/git-hooks/commit-msg .git/hooks/`
- **Override**: `--no-verify` (logged)

### 3. CI Pipeline
- **boundary_check**: Validates module imports
- **scope_verification**: Checks commit scopes
- **Stage**: `validation` (runs first)

### 4. Scripts
- `scripts/verify_commit_scope.sh`: Scope validation
- `scripts/check_boundaries.sh`: Import validation
- `scripts/ownership_report.sh`: Ownership analysis

---

## Metrics & Monitoring

### Ownership Metrics

| Metric | Target | Measurement | Dashboard |
|--------|--------|-------------|-----------|
| **Clear ownership** | 100% | Files with defined owner | GitLab Analytics |
| **Review compliance** | > 95% | MRs with proper approvals | GitLab Insights |
| **Boundary violations** | 0 | CI boundary check failures | Pipeline metrics |
| **Emergency overrides** | < 5/month | EMERGENCY labeled MRs | Audit log |

### Monitoring

```yaml
# GitLab Insights configuration
ownership_coverage:
  title: "Ownership Coverage"
  query:
    data_source: repository
    metric: files_with_owners / total_files

boundary_violations:
  title: "Monthly Boundary Violations"
  query:
    data_source: pipelines
    filter: job_name = "boundary_check"
    status: failed
```

---

## Migration Timeline

### Phase 1: Immediate (Week 1)
- ✅ CODEOWNERS deployed
- ✅ Git hooks active
- ✅ CI validation enabled
- ✅ Documentation published

### Phase 2: Consolidation (Weeks 2-3)
- Move ambiguous code to proper domains
- Create facade modules
- Update import paths
- Training sessions

### Phase 3: Maturity (Month 2+)
- Refine ownership boundaries
- Optimize CI performance
- Gather team feedback
- Plan extraction if needed

---

## FAQ

### Q: How do I know which scope to use?
**A**: Run `./scripts/verify_commit_scope.sh --check-scope <file>` to get the required scope.

### Q: Can I modify files from both products in one commit?
**A**: Yes, but use `shared:` scope and include `JUSTIFICATION:` in the commit message.

### Q: What if I need emergency access?
**A**: Use `git commit --no-verify` with EMERGENCY and JUSTIFICATION in the message. This will be logged and audited.

### Q: How do I request ownership changes?
**A**: Submit an MR to update CODEOWNERS with justification. Requires approval from both teams.

### Q: What about new files?
**A**: Follow the path patterns. If unclear, default to platform team and update CODEOWNERS.

---

## Contact

- **Perimeter Team Lead**: perimeter-lead@company.com
- **Platform Team Lead**: platform-lead@company.com
- **Architecture Office**: architecture@company.com
- **Emergency Hotline**: ops@company.com

---

**Document Version**: 1.0.0
**Effective Date**: 2026-01-24
**Review Schedule**: Monthly

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
