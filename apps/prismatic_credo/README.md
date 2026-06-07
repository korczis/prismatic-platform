# Aplikace prismatic_credo — Vlastní kontroly kvality kódu (Prismatic Credo)

## 🇨🇿 Manažerské shrnutí

`prismatic_credo` je **specializované rozšíření Credo statické analýzy** o kontroly specifické pro Prismatic Platformu — vynucuje doménově specifická pravidla, která standardní Credo neumí zachytit: správnou implementaci storage trait systému, strukturu agent modulů (`@behaviour`), konzistentní pojmenování telemetry událostí a dodržování konfiguračních vzorů. V kontextu **AI-Assisted Development (AIAD)**, kdy LLM generují významné části kódu, slouží jako automatická kontrolní brána zajišťující, že strojově vygenerovaný kód splňuje stejně přísné standardy jako kód psaný člověkem.

Filosofie je deklarativní: pravidlo *co* je problém je odděleno od toho *jak* se detekuje (modul `Credo.Check` s `Macro.prewalk` AST procházením). Pravidla jsou tagována (`:prismatic`) a kategorizovaná podle priority (`:high`, `:medium`, `:low`), takže CI pipeline může selektivně blokovat critical violations a varovat na minor patterns. Klíčové vlastní kontroly: `StorageTraitUsage` (správná implementace `PrismaticStorage.Trait`), `AgentBehaviour` (struktura agent modulů), `TelemetryEvents` (jmenné konvence událostí), `ConfigValidation` (povinné konfigurační klíče), a do budoucna `NablaAxiomIntegrity` (compliance s NABLA axiomy epistemického jádra).

Pro platformu je `prismatic_credo` **napříč-pilířovým nástrojem** — nepatří do žádné konkrétní domény, ale slouží všem 18 doktrinálním pilířům (3NL, NMND, NWB, FLLM, ZERO, PERF, SEAL, DOCS atd.). V dubnu 2026 zachytil regression bug ve vlastní `SuggestUnusedVariablePrefix` kontrole (43K falešně pozitivních), který byl opraven přidáním AST body walkeru s allow-listem (`conn`, `assigns`, `socket`); tato oprava je nyní pokryta regresním testem v `apps/prismatic_credo/test/credo/check/regression/`. Rozšiřitelnost je triviální: implementujte `Credo.Check` behaviour, otagujte `:prismatic`, registrujte v `.credo.exs`.

---

## Original English content

# Prismatic Credo (`prismatic_credo`) - Code Quality & Architectural Compliance Enforcer

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-code%20quality-blue.svg)]()

## Abstract

`prismatic_credo` is a specialized static analysis module within the Prismatic Platform, providing a suite of custom Credo checks. It rigorously enforces platform-specific coding standards, architectural guidelines, and best practices across the entire codebase. This module is instrumental in ensuring code quality, consistency, and compliance within a multi-agent, distributed system, acting as a critical automated quality gate in Continuous Integration/Continuous Deployment (CI/CD) pipelines and foundational for maintaining the integrity and long-term maintainability of code, particularly in AI-Assisted Development (AIAD) workflows.

---

## 1. Theoretical Foundation

### 1.1 Problem Statement

Maintaining high code quality, consistency, and architectural adherence across a large, distributed, and continuously evolving codebase is a significant challenge. Manual code reviews are often insufficient or inconsistent, especially in contexts involving AI-Assisted Development (AIAD) where code generation is prevalent. `prismatic_credo` addresses these challenges by integrating principles from static analysis, software quality assurance, and architectural governance:

-   **Static Code Analysis & Software Quality:** Static analysis involves examining code without executing it to detect potential errors, vulnerabilities, and deviations from coding standards. By automating these checks, `prismatic_credo` enables early detection of defects, improves code reliability, and significantly reduces the effort required for manual code reviews, thereby elevating overall software quality.
-   **Architectural Enforcement & Design Patterns:** The module serves as a critical mechanism for programmatically enforcing adherence to the Prismatic Platform's specific architectural patterns (e.g., [Trait-based storage](#prismatic_storage_core), [Agent Behaviors](#behaviour)), design principles, and inter-module contracts. This proactive enforcement reduces architectural drift, ensures modularity, and maintains the intended system structure, which is vital for long-term scalability and maintainability.
-   **Declarative vs. Imperative Quality Checks:** Credo's rule-based nature aligns with declarative quality enforcement. This approach separates *what* constitutes a quality issue from *how* that issue is detected, enhancing flexibility and making rules easier to define, understand, and modify.
-   **Automated Quality Gates & Continuous Integration (CI):** `prismatic_credo` acts as an essential automated quality gate within CI/CD pipelines. By automatically flagging non-compliant code, it prevents the introduction of quality issues into the main codebase, ensuring that only code meeting predefined standards is merged or deployed.
-   **Cognitive Load Reduction for Developers:** Consistent code styles, naming conventions, and enforced best practices reduce the cognitive load for developers. This predictability allows developers to focus on problem-solving rather than deciphering inconsistent code, leading to faster development cycles, fewer errors, and a more pleasant development experience across the team.
-   **AI-Assisted Development (AIAD) & Code Quality:** In AIAD workflows, where Large Language Models (LLMs) might generate significant portions of code, `prismatic_credo` is indispensable. It ensures that AI-generated code adheres to platform standards, is robust, maintainable, and integrates seamlessly with human-written code, preventing the propagation of AI-introduced code smells or architectural violations.

---

## 2. Architecture & Design

`prismatic_credo` extends the Credo static analysis framework with platform-specific rules, acting as a dedicated enforcer of Prismatic's code quality and architectural guidelines.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Development Workflow
        A[Developer Commits Code] --> B{CI/CD Pipeline};
        C[AI-Assisted Development (AIAD)] -- Generates Code --> A;
    end

    subgraph "Prismatic Credo (prismatic_credo)"
        B -- Executes --> D[Credo CLI Tool];
        D -- Loads --> E[Custom Prismatic Checks];
        D -- Applies --> F[Built-in Credo Checks];
        E & F -- Analyze --> G[Source Code Files];
        G -- Relies On --> H[Prismatic Core (Shared Patterns)];
        D -- Produces --> I[Violation Reports];
    end

    subgraph Prismatic Platform Services
        I -- Feeds Into --> J[Automated Quality Gates];
        J -- Blocks/Approves --> K[Code Merge/Deployment];
        I -- Published To --> L[Prismatic Web (Quality Dashboard)];
        I -- Logged By --> M[Prismatic Audit];
        E -- Configured By --> N[Prismatic Tooling];
        J -- Enforced By --> O[App AI Safety];
        J -- Informed By --> P[Prismatic AI Alignment Core];
    end

    style D fill:#fff,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style P fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Features

-   **Custom Checks**: Implements platform-specific Credo checks that enforce unique coding standards, architectural patterns, and best practices tailored to the Prismatic Platform.
-   **Style Enforcement**: Ensures consistent coding patterns and stylistic guidelines across the entire codebase, reducing cognitive load for developers.
-   **Architectural Adherence**: Programmatically verifies adherence to critical architectural guidelines (e.g., proper trait implementation, agent module structure), preventing architectural drift.
-   **CI/CD Integration**: Seamlessly integrates into Continuous Integration and Continuous Deployment pipelines, acting as an automated quality gate.
-   **Configurable Priority**: Custom checks can be assigned different priorities (`:high`, `:medium`, `:low`) and categories, allowing for flexible rule enforcement.
-   **AIAD Compatibility**: Designed to provide immediate feedback on AI-generated code, ensuring it meets the same stringent quality standards as human-written code.

### 2.3 Custom Checks Examples

| Check | Purpose | Priority |
|-------|---------|----------|
| `StorageTraitUsage` | Ensures proper implementation and usage of [Prismatic Storage](#prismatic_storage) traits. | High |
| `AgentBehaviour` | Validates the structure and adherence to the `@behaviour` contract for [Prismatic Agents](#prismatic_agents) modules. | High |
| `TelemetryEvents` | Checks for correct naming conventions and usage patterns of platform [telemetry](#telemetry) events. | Medium |
| `ConfigValidation` | Verifies adherence to platform-specific configuration patterns and best practices. | Medium |
| `NablaAxiomIntegrity` | (Future) Checks for explicit documentation or implementation demonstrating compliance with [NABLA axioms](#nabla-infinity). | Critical |

---

## 3. Platform Integration & Usage

`prismatic_credo` is an integral part of the Prismatic Platform's quality assurance ecosystem, ensuring code excellence and architectural consistency.

-   **[Prismatic API (`/api`)]**: Code quality reports, violation summaries, and trends can be exposed via the `prismatic_api`, enabling programmatic access for quality dashboards or developer tools.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers modules on Elixir best practices, secure coding, architectural patterns, and advanced quality assurance techniques, using `prismatic_credo` as a practical example.
-   **[Prismatic IDE (`/ide`)]**: Integrates real-time Credo feedback directly into the developer's environment, providing immediate alerts on code quality issues and guiding adherence to platform standards.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment can be used for benchmarking the performance of custom Credo checks, testing complex rule sets against large codebases, and validating the effectiveness of new quality gates.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_credo` relies on `prismatic_core` for foundational definitions, shared utilities, and core pattern definitions (e.g., trait specifications).
-   **[Prismatic Tooling (`prismatic_tooling`)]**: Serves as a key component within the broader platform tooling ecosystem, providing essential static analysis capabilities for developers and automated systems.
-   **[Prismatic Audit (`prismatic_audit`)]**: All code quality assessment results (pass/fail, critical violations) can be logged by `prismatic_audit`, providing a verifiable record of code changes and their compliance status.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that AI-generated code adheres to critical safety and alignment standards, detecting potential code patterns that could introduce ethical risks or misaligned behaviors.
-   **[App AI Safety (`app_ai_safety`)]**: Identifies code patterns that could introduce safety vulnerabilities, contributing to the proactive prevention of AI system failures or unintended actions.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides transparency into code quality decisions and ensures that AI-generated code is auditable and understandable.
-   **[AIAD Standard](#aiad-ai-assisted-development)**: `prismatic_credo` is a direct enforcer of the AIAD standard's quality requirements, acting as a crucial gatekeeper for AI-generated code.

### 3.1 Quick Start

#### Installation

Add to your `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_credo, in_umbrella: true}
  ]
end
```elixir

#### Usage

```bash
# Run all Credo checks including custom ones across the entire project
mix credo --strict

# Run only Prismatic-specific checks (those tagged with :prismatic)
mix credo --checks-with-tag prismatic

# Run with JSON output for CI/CD pipeline integration
mix credo --strict --format json > credo_report.json
```text

---

## 4. Key Modules

-   `PrismaticCredo.Check.StorageTraitUsage`: Ensures correct implementation and usage of `PrismaticStorage.Trait` behaviors.
-   `PrismaticCredo.Check.AgentBehaviour`: Validates the structure and API adherence of `PrismaticAgents.Behaviour` implementations.
-   `PrismaticCredo.Check.TelemetryEvents`: Enforces consistent naming and metadata usage for platform telemetry events.
-   `PrismaticCredo.Check.ConfigValidation`: Checks for adherence to platform-specific configuration patterns and best practices.
-   `PrismaticCredo.Check.NablaAxiomIntegrity`: (Future) Verifies explicit documentation or implementation demonstrating compliance with [NABLA axioms](#nabla-infinity).

---

## 5. Configuration

Custom Credo checks are configured within the project's `.credo.exs` file:

```elixir
# .credo.exs
%{
  configs: [
    %{
      name: "default",
      checks: [
        # Built-in Credo checks (as needed)
        # {Credo.Check.Readability.MaxLineLength, priority: :low, max_length: 120},

        # Custom Prismatic-specific checks
        {PrismaticCredo.Check.StorageTraitUsage, []},
        {PrismaticCredo.Check.AgentBehaviour, []},
        {PrismaticCredo.Check.TelemetryEvents, []},
        {PrismaticCredo.Check.ConfigValidation, []}
      ]
    }
  ]
}
```elixir

### Adding Custom Checks

Developers can extend `prismatic_credo` by implementing new custom checks conforming to the `Credo.Check` behavior:

```elixir
defmodule PrismaticCredo.Check.NewCustomCheck do
  use Credo.Check,
    base_priority: :high,
    category: :warning,
    tags: [:prismatic, :architecture] # Tag with :prismatic for easy filtering

  @impl true
  def run(%SourceFile{} = source_file, params) do
    # Implement custom logic to analyze source_file and return issues
    # Example: Check for specific module patterns, function calls, etc.
    [] # Return list of issues or empty list
  end
end
```text

---

## 6. Testing

### 6.1 Running Tests

```bash
cd apps/prismatic_credo
mix test                    # Run all tests
```

### 6.2 AIAD Integration

`prismatic_credo` is a crucial component within the AIAD (AI-Assisted Development) ecosystem, ensuring the quality of both human- and AI-generated code.

#### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **quality-gate-guardian** | Enforces quality gates based on Credo checks. | Strategic |
| **code-review-specialist** | Automates aspects of code review using Credo insights. | Tactical |

#### Related Commands

| Command | Purpose |
|---------|---------|
| `/review` | Initiates automated code review using `prismatic_credo`. |
| `/quality-enforce` | Triggers quality debt elimination workflows based on Credo findings. |

#### Doctrine Compliance

-   **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement across the codebase.
-   **Quality Gate Protocol** - All code must pass `prismatic_credo` checks before integration.

---

## 7. References

-   [Credo Static Analysis - Official Documentation](https://hexdocs.pm/credo/Credo.html)
-   [Static Program Analysis - Wikipedia](https://en.wikipedia.org/wiki/Static_program_analysis)
-   [Architectural Governance - Enterprise Architecture Body of Knowledge](https://eabook.org/archgov) (conceptual link)
-   [AI-Assisted Development - Microsoft Research](https://www.microsoft.com/en-us/research/project/ai-assisted-development/) (conceptual link)
-   **[Back to Apps Overview](../README.md)**

---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout

## Related Applications


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Credo.Check.Design.ModuleNaming`
- `Credo.Check.Design.OptimizedModuleNaming`
- `Credo.Check.Performance.OptimizedAstCache`
- `Credo.Check.Performance.UnifiedNmndRunner`
- `Credo.Check.Prismatic.AgentBehaviourCompliance`
- `Credo.Check.Prismatic.LiveViewComponentPatterns`
- `Credo.Check.Prismatic.MCPToolUsage`
- `Credo.Check.Prismatic.OSINTConfidenceScore`
- `Credo.Check.Prismatic.StorageAdapterUsage`
- `Credo.Check.Prismatic.TelemetryImplementation`
- `Credo.Check.Regression.AnsiContamination`
- `Credo.Check.Regression.CircularDependency`
- `Credo.Check.Regression.ConsecutiveBlankLines`
- `Credo.Check.Regression.DangerousRegexDelimiter`
- `Credo.Check.Regression.DateTimeTruncateMissing`
- `Credo.Check.Regression.EmptyModuleFile`
- `Credo.Check.Regression.EnumUnusedReturn`
- `Credo.Check.Regression.EtsWithoutNamedTable`
- `Credo.Check.Regression.ForbiddenAbsoluteUrls`
- `Credo.Check.Regression.ForbiddenPlaceholderComment`
- `Credo.Check.Regression.ForbiddenStubRaise`
- `Credo.Check.Regression.GenServerCallWithoutTimeout`
- `Credo.Check.Regression.GenServerWithoutImpl`
- `Credo.Check.Regression.HardcodedCiValues`
- `Credo.Check.Regression.HardcodedSecrets`
- `Credo.Check.Regression.HeexCssCustomProperties`
- `Credo.Check.Regression.IgnoredReturnValue`
- `Credo.Check.Regression.IoInspectInProduction`
- `Credo.Check.Regression.JavascriptRegexFlags`
- `Credo.Check.Regression.LargeFunction`
- `Credo.Check.Regression.MergeConflictMarkers`
- `Credo.Check.Regression.MissingErrorHandling`
- `Credo.Check.Regression.MissingLoggerRequire`
- `Credo.Check.Regression.MissingModuledoc`
- `Credo.Check.Regression.MissingSpec`
- `Credo.Check.Regression.OperatorSpacing`
- `Credo.Check.Regression.PathWildcardInLib`
- `Credo.Check.Regression.PidInGenServerState`
- `Credo.Check.Regression.ProcessSleepInLib`
- `Credo.Check.Regression.SpawnWithoutLink`
- `Credo.Check.Regression.StringToAtomMemoryLeak`
- `Credo.Check.Regression.SuggestUnusedVariablePrefix`
- `Credo.Check.Regression.TaskAsyncWithoutAwait`
- `Credo.Check.Regression.TestFileNaming`
- `Credo.Check.Regression.TodoWithoutTicket`
- `Credo.Check.Regression.UndefinedModuleReference`
- `Credo.Check.Regression.UnreachableCode`
- `Credo.Check.Regression.UnsafeFunctionReferences`
- `Credo.Check.Regression.UnsafeMapAccess`
- `Credo.Check.Regression.UnusedAlias`
- `Credo.Check.Regression.UnusedPipe`
- `Credo.Check.Regression.WithClauseWithoutElse`
- `Credo.Check.Security.NoVerifyProhibition`
- `Credo.Check.Security.QualityBypassInCode`
- `Credo.Check.Security.SkipQualityGatesProhibition`
- `Credo.Check.Warning.EnumRandomInProduction`
- `Credo.Check.Warning.HardcodedLocalhost`
- `Credo.Check.Warning.IoPutsInProduction`
- `Credo.Check.Warning.OptimizedEnumRandomInProduction`
- `Credo.Check.Warning.OptimizedIoPutsInProduction`
- `Credo.Check.Warning.OptimizedRandInProduction`
- `Credo.Check.Warning.RandInProduction`
- `Prismatic.Credo.Check.Quality.MissingSpec`
- `PrismaticCredo`
- `PrismaticCredo.Application`
<!-- /RDME:MODULE-INDEX -->
