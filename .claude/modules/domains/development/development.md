# Modul Development — Vývojářské standardy (Development Module)

## 🇨🇿 Manažerské shrnutí

Tento modul je **vývojářskou doménou** Prismatic Platform a slouží jako kanonický zdroj pravdy pro standardy psaní kódu v Elixir/OTP, Phoenix, LiveView a souvisejících technologiích. Načítá se vždy, když agent pracuje na úlohách typu implementace nové funkce, refaktoring, oprava chyby, nebo kdykoliv je nutné ověřit, že změna splňuje technické a kvalitativní standardy platformy.

Modul pokrývá několik klíčových oblastí. **Elixir/OTP standardy** vyžadují povinné `@moduledoc`, `@doc` a `@spec` u všech veřejných funkcí, preferenci pattern matchingu před podmínkovou logikou, použití GenServer pro stavové procesy a Task pro asynchronní práci. **Testovací požadavky** podle TACH doctríny pokrývají unit testy (mirrored path), property testy (ExUnitProperties pro čisté moduly), integration testy (s tagem `:integration`), E2E testy (Wallaby pro LiveView/Controller změny) a Benchee benchmarky pro výkonově kritický kód.

Modul také definuje **zakázané vzory kódu**, které jsou striktně vynucovány skrze ZERO, PERF a SEAL pilíře. ZERO blokuje runtime crash patterny jako `String.to_atom/1` nebo bare rescue. PERF blokuje výkonové anti-patterny typu `length(list) == 0` nebo neomezené `Repo.all`. SEAL blokuje bezpečnostní zranitelnosti typu SQL injection nebo hardcoded secrets. Všechny tyto kontroly běží jako součást pre-commit hooku a `mix check.doctrines` validátoru.

Typické scénáře použití zahrnují onboarding nového vývojáře (modul slouží jako referenční mapa), code review (validace dodržování standardů), a investigaci chyby (banned patterns často vedou k rychlé identifikaci root cause). Modul má těsnou vazbu na **Ultimate Best Practices Guide** v `docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md`, který poskytuje detailní rozšíření pro každou kategorii standardů. Také se odkazuje na navigation policy v `.aiad/policies/navbar-routing-integrity.policy.md` a SEO patterny v `.aiad/policies/zero-runtime-error-prevention.policy.md`.

## Original English content

# Development Module

## Elixir/OTP Standards
- All public functions: @moduledoc + @doc + @spec mandatory
- Pattern matching preferred over conditional logic
- GenServer for stateful processes, Task for async work
- Supervision trees for fault tolerance
- ETS for high-performance read-heavy caches

## Quick Setup
```bash
just setup     # Complete environment setup
just serve     # Dev server (port 4000)
just quality   # Quality gates (MANDATORY before commit)
just test      # Full test suite + coverage
```

## Code Quality Gates
- Zero compilation warnings
- Credo strict compliance
- Dialyzer type checking
- 100% test coverage for new/changed code
- Pre-commit hooks enforce all doctrine pillars

## Testing Requirements (TACH Doctrine)
- **Unit Tests**: Every lib/*.ex module must have corresponding _test.exs
- **Property Tests**: Pure modules (validators, parsers) must use ExUnitProperties
- **Integration Tests**: Cross-app modules need @tag :integration tests
- **E2E Tests**: LiveView/Controller changes need Wallaby @tag :e2e tests
- **Benchmarks**: Performance-critical code needs Benchee benchmarks

## Banned Code Patterns (ZERO+PERF+SEAL)

**Runtime Safety (ZERO)**:
- `String.to_atom/1` -> `String.to_existing_atom/1` (atom table exhaustion)
- `rescue _` -> `rescue e in [SpecificError]` (silent error swallowing)
- `:erlang.binary_to_term(data)` -> `binary_to_term(data, [:safe])` (code execution)
- `Process.sleep` in GenServers -> `receive do after N -> :ok end` (message blocking)
- `map.key` on plain maps in HEEx -> `Map.get(map, :key)` (KeyError on missing keys)

**Performance (PERF)**:
- `length(list) == 0` -> `list == []` (O(n) vs O(1))
- `length(list) > 0` -> `list != []` (O(n) vs O(1))
- `Repo.all(query)` without limit -> always `|> limit(N)` (memory explosion)
- `Enum.map(items, &Repo.get/1)` -> batch query with `where: id in ^ids` (N+1)

**Security (SEAL)**:
- `fragment("col = '#{val}'")` -> `fragment("col = ?", ^val)` (SQL injection)
- Hardcoded secrets -> `System.get_env/1` (credential exposure)
- `Code.eval_string(user_input)` -> controlled execution (code injection)

## Architecture Patterns
- Umbrella app structure: 142 apps in apps/
- Feature-grouped organization (not file-type grouped)
- Composition over inheritance
- Behaviour-based abstractions for pluggable backends

## Doctrine Validation Engine (2026-03-25)
```bash
mix check.doctrines                    # Run all 18 pillar checks
mix check.doctrines --pillar zero      # Single pillar
mix check.doctrines --fix              # Auto-fix where possible
```
18 enforceable pillars: 3NL, NMND, NWB, FLLM, M5M, NCLB, TACH, ZERO, PERF, SEAL, DEPS, DOCS, OTEL, GITL, KNOW, RDME, NLLB, HYGIENE
(3NL is architectural meta-pillar without dedicated checker)

## Repository Hygiene (2026-03-25)
- 4-layer: .gitignore + pre-commit + CI + emergency cleanup
- GitLab CI: `.gitlab-ci/repo-hygiene.yml`

## Benchmarking (2026-03-25)
- 10 Benchee files covering 363 LiveView routes
- Location: `apps/prismatic_web/benchmarks/liveview_routes_*_benchmark.exs`

## NLLB - No Link Left Behind (2026-03-21)
- Policy: `.aiad/policies/nllb-no-link-left-behind.policy.md`
- Pre-commit hook: `.githooks/pre-commit.d/42-nllb-enforcement`
- Validation: `scripts/validate-nllb.sh`
- All internal documentation links must resolve to existing files

## Navigation & Routing Conventions (2026-03-25)

### Sidebar Live Session Rule
All sidebar links in `app.html.heex` MUST stay within the `:hub` live_session or target a session with `layout: {:app}` (same sidebar). Cross-session links to `:landing` or `:platform_pages` cause layout switches where the sidebar disappears.

| OK | NOT OK |
|----|--------|
| `/hub/glossary` (`:hub` session) | `/glossary` (`:platform_pages`, no sidebar) |
| `/hub/osint/email` (`:hub` session) | `/osint/public/email` (`:osint_public` session) |
| `/dev/tools` (`:dev_tools`, same `:app` layout) | `/home` (`:landing`, landing layout) |

### Quick Links Coverage
`@quick_link_prefixes` in `layouts.ex` must cover all major sidebar sections for the PlatformQuickLinks bar to work consistently.

### Duplicate Prevention
Each route should appear in exactly one sidebar section. No duplicate links across sections.

### Policy Reference
- `.aiad/policies/navbar-routing-integrity.policy.md` (v2.0.0)

## SEO Patterns (2026-03-21)
- SocialMeta prefix routing covers 500+ routes automatically
- Unsafe map dot access banned in HEEx (use Map.get/2)
- Policy: `.aiad/policies/zero-runtime-error-prevention.policy.md`

## Best Practices Guide
See [Ultimate Best Practices Guide](../../../../docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md)
