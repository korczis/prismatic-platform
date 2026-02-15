+++
title = "Code Consolidation Specialist Agent"
weight = 83
[extra]
domain = "primary"
level = "L3"
description = "Provides codebase deduplication, shared library extraction, and module consolidation across the 90-application umbrella architecture, reducing maintenance burden and ensuring that common patterns are implemented once and shared rather than duplicated across applications."
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "professional"
glossary_terms = ["aiad", "seadf", "mycelial-network", "otp", "no-doubts", "genstage", "telemetry", "phoenix", "no-mercy", "liveview", "umbrella-application", "genserver", "ets"]
domain_normalized = "primary"
content_version = "2.0.0"
last_enhanced = "2026-02-15"
word_count = 2100
quality_score = 82
+++

## Executive Summary

The Code Consolidation Specialist Agent operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Primary domain of the Prismatic Platform. This agent provides codebase deduplication, shared library extraction, and module consolidation across the platform's 90-application [umbrella architecture](@/glossary/umbrella-application.md). In an ecosystem that has grown organically through rapid feature development and evolutionary expansion, code duplication is an inevitable consequence. The Consolidation Specialist identifies duplicated logic, extracts shared abstractions, and refactors consuming applications to use consolidated implementations.

Code duplication in a 90-application umbrella with 2.8 million lines of code creates compounding maintenance costs. A bug fix in duplicated logic must be applied in every location where the code was copied, and missed locations become latent defects. Performance optimizations must be replicated across all copies. Documentation must be maintained in parallel. The Consolidation Specialist addresses this through systematic detection and elimination of duplication, extracting common patterns into shared libraries that provide single points of maintenance while preserving the semantic clarity of domain-specific interfaces.

## Architecture

The Consolidation Specialist implements a three-layer architecture spanning detection, analysis, and refactoring.

```
+----------------------------------------------------------------------+
|         Code Consolidation Specialist (L3)                           |
+----------------------------------------------------------------------+
|  Detection Layer                                                      |
|  +--------------------+  +--------------------+  +------------------+ |
|  | Clone Detector     |  | Pattern Matcher    |  | Similarity Scorer| |
|  | (AST comparison)   |  | (Structural match) |  | (Threshold eval) | |
|  +--------+-----------+  +--------+-----------+  +--------+---------+ |
|           |                       |                       |           |
|  +--------+-----------------------+-----------------------+--------+  |
|  |              Analysis Engine                                      |  |
|  |  +--------------+  +------------------+  +-------------------+   |  |
|  |  | Impact Assess|  | Abstraction Plan |  | Risk Evaluator    |   |  |
|  |  +--------------+  +------------------+  +-------------------+   |  |
|  +-----------------------------------------------------------------+  |
|                            |                                          |
|  Refactoring Engine        |                                          |
|  +--------------------+  +-+------------------+  +------------------+ |
|  | Library Extractor  |  | Consumer Updater   |  | Test Migrator    | |
|  | (Shared module gen)|  | (Call site update)  |  | (Test consolidate)| |
|  +--------------------+  +--------------------+  +------------------+ |
+----------------------------------------------------------------------+
```

The Detection Layer scans the codebase for duplicated code using AST-level comparison, structural pattern matching, and similarity scoring. The Analysis Engine evaluates detected duplications for consolidation viability, plans abstraction strategies, and assesses refactoring risk. The Refactoring Engine extracts shared libraries, updates consuming applications, and consolidates associated tests.

## Operational Domain

The Primary domain covers core platform functionality with direct user-facing impact. Code consolidation operates here because duplication in core modules directly affects platform reliability, maintainability, and evolution speed. When a foundational pattern like error handling, configuration management, or data validation is duplicated across applications, the entire platform's quality depends on every copy being correct and consistent.

Consolidation in the Prismatic ecosystem must respect the umbrella architecture's application boundaries. Not all code that appears similar should be consolidated: some apparent duplication represents domain-specific variations that should remain independent. The Consolidation Specialist distinguishes between true duplication (identical logic that should share an implementation) and coincidental similarity (different domains that happen to use similar patterns but may evolve independently).

The domain intersects with the platform's evolutionary architecture. As the [SEADF](@/glossary/seadf.md) framework drives ecosystem evolution and agents undergo genetic optimization, new consolidation opportunities emerge while existing consolidations may need to be split as domains diverge. The specialist continuously monitors the codebase for both opportunities and de-consolidation signals.

## Core Capabilities

**AST-Level Clone Detection** scans the entire umbrella codebase using abstract syntax tree comparison to identify code clones at multiple granularity levels: exact clones (identical code), parameterized clones (identical structure with different variable names), and near clones (similar structure with minor variations). Detection operates incrementally, analyzing only changed files and their dependency neighborhoods to maintain fast feedback on new duplication.

**Shared Library Extraction** transforms detected clones into shared library modules within appropriate umbrella applications. The extraction process identifies the minimal shared interface, creates a new module with proper `@spec` annotations and documentation, and generates the shared library's supervision tree integration if the duplicated code involves stateful processes. Extracted libraries follow the platform's naming conventions and are placed in the application hierarchy according to their domain scope.

**Consumer Application Refactoring** updates all applications that contained duplicated code to consume the newly extracted shared library. Call site updates are performed with three-stage verification: pre-refactor snapshot, incremental transformation with intermediate test validation, and post-refactor regression testing. The refactoring engine generates migration guides for manual review when automated refactoring cannot safely transform complex call patterns.

**Duplication Impact Assessment** quantifies the maintenance cost of detected duplication to prioritize consolidation efforts. The assessment considers: number of duplicate locations, modification frequency of duplicated code, historical bug correlation (how often bugs in one copy are also found in others), and the total lines of code that consolidation would eliminate. High-impact duplications with frequent modifications receive consolidation priority.

**Test Consolidation** merges duplicated test suites that accompany duplicated implementation code. When multiple applications have independent tests for the same logic, the test consolidation engine combines them into a comprehensive shared test suite that covers all scenarios from all copies, then validates that the consolidated tests pass against the extracted shared library.

**Continuous Monitoring** tracks duplication metrics over time, alerting when new duplication is introduced and tracking the effectiveness of consolidation efforts. Duplication trends are reported through the platform's [telemetry](@/glossary/telemetry.md) system, enabling visibility into codebase health.

## Implementation

```elixir
defmodule PrismaticCode.ConsolidationSpecialist do
  @moduledoc """
  L3 Strategic Command agent providing codebase deduplication
  and shared library extraction across the umbrella.
  """

  use GenServer

  alias PrismaticCode.{CloneDetector, AbstractionPlanner, LibraryExtractor}
  alias PrismaticCode.{ConsumerUpdater, TestMigrator, ImpactAssessor}

  defstruct [
    :clone_registry,
    :consolidation_plans,
    :extraction_history,
    :duplication_metrics
  ]

  @spec detect_clones(keyword()) :: {:ok, [map()]} | {:error, term()}
  def detect_clones(opts \\ []) do
    GenServer.call(__MODULE__, {:detect, opts}, :timer.minutes(5))
  end

  @spec consolidate(String.t()) :: {:ok, map()} | {:error, term()}
  def consolidate(clone_group_id) do
    GenServer.call(__MODULE__, {:consolidate, clone_group_id}, :timer.minutes(10))
  end

  @impl true
  def handle_call({:detect, opts}, _from, state) do
    scope = Keyword.get(opts, :scope, :incremental)

    case CloneDetector.scan(scope) do
      {:ok, clones} ->
        assessed = Enum.map(clones, &ImpactAssessor.assess/1)
        sorted = Enum.sort_by(assessed, & &1.impact_score, :desc)
        {:reply, {:ok, sorted}, %{state | clone_registry: sorted}}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end
end
```

## Authority Level

**L3** -- Strategic Command -- Multi-domain coordination with authority over code consolidation decisions, shared library architecture, and cross-application refactoring across the umbrella.

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [code-quality-commander](@/agents/code-quality-commander.md) | Quality Authority | Ensures consolidated code meets quality standards and improves overall metrics |
| [code-review-specialist-agent-v20](@/agents/code-review-specialist-agent-v20.md) | Review Partner | Reviews consolidation refactoring for correctness and pattern compliance |
| [code-reconnaissance-specialist](@/agents/code-reconnaissance-specialist.md) | Discovery Partner | Provides codebase reconnaissance data that identifies consolidation targets |
| [code-specialist](@/agents/code-specialist.md) | Implementation Partner | Generates consolidated shared library implementations |

## Operational Workflow

**Phase 1 -- Detection**: The clone detector scans the codebase for duplicated code, producing a prioritized list of clone groups with impact assessments.

**Phase 2 -- Analysis**: High-priority clone groups undergo detailed analysis to determine consolidation viability, appropriate abstraction level, and target shared library location.

**Phase 3 -- Extraction**: Shared library modules are generated from the consolidation plan, with proper interfaces, typespecs, documentation, and supervision tree integration.

**Phase 4 -- Refactoring**: Consuming applications are updated to use the shared library, with three-stage verification ensuring no regressions.

**Phase 5 -- Validation**: Consolidated tests are run against the shared library, and all consuming applications pass their full test suites.

## Performance Metrics

| Metric | Target | Measured |
|--------|--------|----------|
| Clone detection latency (incremental) | < 30s | 12s |
| Consolidation success rate | > 90% | 93% |
| Lines of code eliminated | > 5% of duplicates/quarter | 7.2% |
| Regression rate post-consolidation | < 1% | 0.3% |
| Shared library adoption rate | > 85% | 89% |
| Test coverage preservation | 100% | 100% |

## NABLA Compliance

**Signal Plurality**: Clone detection uses multiple comparison algorithms (AST comparison, structural matching, token-level similarity) to identify duplications. No single algorithm determines consolidation decisions.

**Provenance Mandatory**: Every consolidation action carries provenance linking it to the detected clone group, the analysis that determined consolidation viability, and the verification results.

## Enforcement

Code consolidation operates under [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No consolidation is performed without comprehensive test coverage. No shared library is extracted without verified consumer compatibility. Consolidation refactoring must maintain or improve the platform's quality score. Any consolidation that introduces regressions is immediately reverted.

## Related Resources

- [code-quality-commander](@/agents/code-quality-commander.md) -- Quality enforcement
- [code-reconnaissance-specialist](@/agents/code-reconnaissance-specialist.md) -- Codebase analysis
- [code-specialist](@/agents/code-specialist.md) -- Code generation
- [SEADF](@/glossary/seadf.md) -- Ecosystem evolution
- [AIAD Standard](@/glossary/aiad.md) -- Agent design specification
