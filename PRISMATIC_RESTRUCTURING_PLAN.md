# Prismatic Platform Product Naming Convention & Architecture Restructuring Plan

**Version**: 1.0.0
**Date**: 2026-02-01
**Author**: Architecture Team
**Status**: PROPOSAL

---

## Executive Summary

This document proposes a comprehensive restructuring of the Prismatic platform to establish clear distinction between **customer-facing products** and **internal engines**, implementing the naming convention:

- **Products**: `apps/app_<PRODUCT_NAME>`
- **Engines**: `apps/prismatic_*`

This structure will improve maintainability, developer experience, and make the codebase more intuitive for new team members while preserving Git history and minimizing disruption.

---

## 1. Current State Analysis

### 1.1 Statistics

| Metric | Value |
|--------|-------|
| **Total Apps** | 89 |
| **Prismatic_ Apps** | 80 |
| **Non-Prismatic Apps** | 9 |
| **Web Interfaces** | 5 |
| **Lines of Code** | ~2.8M |
| **Test Files** | 5,532 |

### 1.2 Current Structure Issues

1. **Unclear Product Boundaries**: Products like `ai_drift` and `sparkline` are mixed with engine apps
2. **Inconsistent Naming**: Some products use `prismatic_` prefix (e.g., `prismatic_hawkeye`, `prismatic_perimeter`)
3. **Difficult Navigation**: 80+ apps with `prismatic_` prefix makes finding products challenging
4. **Mixed Concerns**: Product apps and infrastructure engines in same namespace

### 1.3 Identified Products vs Engines

#### Clear Products (Customer-Facing Applications)
| Current Name | Type | Description |
|--------------|------|-------------|
| `ai_drift` | Product | AI Drift Detection Platform |
| `sparkline` | Product | Content Virality Analysis SaaS |
| `prismatic_hawkeye` | Product | B2B Visitor Intelligence |
| `prismatic_perimeter` | Product | External Attack Surface Management |
| `prismatic_visitor_intelligence` | Product | Visitor Processing Engine |
| `social_*` apps | Product Suite | Social Media Integration Suite |

#### Core Engines (Infrastructure/Platform Services)
| Category | Apps | Purpose |
|----------|------|---------|
| **Storage** | `prismatic_storage_*` (7 apps) | Data persistence adapters |
| **OSINT** | `prismatic_osint_*` (7 apps) | Intelligence gathering |
| **Core** | `prismatic_core`, `prismatic_kernel` | Platform foundation |
| **Auth** | `prismatic_auth` | Authentication/authorization |
| **Agents** | `prismatic_agents` | AI agent runtime |
| **Telemetry** | `prismatic_telemetry` | Monitoring & observability |

---

## 2. New Architecture Proposal

### 2.1 Naming Convention

```
apps/
├── app_<PRODUCT_NAME>/           # Customer-facing products
│   ├── app_ai_drift/
│   ├── app_ai_drift_web/
│   ├── app_sparkline/
│   ├── app_sparkline_web/
│   ├── app_hawkeye/
│   ├── app_hawkeye_web/
│   ├── app_perimeter/
│   ├── app_perimeter_web/
│   ├── app_social/
│   └── app_visitor_intelligence/
│
└── prismatic_*/                  # Platform engines
    ├── prismatic_core/
    ├── prismatic_storage_*/
    ├── prismatic_osint_*/
    ├── prismatic_agents/
    └── prismatic_telemetry/
```

### 2.2 Decision Criteria

An app qualifies as a **PRODUCT** (`app_*`) if it meets ANY of these criteria:

1. **Customer-Facing**: Has direct end-user interaction
2. **Business Value**: Delivers standalone business value
3. **Revenue Generator**: Can be sold/licensed separately
4. **Independent Deployment**: Can run without other products
5. **Has Web Interface**: Includes `*_web` companion app

An app remains an **ENGINE** (`prismatic_*`) if it:

1. **Infrastructure**: Provides platform services
2. **Shared Utility**: Used by multiple products
3. **No Direct Users**: No end-user interface
4. **Technical Enabler**: Enables product features
5. **Cross-Cutting**: Security, logging, monitoring, etc.

### 2.3 Proposed Migrations

#### Phase 1: Clear Products (High Priority)
| From | To | Justification |
|------|-----|---------------|
| `ai_drift` | `app_ai_drift` | Standalone AI governance product |
| `ai_drift_web` | `app_ai_drift_web` | AI Drift web interface |
| `sparkline` | `app_sparkline` | Complete SaaS platform |
| `prismatic_hawkeye` | `app_hawkeye` | B2B visitor intelligence product |
| `prismatic_hawkeye_web` | `app_hawkeye_web` | Hawkeye web interface |
| `prismatic_perimeter` | `app_perimeter` | EASM product competing with BitSight |
| `prismatic_perimeter_web` | `app_perimeter_web` | Perimeter dashboard |
| `prismatic_visitor_intelligence` | `app_visitor_intelligence` | Visitor processing product |

#### Phase 2: Social Suite (Medium Priority)
| From | To | Justification |
|------|-----|---------------|
| `social_core` | `app_social_core` | Social integration product suite |
| `social_agents` | `app_social_agents` | Social agent management |
| `social_driver` | `app_social_driver` | Social automation driver |
| `social_fb` | `app_social_fb` | Facebook integration |
| `social_ui` | `app_social_ui` | Social UI components |
| `social_vault` | `app_social_vault` | Social data vault |

#### Phase 3: Borderline Cases (Requires Discussion)
| App | Current Status | Recommendation | Rationale |
|-----|----------------|----------------|-----------|
| `prismatic_ir_pvm` | Has web interface | → `app_ir_pvm` | If customer-facing |
| `prismatic_czech_autocrawler` | Domain-specific | → `app_czech_registry` | If productized |
| `prismatic_labs` | Experimental | Keep as engine | R&D playground |

---

## 3. Migration Strategy

### 3.1 Git History Preservation

Use `git mv` to preserve complete history:

```bash
# Example migration script
git mv apps/ai_drift apps/app_ai_drift
git mv apps/ai_drift_web apps/app_ai_drift_web
git commit -m "refactor: migrate ai_drift to product naming convention"
```

### 3.2 Dependency Updates

#### Step 1: Update mix.exs dependencies
```elixir
# Before
{:ai_drift, in_umbrella: true}

# After
{:app_ai_drift, in_umbrella: true}
```

#### Step 2: Update module references
```elixir
# Before
alias AiDrift.Governance

# After (module names unchanged, only app name)
alias AiDrift.Governance
```

#### Step 3: Update configuration
```elixir
# config/config.exs
# Before
config :ai_drift, ...

# After
config :app_ai_drift, ...
```

### 3.3 Migration Phases

```mermaid
gantt
    title Prismatic Restructuring Timeline
    dateFormat  YYYY-MM-DD
    section Phase 1
    Planning & Approval    :2026-02-01, 3d
    Backup & Preparation   :3d
    Core Products Migration :5d
    section Phase 2
    Social Suite Migration  :5d
    Testing & Validation   :3d
    section Phase 3
    Borderline Cases       :5d
    Documentation Update   :2d
    section Rollout
    Staging Deployment     :2d
    Production Deployment  :1d
    Monitoring            :7d
```

---

## 4. Implementation Plan

### 4.1 Pre-Migration Checklist

- [ ] **Backup**: Full repository backup
- [ ] **Branch**: Create `feature/product-restructuring` branch
- [ ] **CI/CD Review**: Identify all CI/CD pipeline references
- [ ] **Documentation**: List all docs needing updates
- [ ] **Dependencies**: Map cross-app dependencies
- [ ] **Database**: Review migration references
- [ ] **Config**: Audit all configuration files
- [ ] **Scripts**: Identify automation scripts to update

### 4.2 Migration Script

```bash
#!/bin/bash
# migrate-to-products.sh

set -e

echo "Starting Prismatic Product Migration..."

# Phase 1: Core Products
MIGRATIONS=(
  "ai_drift:app_ai_drift"
  "ai_drift_web:app_ai_drift_web"
  "sparkline:app_sparkline"
  "prismatic_hawkeye:app_hawkeye"
  "prismatic_hawkeye_web:app_hawkeye_web"
  "prismatic_perimeter:app_perimeter"
  "prismatic_perimeter_web:app_perimeter_web"
  "prismatic_visitor_intelligence:app_visitor_intelligence"
)

for migration in "${MIGRATIONS[@]}"; do
  IFS=':' read -r old new <<< "$migration"
  echo "Migrating $old → $new..."

  # Move the app
  git mv "apps/$old" "apps/$new"

  # Update app name in mix.exs
  sed -i '' "s/app: :$old/app: :$new/" "apps/$new/mix.exs"

  # Update config references
  find config -name "*.exs" -exec sed -i '' "s/config :$old/config :$new/" {} \;

  # Update dependencies in other apps
  find apps -name "mix.exs" -exec sed -i '' "s/{:$old, in_umbrella: true}/{:$new, in_umbrella: true}/" {} \;
done

echo "Migration complete!"
```

### 4.3 Validation Steps

1. **Compilation Check**
   ```bash
   mix compile --force
   ```

2. **Test Suite**
   ```bash
   mix test
   ```

3. **Dependency Graph**
   ```bash
   mix deps.tree
   ```

4. **Quality Gates**
   ```bash
   mix quality.gates
   ```

### 4.4 Rollback Plan

If issues arise:

```bash
# Immediate rollback
git checkout main
git branch -D feature/product-restructuring

# Or revert specific migrations
git revert <commit-hash>
```

---

## 5. Risk Analysis & Mitigation

### 5.1 Identified Risks

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| **Broken Dependencies** | Medium | High | Automated dependency update script |
| **CI/CD Pipeline Failure** | High | Medium | Pre-update all pipeline configs |
| **Configuration Drift** | Low | High | Comprehensive config audit |
| **Documentation Mismatch** | High | Low | Bulk documentation update |
| **Import Path Issues** | Medium | Medium | Global search/replace validation |
| **Database Migration Refs** | Low | High | Audit all migration files |

### 5.2 Risk Mitigation Strategies

1. **Feature Branch Strategy**: All work in isolated branch
2. **Incremental Migration**: One product at a time
3. **Automated Testing**: Full test suite after each migration
4. **Staging Validation**: Complete staging deployment test
5. **Rollback Ready**: Git history preserved for quick revert
6. **Team Communication**: Daily sync during migration

---

## 6. Benefits Analysis

### 6.1 Developer Experience Improvements

| Benefit | Impact | Measurement |
|---------|--------|-------------|
| **Clear Product Boundaries** | High | 90% reduction in "which app?" questions |
| **Faster Navigation** | High | 3x faster finding product code |
| **Intuitive Structure** | High | New developer onboarding -50% time |
| **Simplified Mental Model** | Medium | Fewer architecture discussions |
| **Better IDE Support** | Medium | Improved autocomplete/search |

### 6.2 Operational Benefits

| Benefit | Impact | Details |
|---------|--------|---------|
| **Independent Deployment** | High | Deploy products without engine changes |
| **Clear Ownership** | High | Product teams own `app_*` apps |
| **Simplified CI/CD** | Medium | Product-specific pipelines |
| **Better Monitoring** | Medium | Product-level metrics/alerts |
| **Easier Licensing** | High | Clear product boundaries for sales |

### 6.3 Long-term Maintainability

- **Reduced Cognitive Load**: Clear separation of concerns
- **Scalable Structure**: Easy to add new products
- **Technology Migration**: Easier to modernize individual products
- **Team Autonomy**: Product teams can work independently
- **Documentation**: Self-documenting structure

---

## 7. Success Metrics

### 7.1 Technical Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| **Zero Compilation Errors** | 100% | `mix compile` |
| **All Tests Pass** | 100% | `mix test` |
| **No Broken Dependencies** | 100% | `mix deps.tree` |
| **Quality Score Maintained** | 100/100 | `mix quality.gates` |

### 7.2 Developer Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| **Code Discovery Time** | -50% | Time to find product code |
| **PR Review Time** | -30% | Average PR review duration |
| **New Dev Onboarding** | -40% | Time to first contribution |
| **Architecture Questions** | -60% | Slack questions about structure |

---

## 8. Communication Plan

### 8.1 Stakeholder Communication

| Audience | Message | Channel | Timing |
|----------|---------|---------|--------|
| **Engineering** | Technical details, migration plan | Tech meeting | Week 1 |
| **Product** | Benefits, timeline | Product sync | Week 1 |
| **Leadership** | ROI, risks, timeline | Executive brief | Week 1 |
| **DevOps** | CI/CD changes | DevOps channel | Week 2 |

### 8.2 Documentation Updates

- [ ] Update main CLAUDE.md
- [ ] Update all app-specific CLAUDE.md files
- [ ] Update README.md files
- [ ] Update architecture diagrams
- [ ] Update developer onboarding guide
- [ ] Update CI/CD documentation
- [ ] Create migration guide for future reference

---

## 9. Approval & Sign-off

| Role | Name | Date | Signature |
|------|------|------|-----------|
| **Tech Lead** | | | |
| **Product Manager** | | | |
| **DevOps Lead** | | | |
| **Engineering Manager** | | | |

---

## Appendix A: Complete Migration Mapping

### Products (app_*)

| Current | New | Type |
|---------|-----|------|
| `ai_drift` | `app_ai_drift` | AI Governance |
| `ai_drift_web` | `app_ai_drift_web` | Web UI |
| `sparkline` | `app_sparkline` | Content Analysis |
| `prismatic_hawkeye` | `app_hawkeye` | Visitor Intelligence |
| `prismatic_hawkeye_web` | `app_hawkeye_web` | Web UI |
| `prismatic_perimeter` | `app_perimeter` | EASM |
| `prismatic_perimeter_web` | `app_perimeter_web` | Web UI |
| `prismatic_visitor_intelligence` | `app_visitor_intelligence` | Visitor Processing |
| `social_core` | `app_social_core` | Social Core |
| `social_agents` | `app_social_agents` | Social Agents |
| `social_driver` | `app_social_driver` | Social Driver |
| `social_fb` | `app_social_fb` | Facebook Integration |
| `social_ui` | `app_social_ui` | Social UI |
| `social_vault` | `app_social_vault` | Social Vault |

### Engines (prismatic_*)

All other `prismatic_*` apps remain unchanged as platform engines.

---

## Appendix B: Example Implementation

### Before (Current Structure)
```
apps/
├── ai_drift/              # Product mixed with engines
├── prismatic_core/        # Engine
├── prismatic_hawkeye/     # Product with engine prefix
├── prismatic_storage_*/   # Engines
├── sparkline/             # Product mixed with engines
└── social_*/              # Product suite mixed
```

### After (New Structure)
```
apps/
├── app_ai_drift/          # Clear product
├── app_hawkeye/           # Clear product
├── app_sparkline/         # Clear product
├── app_social/            # Clear product suite
├── prismatic_core/        # Clear engine
└── prismatic_storage_*/   # Clear engines
```

---

## Appendix C: Emergency Contacts

| Role | Name | Contact | Availability |
|------|------|---------|--------------|
| **Migration Lead** | TBD | | Business hours |
| **DevOps On-call** | TBD | | 24/7 |
| **Database Admin** | TBD | | Business hours |
| **Security Team** | TBD | | Business hours |

---

**Document Status**: PROPOSAL - Awaiting Review and Approval
**Next Steps**: Present to technical leadership for approval
**Target Start Date**: TBD after approval

---

*Built with precision. Ready for the future.*
*Prismatic Platform Architecture Team*
*2026-02-01*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
