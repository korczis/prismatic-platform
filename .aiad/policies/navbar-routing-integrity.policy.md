# Navbar Routing Integrity Policy

**Policy ID**: `navbar-routing-integrity`
**Version**: 1.0.0
**Authority**: ABSOLUTE SUPREME
**Enforcement**: MANDATORY PRE-COMMIT BLOCK

## Purpose

This policy prevents navbar routing regressions where navigation links point to non-existent routes, causing users to be redirected to catch-all routes, 404 pages, or external glossary sites instead of actual LiveView implementations.

## Enforcement Rules

### R1: Navbar Route Validation (BLOCKING)

**ALL navbar navigation links MUST point to existing LiveView routes**

```bash
# Check that every <.link navigate="/path"> in navigation.ex has a corresponding live route
scripts/validate-navbar-routes.sh --blocking
```

**Scope**: All navigation components in `apps/prismatic_web/lib/prismatic_web/components/`
**Method**: Cross-reference `navigate="/path"` attributes with `live "/path"` routes in router.ex

### R2: Route Consistency Check (BLOCKING)

**Navigation link paths MUST match actual route definitions exactly**

| Forbidden Pattern | Reason | Correct Pattern |
|------------------|--------|-----------------|
| `navigate="/hub/dd"` when route is `live "/dd"` | Route mismatch | `navigate="/dd"` |
| `navigate="/hub/osint"` when route is `live "/osint"` | Route mismatch | `navigate="/osint"` |
| Links to catch-all or non-LiveView routes | User experience degradation | Direct LiveView routes only |

### R3: Anti-Regression Protection (BLOCKING)

**Pre-commit hook MUST validate all navigation changes**

```bash
# .githooks/pre-commit Phase 11: Navbar Integrity
if git diff --cached --name-only | grep -E "(navigation\.ex|router\.ex)"; then
    echo "🔍 Phase 11: Navbar Routing Integrity Check"
    scripts/validate-navbar-routes.sh || exit 1
fi
```

## Violation Categories

| Level | Description | Action |
|-------|-------------|--------|
| **V1** | Route mismatch (navigate != live route) | ❌ BLOCK COMMIT |
| **V2** | Link to non-existent route | ❌ BLOCK COMMIT |
| **V3** | Link to catch-all/404 route | ❌ BLOCK COMMIT |
| **V4** | Link to external/glossary redirect | ❌ BLOCK COMMIT |

## Implementation Requirements

### 1. Validation Script

Create `scripts/validate-navbar-routes.sh`:

```bash
#!/bin/bash
# Extract all navigate="/path" from navigation.ex
# Cross-reference with live "/path" routes in router.ex
# Report mismatches and block if found
```

### 2. Pre-commit Integration

Add to `.githooks/pre-commit`:

```bash
# PHASE 11: NAVBAR ROUTING INTEGRITY CHECK
echo "🔍 Phase 11: Navbar Routing Integrity"
if ! scripts/validate-navbar-routes.sh; then
    echo "❌ NAVBAR ROUTING INTEGRITY FAILED"
    echo "Fix navigation links to point to existing LiveView routes"
    exit 1
fi
```

### 3. Mix Task Integration

Add to `apps/prismatic/lib/mix/tasks/quality/gates.ex`:

```elixir
navbar_routing: run_check("Navbar Routes", &check_navbar_routing/0)
```

## Exemptions

None. ALL navigation links must point to valid routes.

## Historical Context

**2026-02-20**: Initial incident - navbar linked to `/hub/dd` and `/hub/osint` but actual routes were `/dd` and `/osint`. Users experienced redirects to glossary instead of LiveView pages.

**Root Cause**: Route refactoring without updating navigation components, lack of validation in quality gates.

## Monitoring

- Pre-commit blocking validation
- Mix task quality gate integration
- Telemetry tracking for 404s from navbar clicks
- User session analysis for navigation bounce rates

---

**Enforcement Block**:

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  authority: absolute_supreme
  bypass: none
```

**Authority**: COSMIC CLEARANCE | **Exceptions**: NONE | **Bypass**: FORBIDDEN