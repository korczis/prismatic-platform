# Politika integrity routování navbaru a sidebaru / Navbar & Sidebar Routing Integrity Policy

**Policy ID**: `navbar-routing-integrity`
**Version**: 2.1.0 (CZE bilingual upgrade 2026-04-28)
**Authority**: ABSOLUTE SUPREME
**Enforcement**: MANDATORY PRE-COMMIT BLOCK

## 🇨🇿 Manažerské shrnutí

Tato politika zajišťuje, že každý odkaz v navigaci (navbar, sidebar) Phoenix LiveView aplikace ukazuje na existující funkční trasu. Cílem je předcházet regresím navigace, kdy uživatel klikne na odkaz a místo cílové stránky vidí 404, redirect na slovník, nebo neočekávaně přepnutý layout. Politika reaguje na konkrétní incident z února 2026, kdy navbar odkazoval na `/hub/dd` a `/hub/osint`, ale skutečné trasy byly `/dd` a `/osint` — uživatelé byli přesměrováni do glossary místo na zamýšlené LiveView stránky.

**Pět vynucovacích pravidel**. **R1 (validace tras, blokující)** — každý `<.link navigate="/path">` v navigation.ex musí mít odpovídající `live "/path"` v router.ex. Skript `scripts/validate-navbar-routes.sh` provádí cross-reference. **R2 (konzistence, blokující)** — cesty v navigaci musí přesně odpovídat definicím tras, žádné implicitní mapování přes catch-all nebo non-LiveView trasy. **R3 (prevence cross-session odkazů, blokující)** — odkazy v sidebaru nesmí překračovat hranice `live_session` do session s odlišným layoutem. Sidebar v `app.html.heex` se vykresluje v session `:hub` s layoutem `:app`; odkaz na trasu v session `:landing` (layout `:landing`, bez sidebaru) způsobí plné načtení stránky, mizení sidebaru, rozbití back-button chování a nekonzistentní active-state highlight. Výjimkou je session `:dev_tools`, která sdílí layout `:app`. **R4 (anti-regrese, blokující)** — pre-commit hook (Phase 11) spouští validační skript při každé změně `navigation.ex`, `router.ex` nebo `app.html.heex`. **R5 (duplicitní odkazy, varování)** — stejná trasa nesmí figurovat ve více sekcích sidebaru, jinak se uživateli zobrazí více zvýrazněných položek a navigační hierarchie se stává matoucí.

**Klasifikace porušení**: V1-V5 blokují commit (mismatch trasy, neexistující trasa, catch-all/404, externí redirect, cross-session layout mismatch). V6 generuje varování (duplicitní odkaz). **Žádné výjimky** nejsou přípustné — každý navigační odkaz musí směřovat na platnou trasu.

**Implementace** vyžaduje validační skript `scripts/validate-navbar-routes.sh`, integraci do pre-commit hooku v phase 11 a Mix task `mix quality.gates` s kontrolou `navbar_routing`. **Historický kontext**: Audit cross-session navigace v březnu 2026 odhalil 7 problematických odkazů (`/home`, `/labs`, `/sdk/playground`, `/glossary`, `/osint/public/email`, `/developers`), které byly opraveny mapováním na ekvivalenty v scope `/hub/`. **Monitorování** zahrnuje pre-commit blokování, integraci s mix quality gates, telemetrii pro 404 z navbar kliknutí a analýzu bounce rate.

## Original English specification

## Purpose

This policy prevents navigation routing regressions where sidebar or navbar links point to non-existent routes, cross live_session boundaries causing layout switches, or create inconsistent user experiences.

## Enforcement Rules

### R1: Navbar Route Validation (BLOCKING)

**ALL navigation links MUST point to existing LiveView routes**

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

### R3: Cross-Session Link Prevention (BLOCKING)

**Sidebar links MUST NOT cross live_session boundaries to sessions with different layouts**

Links in `app.html.heex` sidebar are rendered within the `:hub` live_session (layout: `:app`).
Linking to routes in other live_sessions causes:
- Full page reload (not LiveView navigate)
- Layout switch (sidebar disappears if target uses `:landing` or `:root` layout)
- Broken back-button behavior
- Inconsistent active-state highlighting

| Forbidden Sidebar Link | Target Session | Layout | Fix |
|----------------------|----------------|--------|-----|
| `/home` | `:landing` | `:landing` (no sidebar) | Remove or use `/hub/dashboard` |
| `/labs` | `:landing` | `:landing` (no sidebar) | Remove from sidebar |
| `/glossary` | `:platform_pages` | `:root` (no sidebar) | Use `/hub/glossary` |
| `/sdk/playground` | `:platform_pages` | `:root` (no sidebar) | Remove from sidebar |
| `/osint/public/*` | `:osint_public` | `:app` (OK layout) | Use `/hub/osint/*` equivalent |
| `/developers` | `:platform_pages` | `:root` (no sidebar) | Remove from sidebar |

**Exception**: `/dev/*` routes are in `:dev_tools` session but use `layout: {:app}` (same sidebar), so cross-session navigation is acceptable (full reload but consistent layout).

### R4: Anti-Regression Protection (BLOCKING)

**Pre-commit hook MUST validate all navigation changes**

```bash
# .githooks/pre-commit Phase 11: Navbar Integrity
if git diff --cached --name-only | grep -E "(navigation\.ex|router\.ex|app\.html\.heex)"; then
    echo "Phase 11: Navbar Routing Integrity Check"
    scripts/validate-navbar-routes.sh || exit 1
fi
```

### R5: Duplicate Link Prevention (WARNING)

**The same route MUST NOT appear in multiple sidebar sections**

When a route appears in multiple sidebar sections, users see multiple highlighted items and the navigation hierarchy becomes confusing. Each route should have exactly one canonical sidebar location.

## Violation Categories

| Level | Description | Action |
|-------|-------------|--------|
| **V1** | Route mismatch (navigate != live route) | BLOCK COMMIT |
| **V2** | Link to non-existent route | BLOCK COMMIT |
| **V3** | Link to catch-all/404 route | BLOCK COMMIT |
| **V4** | Link to external/glossary redirect | BLOCK COMMIT |
| **V5** | Cross-session link with layout mismatch | BLOCK COMMIT |
| **V6** | Duplicate route in multiple sidebar sections | WARNING |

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

**2026-03-25**: Cross-session navigation audit - sidebar contained 7 links pointing to routes in different live_sessions (`:landing`, `:platform_pages`, `:osint_public`), causing layout switches (sidebar disappearing), duplicate links (`/hub/commits` in 2 sections, `/hub/investigations` standalone + dropdown), and incomplete quick_link_prefixes (10 of 50+ sections).

**Root Cause**: Organic growth of sidebar without enforcing live_session boundary awareness. Routes existed in public scopes for SEO/public access but sidebar linked to public versions instead of authenticated `/hub/` equivalents.

**Fixes Applied (2026-03-25)**:
- Removed cross-session links: `/home`, `/labs`, `/sdk/playground`, `/osint/public/email`
- Fixed to hub equivalents: `/glossary` -> `/hub/glossary`, `/osint/public/email` -> `/hub/osint/email`
- Removed duplicates: standalone Investigations link, Commits in Platform section
- Expanded quick_link_prefixes from 10 to 19 mappings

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
