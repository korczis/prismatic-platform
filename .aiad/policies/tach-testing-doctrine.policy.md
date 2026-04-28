# TACH — Doktrína komplexního testování (Total Assurance Comprehensive Hardened)

**Full Name**: Total Assurance through Comprehensive Hardened testing
**Acronym**: TACH
**Authority Level**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY - Pre-commit hook blocking
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Created**: 2026-03-16
**Author**: Tomas Korcak (korczis)

---

## 🇨🇿 Manažerské shrnutí

TACH je sedmý pilíř doktríny Prismatic Platformy a představuje absolutní závazek ke komplexnímu testování. Každá řádka nového nebo změněného kódu musí projít vícevrstvou validací — žádný kód se nedostane do produkce bez pokrytí jednotkovými testy, property-based testy, funkčními testy, integračními testy, end-to-end testy a výkonnostními benchmarky tam, kde to dává smysl. Tato doktrína není doporučení, ale tvrdá brána, kterou vynucuje pre-commit hook a CI pipeline.

Důvod, proč platforma TACH vynucuje tak striktně, je jednoduchý: bez testů nelze prokázat, že kód funguje, a bez prokazatelnosti nelze platformu provozovat v produkci s očekávanou spolehlivostí. Každý modul `lib/*.ex` musí mít odpovídající `_test.exs` soubor — tato podmínka je hlídána automaticky a porušení blokuje commit. Pro čisté, stavové neutralní moduly (validátory, parsery, enkodéry, transformátory) je navíc povinné property-based testování, protože tyto moduly se nejlépe prověřují algebraickými invarianty (idempotence, asociativita, round-trip vlastnosti). Moduly přesahující hranice mezi aplikacemi v umbrella struktuře vyžadují integrační testy. LiveView komponenty a controllery vyžadují E2E testy přes Wallaby, protože pouze prohlížečová automatizace ověří skutečné chování viditelné uživateli.

V praxi se TACH projevuje jako sada osmi automatických kontrol v pre-commit hooku `20-tach-enforcement`, které ověřují existenci testovacího souboru, jeho neprázdnost, pokrytí veřejných funkcí, přítomnost property testů u čistých modulů, integračních testů u cross-app modulů, E2E testů u LiveView/Controller modulů, benchmarků u výkonově kritického kódu a dostatečnou hustotu assertions v testovacích souborech. Každá z těchto kontrol může commit zablokovat. Pokud je obejití nutné z opodstatněného důvodu (generovaný kód, tenké wrappery, boilerplate), používají se `# TACH:*` markery se zdůvodněním na stejné nebo následující řádce — markery jsou auditovatelné a jejich nadužívání spouští review.

Důsledky porušení TACH jsou okamžité a tvrdé: commit je odmítnut, autor musí doplnit chybějící testy nebo přidat řádně zdůvodněný marker. Bug-fix commity (`fix:`, `bugfix:`, `hotfix:`) navíc vyžadují regresní testy, které selhávají před opravou a procházejí po ní — tato podmínka je vynucována na úrovni commit-message hooku a zaručuje, že každá oprava chyby je trvale chráněna před regresí.

## Original English specification

## Doctrine Statement

**Every line of new or changed code in the Prismatic Platform MUST be covered by comprehensive, multi-layer testing. No code reaches production without passing through unit, property-based, functional, integration, end-to-end, and performance validation layers.**

TACH is the 7th doctrine pillar: **3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL**

---

## Test Layer Requirements

### Layer 1: Unit Tests (MANDATORY for all lib/*.ex)

**Scope**: Every public module must have a corresponding `_test.exs` file.

**Requirements**:
- One test file per source module
- All public functions (`def`) referenced in tests
- Assertions per test >= 1 (no assertion-free tests)
- Edge cases: nil inputs, empty collections, boundary values
- Error paths: invalid inputs trigger expected errors

**Framework**: ExUnit

```elixir
defmodule MyModule.SomeServiceTest do
  use ExUnit.Case, async: true

  describe "process/1" do
    test "processes valid input" do
      assert {:ok, result} = SomeService.process(%{valid: true})
      assert result.status == :completed
    end

    test "rejects nil input" do
      assert {:error, :invalid_input} = SomeService.process(nil)
    end

    test "handles empty map" do
      assert {:error, :missing_fields} = SomeService.process(%{})
    end
  end
end
```

### Layer 2: Property-Based Tests (MANDATORY for pure/stateless modules)

**Scope**: Modules classified as calculators, validators, parsers, encoders, decoders, serializers, converters, formatters, or transformers. Also modules with 3+ `@spec` declarations.

**Requirements**:
- Use `ExUnitProperties` or `StreamData`
- Test algebraic properties (idempotency, commutativity, associativity)
- Test round-trip properties (encode/decode, serialize/deserialize)
- Test invariant preservation
- Minimum: 1 property test per pure public function

**Framework**: StreamData + ExUnitProperties

```elixir
defmodule MyModule.ValidatorPropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  property "validation is idempotent" do
    check all input <- StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term()) do
      result1 = Validator.validate(input)
      result2 = Validator.validate(input)
      assert result1 == result2
    end
  end

  property "valid inputs always produce :ok tuples" do
    check all name <- StreamData.string(:alphanumeric, min_length: 1),
              age <- StreamData.integer(0..150) do
      assert {:ok, _} = Validator.validate(%{name: name, age: age})
    end
  end
end
```

### Layer 3: Functional Tests (MANDATORY for business logic)

**Scope**: Complete workflow testing through public API boundaries.

**Requirements**:
- Test complete user stories / use cases
- Test state transitions end-to-end within a module
- Test side effects (database writes, message sends)
- Test concurrent access patterns where applicable

**Framework**: ExUnit with setup/teardown

```elixir
defmodule MyModule.InvestigationWorkflowTest do
  use Prismatic.DataCase

  describe "complete investigation workflow" do
    test "creates, processes, and completes investigation" do
      {:ok, investigation} = Investigations.create(%{target: "example.com"})
      assert investigation.status == :pending

      {:ok, investigation} = Investigations.start(investigation)
      assert investigation.status == :in_progress

      {:ok, investigation} = Investigations.complete(investigation, %{findings: ["result"]})
      assert investigation.status == :completed
      assert length(investigation.findings) == 1
    end
  end
end
```

### Layer 4: Integration Tests (MANDATORY for cross-app modules)

**Scope**: Modules that alias/import from 2+ other umbrella apps, or make external service calls (Repo, HTTP, GenServer.call to other processes).

**Requirements**:
- Tag with `@tag :integration` or `@moduletag :integration`
- Test real cross-app interactions (not mocked)
- Test database transactions across domains
- Test message passing between GenServers
- Test external API contract compliance

**Framework**: ExUnit + IntegrationTestCase

```elixir
defmodule Prismatic.CrossDomainIntegrationTest do
  use Prismatic.IntegrationTestCase
  @moduletag :integration

  test "OSINT findings flow to storage and trigger agent coordination" do
    {:ok, finding} = PrismaticOsint.discover("target.com")
    {:ok, stored} = PrismaticStorage.persist(finding)
    assert stored.id != nil

    {:ok, agents} = PrismaticAgents.coordinate_on(stored)
    assert length(agents) > 0
  end
end
```

### Layer 5: End-to-End Tests (MANDATORY for LiveView/Controller changes)

**Scope**: Any module using `Phoenix.LiveView`, `Phoenix.LiveComponent`, or Controllers with HTML rendering.

**Requirements**:
- Tag with `@tag :e2e` or `@moduletag :e2e`
- Use Wallaby for browser automation
- Test user-visible behavior (not implementation details)
- Test critical user paths (login, navigation, form submission)
- Test error states visible to users
- Screenshot on failure (automatic via Wallaby config)

**Framework**: Wallaby + E2ECase

```elixir
defmodule PrismaticWeb.DashboardE2ETest do
  use PrismaticPlatform.E2ECase, async: false
  @moduletag :e2e

  test "dashboard loads and displays metrics", %{session: session} do
    session
    |> visit("/dashboard")
    |> assert_has(css(".metrics-panel"))
    |> assert_has(css(".agent-status", text: "Active"))
  end
end
```

### Layer 6: Performance Benchmarks (MANDATORY for performance-critical code)

**Scope**: GenServers with high-frequency callbacks, ETS-heavy modules (3+ :ets operations), modules annotated with `# TACH:PERF_CRITICAL`.

**Requirements**:
- Use Benchee for consistent benchmarking
- Define explicit performance targets (ms, ops/sec)
- Compare against baseline measurements
- Test memory allocation patterns
- Report HTML/JSON artifacts

**Framework**: Benchee

```elixir
defmodule Prismatic.CacheBenchmarkTest do
  use ExUnit.Case
  @moduletag :benchmark
  @moduletag timeout: 300_000

  @lookup_target_us 10  # microseconds
  @insert_target_us 50

  test "cache operations meet performance targets" do
    cache = setup_cache_with_data(10_000)

    results = Benchee.run(%{
      "lookup" => fn -> Cache.get(cache, :rand.uniform(10_000)) end,
      "insert" => fn -> Cache.put(cache, :rand.uniform(100_000), "value") end
    }, warmup: 2, time: 5, memory_time: 2)

    lookup_median = get_median_us(results, "lookup")
    assert lookup_median < @lookup_target_us,
      "Lookup #{lookup_median}us exceeds target #{@lookup_target_us}us"
  end
end
```

---

## TACH Compliance Markers

When a check cannot be satisfied for a justified reason, use these markers **in the source file** (not the test file):

| Marker | Meaning | When to Use |
|--------|---------|-------------|
| `# TACH:EXEMPT` | Exempt from all TACH checks | Generated code, thin wrappers, boilerplate |
| `# TACH:PROPERTY_OK` | No property tests needed | Stateful module misclassified as pure |
| `# TACH:INTEGRATION_OK` | No integration test needed | Cross-app refs are type-only (no runtime calls) |
| `# TACH:E2E_OK` | No E2E test needed | LiveView helper without user-facing routes |
| `# TACH:BENCHMARK_OK` | No benchmark needed | ETS usage is infrequent / not hot-path |
| `# TACH:PERF_CRITICAL` | Force benchmark requirement | Mark any module as performance-critical |

**Marker Rules**:
- Markers MUST include justification on the same or next line
- Markers are auditable and can be queried: `grep -r "TACH:" apps/ lib/`
- Excessive marker usage triggers review (>10% of modules)

---

## Enforcement Mechanism

### Pre-Commit Hook: `20-tach-enforcement`

**Location**: `.githooks/pre-commit.d/20-tach-enforcement`
**Order**: After NMND (05), FLLM (10), M5M (15); before Apple metadata (50) and NCLB (95)
**Behavior**: BLOCKING - commit rejected on violation

**8 Automated Checks**:

| # | Check | Scope | Blocking |
|---|-------|-------|----------|
| 1 | Test file exists | Every lib/*.ex | YES |
| 2 | Test file not empty | Has test/describe/property blocks | YES |
| 3 | Public function coverage | New `def` functions in test file | YES |
| 4 | Property tests | Pure/stateless modules (3+ @spec) | YES |
| 5 | Integration tests | Cross-app modules (2+ cross-refs) | YES |
| 6 | E2E tests | LiveView/Controller modules | YES |
| 7 | Benchmark tests | Performance-critical modules | YES |
| 8 | Test quality | Assertion density in test files | YES |

### Commit-Message Hook Enhancement

Bug fix commits (`fix:`, `bugfix:`, `hotfix:`) already require regression test files (existing enforcement in `.githooks/commit-msg`).

TACH extends this: ALL commit types with lib/ changes must have corresponding test changes.

---

## Exemptions

The following file types are automatically exempt from TACH:

- Test files themselves (`*_test.exs`, `test/**`)
- Test support and fixtures (`test/support/`, `test/fixtures/`)
- Configuration files (`config/*.exs`, `mix.exs`, `mix.lock`)
- Database migrations (`priv/repo/migrations/`)
- Release configuration (`rel/`)
- Application modules (`application.ex`) - thin OTP wrappers
- Repo modules (`repo.ex`) - generated Ecto repos
- Endpoint modules (`endpoint.ex`) - Phoenix boilerplate
- Documentation (`*.md`)
- Non-Elixir files
- Enforcement/doctrine files (self-referential exclusion)

---

## Justfile Commands

```bash
just validate-tach              # Run TACH validation on all staged files
just test-tach                  # Run complete TACH test suite (all layers)
just test-tach-unit             # Run unit tests only
just test-tach-property         # Run property-based tests only
just test-tach-integration      # Run integration tests only
just test-tach-e2e              # Run E2E tests only
just test-tach-benchmark        # Run benchmark tests only
just tach-coverage-report       # Generate TACH coverage report
just tach-audit                 # Audit TACH:* markers across codebase
```

---

## Quality Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| Unit test coverage | 100% of lib/*.ex modules | `find apps/*/lib -name "*.ex" \| wc -l` vs test count |
| Property test coverage | 100% of pure modules | Modules with 3+ @spec having property tests |
| Integration test coverage | 100% of cross-app modules | Cross-ref modules with @tag :integration tests |
| E2E test coverage | 100% of LiveView/Controllers | UI modules with @tag :e2e tests |
| Benchmark coverage | 100% of perf-critical modules | GenServer/ETS-heavy modules with Benchee tests |
| Assertion density | >= 1 assertion per test | Total assertions / total tests |
| Test execution time | Unit <5min, Integration <10min | CI pipeline timing |

---

## Relationship to Other Doctrines

| Doctrine | Relationship to TACH |
|----------|---------------------|
| **NMND** | TACH inherits zero-tolerance: no untested code reaches production |
| **NWB** | Tests are permanent artifacts - no removal without replacement |
| **M5M** | Individual test suites must complete within 5 minutes |
| **NCLB** | Test coverage claims must be evidence-backed and dynamically validated |
| **3NL** | Tests validate all three architecture layers |
| **FLLM** | E2E tests validate Flowbite UI compliance |

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)
