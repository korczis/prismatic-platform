# NLLB — Žádný odkaz neopustit (No Link Left Behind)

**Full Name**: No Link Left Behind
**Acronym**: NLLB
**Authority Level**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY - Pre-commit hook `.githooks/pre-commit.d/42-nllb-enforcement`
**Verze**: 1.2.0 (ZOLA_ABSOLUTE_LINK_STYLE check + mass rewrite 2026-05-03)
**Created**: 2026-03-19
**Author**: Tomas Korcak (korczis)

---

## 🇨🇿 Manažerské shrnutí

Pilíř NLLB (No Link Left Behind) prosazuje strukturální integritu všech navigovatelných cest v platformě s nulovou tolerancí pro broken linky. Každý interní odkaz v markdownu, každý Zola `@/` reference, každá Phoenix routa, každý cross-reference v dokumentaci musí resolvovat na existující cíl. Rozbitý odkaz není drobnost — je to porušený slib uživateli a okamžitý zásah do důvěryhodnosti i SEO ranku promo stránky.

**Proč je to kritické.** Platforma má více než 21 000 dokumentů, 1 191 routů, 124 článků v Kompendiu a hustou síť cross-referencí mezi glossary entries, modulovými dokumenty a session logy. Bez automatické validace by se broken linky množily exponenciálně při každém přesunu nebo přejmenování souboru. Historicky (2026-03-13) došlo k tichému rozbití glossary cross-referencí, které nebylo zachyceno týdny — to byl zlomový moment, který vedl ke vzniku NLLB doktríny.

**Co se kontroluje.** Pre-commit hook `42-nllb-enforcement` sleduje osm typů porušení: ZOLA_CONTENT_SYMLINK (kritický symlink `sites/promo/content` → `apps/prismatic_web/priv/content`, jehož rozbití způsobí, že promo site má 0 stránek), ZOLA_INTERNAL_LINK (`@/path/file.md` na neexistující soubor), ZOLA_SECTION_INDEX (sekce bez `_index.md`), GLOSSARY_XREF (link na neexistující glossary entry), TEMPLATE_GET_PATH (`get_section`/`get_page` s nevalidní cestou), MARKDOWN_BROKEN_LINK (běžný `[text](path)` na neexistující soubor), ROUTE_ORPHAN (routa definovaná, ale controller chybí) a NAV_DEAD_LINK (navigační odkaz na nedefinovanou routu).

**Vyňato je rozumné minimum.** Externí URL (https://, http://) jsou validovány zvlášť přes `zola check`, kotvy (`#section`) jsou v rámci stránky, template proměnné (`{{ var }}`) jsou dynamické, testy a config soubory jsou mimo scope. Markery `# NLLB:EXEMPT`, `# NLLB:EXTERNAL_OK`, `# NLLB:PLANNED_OK`, `# NLLB:SYMLINK_OK`, `# NLLB:ROUTE_OK` slouží pro explicitní výjimky s odůvodněním.

**Recovery protokol je rychlý.** Pokud se symlink rozbije: `cd sites/promo && ln -sf ../../apps/prismatic_web/priv/content content`. Pokud chybí `_index.md`, vytvoř s frontmatter. Pokud je `@/` link broken, buď oprav target nebo vytvoř chybějící soubor. Validace `just validate-nllb` (a podvarianty `validate-nllb-zola`, `validate-nllb-routes`, `validate-nllb-xrefs`) ti ukážou všechna porušení v jednom přehledu.

## Original English specification

## Doctrine Statement

Every link in the platform MUST resolve. Every Zola content reference MUST point to an existing file.
Every internal `@/` link MUST have a corresponding content page. Every route MUST be reachable.
Broken links are broken promises to users - NLLB eliminates them with zero tolerance.

16th pillar in sequence: 3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+NLLB

---

## Purpose

Prevent broken links across the entire platform surface: Zola promo site content,
Phoenix LiveView routes, API endpoints, and cross-references in documentation.
A single broken link degrades user trust and SEO ranking. NLLB ensures structural
integrity of all navigable paths.

## Scope

### Zola Promo Site (`sites/promo/`)
- Internal `@/` links in markdown content MUST reference existing files
- Section `_index.md` files MUST exist for every referenced section
- Glossary cross-references MUST point to existing glossary entries
- Template `get_section()` / `get_page()` calls MUST reference valid paths
- The `content/` symlink MUST resolve to `apps/prismatic_web/priv/content/`

### Phoenix Routes (`apps/prismatic_web/`)
- All routes defined in `router.ex` MUST have corresponding controller/live modules
- Navigation links in templates MUST match defined routes
- API endpoint documentation MUST match actual routes

### Cross-Domain References
- CLAUDE.md links to `.claude/modules/` MUST resolve
- AGENTS.md links MUST point to existing agent files
- README cross-references MUST be valid

## Checks

| # | Check | Pattern Detected | Risk |
|---|-------|-----------------|------|
| 1 | **ZOLA_CONTENT_SYMLINK** | `sites/promo/content` missing or broken symlink | Entire promo site builds with 0 pages |
| 2 | **ZOLA_INTERNAL_LINK** | `@/path/file.md` pointing to non-existent file | Zola build failure or 404 |
| 3 | **ZOLA_SECTION_INDEX** | Section directory without `_index.md` | Section not rendered |
| 4 | **GLOSSARY_XREF** | Glossary link to non-existent glossary entry | 404 on glossary hover/click |
| 5 | **TEMPLATE_GET_PATH** | `get_section(path=...)` / `get_page(path=...)` with invalid path | Template render failure |
| 6 | **MARKDOWN_BROKEN_LINK** | `[text](path)` where path doesn't resolve | Broken navigation |
| 7 | **ROUTE_ORPHAN** | Route defined but controller/live module missing | HTTP 500 |
| 8 | **NAV_DEAD_LINK** | Navigation template link to undefined route | Dead nav item |

## Compliance Markers

```elixir
# NLLB:EXEMPT            - Exempt from all NLLB checks
# NLLB:EXTERNAL_OK       - External link allowed (not validated)
# NLLB:PLANNED_OK        - Link to planned/future content
# NLLB:SYMLINK_OK        - Symlink path justified
# NLLB:ROUTE_OK          - Route exists in non-standard location
```

```markdown
<!-- NLLB:EXEMPT -->
<!-- NLLB:EXTERNAL_OK - Link to external resource -->
<!-- NLLB:PLANNED_OK - Content coming in next sprint -->
```

## Exemptions

- External URLs (https://, http://) - checked separately by `zola check`
- Anchor-only links (`#section-name`)
- Template variables (`{{ variable }}`)
- Test files (`*_test.exs`, `test/`)
- Configuration files (`config/`)
- Enforcement/doctrine files themselves

## Critical Infrastructure

### Zola Content Symlink
The promo site content lives at `apps/prismatic_web/priv/content/` (for Docker packaging)
and is symlinked to `sites/promo/content/` (for Zola builds). This symlink is CRITICAL:

```
sites/promo/content -> ../../apps/prismatic_web/priv/content
```

If this symlink breaks, Zola sees 0 pages and the entire promo site is empty.

### Zola Build Verification
```bash
cd sites/promo && zola build 2>&1 | grep -E "pages|sections"
# Expected: "Building site... Done in Xs. -> Site has N pages, M sections"
# Failure: "-> Site content: 0 pages (0 orphan), 0 sections"
```

## Integration

```bash
just validate-nllb           # Run full NLLB validation
just validate-nllb-zola      # Zola-specific link validation
just validate-nllb-routes    # Phoenix route validation
just validate-nllb-xrefs     # Cross-reference validation
just validate-all-doctrines  # Includes NLLB in full doctrine run
```

## Prevention Architecture

NLLB prevents the class of failures where:
1. Content is moved without updating references (root cause of 2026-03-13 glossary breakage)
2. New sections are created without `_index.md`
3. Glossary entries are referenced before being created
4. Routes are removed but navigation links remain
5. Documentation links rot over time

## Recovery Protocol

If NLLB detects violations:
1. **Symlink broken**: `cd sites/promo && ln -sf ../../apps/prismatic_web/priv/content content`
2. **Missing _index.md**: Create section index with proper Zola frontmatter
3. **Broken @/ link**: Update link target or create missing content file
4. **Dead route**: Update navigation or restore route handler

---

## Triple-Defense Architecture (v1.2.0 — 2026-05-03)

NLLB enforcement for the promo site is layered into three independent gates so that no
single bypass produces a regression. All three layers MUST agree before broken refs can
land in `main`.

### Layer 1 — Pre-Commit Ratchet (Check 7)
**Hook**: `.githooks/pre-commit.d/42-nllb-enforcement` Check 7
**Script**: `scripts/validate-promo-broken-refs.sh check`
**Baseline**: `.nllb-promo-broken-refs.baseline` (currently 0)
**Behavior**: Counts broken `@/` references across promo content; fails commit if count
exceeds baseline. Update baseline (downward-only) via `validate-promo-broken-refs.sh update`.
**Bypass**: `# NLLB:PLANNED_OK` marker for explicitly approved future-content links.

### Layer 2 — Pre-Push Ratchet
**Hook**: `.githooks/pre-push` (NLLB section)
**Script**: same `scripts/validate-promo-broken-refs.sh check`
**Behavior**: Re-runs the same ratchet at push time so commits made with `--no-verify`
elsewhere in the chain (still BANNED) cannot reach the remote.

### Layer 3 — Zola Build Gate
**Config**: `sites/promo/config.toml` → `[link_checker] internal_level = "error"`
**Trigger**: `cd sites/promo && zola build` — every CI deploy job
**Behavior**: Zola itself refuses to produce a site with broken internal links. This is
the last line of defense and runs in GitHub Actions / promo-deploy workflow.

### Mix Tasks Supporting NLLB
| Task | Purpose | Modes |
|------|---------|-------|
| `mix promo.fix_links` | Multi-pass repair of broken refs / style violations | `--check` (audit) / apply |
| `mix promo.check_anchors` | Validate every `#anchor` resolves to a real heading | `--check` / summary |
| `mix promo.passes.raw_html_blank_line` | CommonMark blank-line normalization | `--check` / apply |

Pass modules under `apps/prismatic_web/lib/mix/tasks/promo/passes/`:
`absolute_style.ex`, `anchor_mismatch.ex`, `broken_at_ref.ex`, `phoenix_route.ex`,
`raw_html_blank_line.ex`, `section_typo.ex`, `helpers.ex`.

### Test Coverage
8 test files under `apps/prismatic_web/test/mix/tasks/promo/passes/` — one per pass
plus `helpers_test.exs`. Each pass is unit-tested with positive + negative fixtures.
Full ratchet end-to-end coverage via `apps/prismatic_web/test/mix/tasks/promo.fix_links_test.exs`.

### Compliance Marker `# NLLB:PLANNED_OK`
New marker for links to content that has been planned but not yet authored. Prevents
the ratchet from firing during multi-PR feature work while still requiring explicit
opt-in (cannot be silently ignored).

```markdown
<!-- NLLB:PLANNED_OK — glossary entry pending in PR #NNN -->
[Future Term](@/glossary/future-term.md)
```

```elixir
# NLLB:PLANNED_OK — controller forthcoming in milestone Q3-2026
get "/perimeter/v2", PerimeterV2Controller, :index
```

### Verification After Layer Updates
```bash
bash scripts/validate-promo-broken-refs.sh check  # Layer 1 + 2 ratchet
mix promo.check_anchors --check --quiet           # Anchor integrity
cd sites/promo && zola build                      # Layer 3 build gate
```
