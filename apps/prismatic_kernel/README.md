# Prismatic Kernel (`prismatic_kernel`) — Autonomní samoléčení a správa zdraví systému

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-autonomic%20computing-blue.svg)]()

## 🇨🇿 Manažerské shrnutí

`prismatic_kernel` je autonomní, samoléčící se jádro Prismatic Platformy — operuje podle principů **autonomic computing** (samokonfigurace, samoléčení, samooptimalizace, sebeobrana) a poskytuje nízkoúrovňové platformové primitivy: process management, supervizní stromy, registry procesů, bootstrap sekvenci a graceful shutdown.

**Šest diagnostických os zdraví:**

1. **Build** — kompilační warnings, errors, mix compile health.
2. **Test** — coverage, failing testy, regrese.
3. **Dependency** — outdated, security advisories, version drift.
4. **Performance** — benchmarky, latence, paměťové leaky.
5. **Code Quality** — Credo, Dialyzer, statická analýza přes `prismatic_credo`.
6. **Security** — SEAL pillar (hardcoded secrets, SQL injection, code eval).

**Tři operační režimy (human-in-the-loop kontrola):**

- **AUTO** — autonomní detekce a aplikace fixů bez zásahu.
- **ASSIST** (default) — detekce + návrh fixu, čeká na lidské schválení.
- **DRIVE** — uživatelem řízené, nabízí varianty s plnou transparencí.

**Klíčové komponenty:**

- **Decision Engine** — analyzuje výsledky diagnostik a volí remediation strategii dle režimu.
- **FixGenerator + CodeModifier** — automated program repair s pre-checks a post-verification.
- **Verification Pipeline** — re-test, re-build, validace správnosti opravy.
- **SafetyController** — rollback pointy pro bezpečné vrácení změn.
- **ADR Manager** — automatické generování Architecture Decision Records pro každou samomodifikaci, transparentní auditovatelný záznam evoluce systému.

**Integrace:** loguje do `prismatic_audit` (immutable trail), reportuje přes `prismatic_api` na dashboard, využívá `prismatic_credo` pro kvalitu a `prismatic_algorithms` pro analytiku. Boot timeout 30s, shutdown 10s, mix tasky `mix kernel.diagnose`, `mix kernel.heal`, `mix kernel.mode auto|assist|drive`, `mix kernel.rollback OPERATION_ID`.

**Stav:** production.

---

## Original English content

## Abstract

`prismatic_kernel` serves as the autonomous, self-healing core component of the Prismatic Platform, embodying principles of autonomic computing for robust system health management. It continuously monitors diverse aspects of system health (build, test, dependency, performance, code quality, security) through a comprehensive diagnostic suite. Leveraging an intelligent decision-making engine, it detects issues and can automatically generate, apply, and verify fixes (including safe code modifications) based on configurable operational modes (AUTO, ASSIST, DRIVE). This module is crucial for maintaining the resilience, reliability, and continuous evolution of complex, mission-critical AI systems through proactive, adaptive, and auditable system management.

---

## 1. Theoretical Foundation

### 1.1 Problem Statement

Managing the complexity and ensuring the continuous reliability of large-scale, distributed AI systems is a formidable challenge. Manual monitoring and intervention are often reactive, slow, and prone to human error. `prismatic_kernel` addresses these by integrating advanced theories from autonomic computing, control theory, and automated software engineering:

-   **Self-Healing Systems & Autonomic Computing:** At its philosophical core, `prismatic_kernel` embodies the "self-healing" characteristic of autonomic computing, alongside self-configuration, self-optimization, and self-protection. Autonomic systems are designed to manage themselves dynamically in accordance with high-level objectives, significantly reducing human intervention and improving resilience against failures.
-   **Control Theory & Feedback Loops:** The module operates based on fundamental principles of control theory. It establishes continuous feedback loops, where system diagnostics serve as sensor inputs, the Decision Engine acts as a controller, and automated fixes are the actuators. This dynamic system continuously monitors actual health against desired health parameters, applying corrective actions to maintain optimal operational states.
-   **Automated Software Engineering & Program Repair:** The "FixGenerator" and "CodeModifier" components integrate with advanced concepts from automated software engineering, particularly in the domain of automated program repair. This involves techniques for generating plausible patches, applying them safely, and verifying their correctness without human intervention, representing a significant step towards self-adaptive systems.
-   **Architecture Decision Records (ADR) & Architectural Governance:** The system incorporates the theoretical importance of Architecture Decision Records (ADR) for documenting key architectural choices, their rationale, and consequences. By automating ADR generation for self-modifying operations, the kernel ensures that system evolution is transparent, auditable, and aligned with architectural governance, preventing unintended architectural drift.
-   **Operational Modes (AUTO, ASSIST, DRIVE):** The configurable operational modes (AUTO, ASSIST, DRIVE) reflect different levels of human-in-the-loop control in AI systems. This balances the efficiency of full automation with the need for human oversight and strategic decision-making in highly critical or uncertain scenarios, aligning with principles of safe AI deployment.
-   **AI for System Management:** `prismatic_kernel` is a prime example of AI-driven system management, where AI capabilities are leveraged not just for application logic but for managing the very infrastructure and code it runs on. This extends AI's role to diagnostics, intelligent decision-making about system health, and even autonomous self-modification.

---

## 2. Architecture & Design

`prismatic_kernel` operates as an autonomous, self-healing orchestrator, continuously ensuring the health and resilience of the entire Prismatic Platform through intelligent diagnostics and adaptive remediation.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Prismatic Platform Ecosystem
        A[All Umbrella Apps (Codebase)] --> B{Health Monitoring};
        C[CI/CD Pipelines] --> B;
        D[Platform Services (e.g., Storage, API)] --> B;
    end

    subgraph "Prismatic Kernel (prismatic_kernel)"
        B -- Collects Data From --> E[Diagnostic Checks (Build, Test, Dependency, Performance, Quality, Security)];
        E -- Feeds Into --> F[Decision Engine];
        F -- Configured By --> G[Operational Modes (AUTO, ASSIST, DRIVE)];
        F -- Triggers --> H[Fix Generator];
        H -- Applies Via --> I[Code Modifier];
        I -- Verifies Via --> J[Verification Pipeline (Test, Build Validator)];
        J -- Audits To --> K[ADR Manager];
        K -- Logs To --> L[Prismatic Audit];
        K -- Notifies --> M[Prismatic API (/api)];
        G -- Relies On --> N[Prismatic Core (Utilities)];
    end

    subgraph Prismatic Platform Services
        L -- Stores Audit Trails In --> O[Prismatic Storage];
        M -- Reports To --> P[Prismatic Web (Dashboard)];
        F -- Guided By --> Q[Prismatic AI Alignment Core];
        F -- Monitored By --> R[App AI Safety];
        F -- Traced By --> S[App AI Transparency];
        E -- Uses --> T[Prismatic Credo (Code Quality)];
        E -- Uses --> U[Prismatic Algorithms (Analytics)];
        I -- Modifies --> A;
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style P fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style Q fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style T fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style U fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```

### 2.2 Key Features

-   **Comprehensive Health Monitoring**: Continuously monitors 6 critical aspects of system health: Build, Test, Dependency, Performance, Code Quality, and Security.
-   **Intelligent Decision Engine**: Analyzes diagnostic results and applies a configurable decision matrix to determine optimal remediation strategies based on identified issues and operational mode.
-   **Configurable Operational Modes**: Supports three modes:
    -   **AUTO**: Autonomous detection and application of fixes without human intervention.
    -   **ASSIST (Default)**: Detects issues, generates fix proposals, and requires human approval for application.
    -   **DRIVE**: User-guided operation with multiple fix options, offering maximum control and transparency.
-   **Automated Program Repair**: Includes a "FixGenerator" for plausible fix generation and a "CodeModifier" for safely applying code changes, leveraging automated software engineering principles.
-   **Verification Pipeline**: Ensures the correctness and safety of applied fixes through automated tests, build validations, and pre-application checks.
-   **Rollback Functionality**: Maintains comprehensive rollback points for all operations, enabling safe reversion of changes if unintended consequences occur.
-   **Architecture Decision Record (ADR) Manager**: Automatically generates and tracks ADRs for significant automated changes, maintaining a transparent record of architectural evolution.
-   **Real-time Telemetry & Updates**: Emits comprehensive telemetry events and broadcasts health status updates via Phoenix PubSub for real-time observability.

---

## 3. Platform Integration & Usage

`prismatic_kernel` is the autonomous health management core for the Prismatic Platform, providing self-healing capabilities across the entire AIAD ecosystem.

-   **[Prismatic API (`/api`)]**: Kernel status, health reports, diagnostic findings, and operational commands (e.g., to change mode, initiate healing) are exposed via the `prismatic_api`, enabling programmatic control and integration with external monitoring systems.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers advanced modules on autonomic computing, self-healing systems, automated software engineering, and AI for operations, using `prismatic_kernel` for practical demonstrations and case studies.
-   **[Prismatic IDE (`/ide`)]**: Provides tools for developers to interact with the kernel in DRIVE mode, enabling the development of new diagnostics, fix strategies, and integration with automated program repair.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for simulating system failures, stress-testing self-healing mechanisms, and benchmarking recovery times under various fault injection scenarios.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_kernel` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Audit (`prismatic_audit`)]**: All kernel operations, diagnostic results, applied fixes, and rollbacks are meticulously logged by `prismatic_audit`, providing a comprehensive and immutable audit trail for forensic analysis and compliance.
-   **[Prismatic Credo (`prismatic_credo`)]**: Directly integrated for code quality health checks, providing essential static analysis results that inform the kernel's Decision Engine and Fix Generator.
-   **[Prismatic Algorithms (`prismatic_algorithms`)]**: Utilizes a range of analytical algorithms from `prismatic_algorithms` for data analysis in diagnostics, pattern detection in performance monitoring, and decision-making logic.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that autonomous operations of the kernel adhere to ethical and safety guidelines, monitoring its decisions and changes to prevent unintended consequences or misaligned system modifications.
-   **[App AI Safety (`app_ai_safety`)]**: Monitors kernel actions for safety-critical impacts, especially concerning automated code changes or system reconfigurations, ensuring that self-healing does not introduce new vulnerabilities.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides comprehensive audit trails for all kernel decisions and automated changes, ensuring accountability and traceability in self-managing AI systems.

### 3.1 Quick Start

#### Run a Comprehensive Health Check
```elixir
# Programmatic API
{:ok, result} = PrismaticKernel.Health.Monitor.run_health_check()
IO.inspect(result, label: "System Health Check Result")

# Mix Task (CLI)
mix kernel.diagnose --save # Run all diagnostics and save results to DB
```

#### Autonomous Healing
```bash
# Set kernel to AUTO mode (autonomous detection and fixing)
mix kernel.mode auto

# Trigger a healing operation (will run in AUTO mode if configured)
mix kernel.heal # The kernel will attempt to fix detected issues autonomously
```

#### Rollback an Operation
```bash
# List available rollback points
mix kernel.rollback --list

# Rollback a specific operation using its ID
mix kernel.rollback OPERATION_ID
```

---

## 4. Key Modules

-   `PrismaticKernel.Core.Kernel`: Main orchestration GenServer, managing the overall self-healing lifecycle.
-   `PrismaticKernel.Health.Monitor`: Core health monitoring GenServer, continuously running diagnostic checks.
-   `PrismaticKernel.Health.Diagnostics`: Implementations of individual diagnostic checks (Build, Test, Dependency, Performance, Code Quality, Security).
-   `PrismaticKernel.Core.DecisionEngine`: Analyzes diagnostic results and makes intelligent decisions on appropriate fix actions based on configured operational modes.
-   `PrismaticKernel.Implementation.FixGenerator`: Generates plausible automated fixes for detected issues.
-   `PrismaticKernel.Implementation.CodeModifier`: Safely applies code changes and system configurations, with pre-checks and post-verification.
-   `PrismaticKernel.Verification.Pipeline`: Orchestrates post-fix verification (running tests, re-building) to confirm successful remediation.
-   `PrismaticKernel.Core.SafetyController`: Manages rollback points and ensures safe, auditable execution of operations.
-   `PrismaticKernel.ADR.Manager`: Manages the creation and tracking of Architecture Decision Records for automated changes.

---

## 5. References

-   [Autonomic Computing - IBM](https://www.ibm.com/ibm/autonomic/overview.html)
-   [Self-Healing Systems - IEEE Xplore](https://ieeexplore.ieee.org/document/1393649) (conceptual link)
-   [Automated Program Repair - Wikipedia](https://en.wikipedia.org/wiki/Automated_program_repair)
-   [Architecture Decision Records (ADR) - ThoughtWorks](https://www.infoq.com/articles/architecture-decision-records/)
-   **[Back to Apps Overview](../README.md)**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`bench/`](./bench/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)

### Used By

Apps that depend on this one:

- [`app_ide`](../app_ide/README.md)
- [`prismatic`](../prismatic/README.md)
- [`prismatic_mcp`](../prismatic_mcp/README.md)
- [`prismatic_web`](../prismatic_web/README.md)
- [`sparkline`](../sparkline/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Mix.Tasks.Kernel.Adr`
- `Mix.Tasks.Kernel.Diagnose`
- `Mix.Tasks.Kernel.Heal`
- `Mix.Tasks.Kernel.Mode`
- `Mix.Tasks.Kernel.Rollback`
- `Mix.Tasks.Kernel.Status`
- `Prismatic.Kernel.AiPlatform`
- `Prismatic.Kernel.AiPlatform.AgentDeployer`
- `Prismatic.Kernel.AiPlatform.BlackboardSync`
- `Prismatic.Kernel.AiPlatform.LlmOptimizer`
- `Prismatic.Kernel.AiPlatform.PromptGenerator`
- `Prismatic.Kernel.AiPlatform.SocietyCoordinator`
- `Prismatic.Kernel.EventStore`
- `PrismaticKernel`
- `PrismaticKernel.ADR.Manager`
- `PrismaticKernel.Application`
- `PrismaticKernel.Core.DecisionEngine`
- `PrismaticKernel.Core.Kernel`
- `PrismaticKernel.Core.ModeManager`
- `PrismaticKernel.Core.SafetyController`
- `PrismaticKernel.Health.Diagnostics`
- `PrismaticKernel.Health.Monitor`
- `PrismaticKernel.Implementation.CodeModifier`
- `PrismaticKernel.Implementation.FixGenerator`
- `PrismaticKernel.MCPSafe`
- `PrismaticKernel.Operations.Manager`
- `PrismaticKernel.ProductConfig`
- `PrismaticKernel.ProductGate`
- `PrismaticKernel.Schemas.DiagnosticResult`
- `PrismaticKernel.Schemas.KernelOperation`
- `PrismaticKernel.Schemas.RollbackPoint`
- `PrismaticKernel.Verification.TestValidator`
<!-- /RDME:MODULE-INDEX -->
