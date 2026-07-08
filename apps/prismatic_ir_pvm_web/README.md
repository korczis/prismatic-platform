# Prismatic IR/PVM Web (`prismatic_ir_pvm_web`) — Vizualizace a ladění workflow

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-beta-yellow.svg)]()
[![Domain](https://img.shields.io/badge/Domain-workflow%20visualization-blue.svg)]()

## 🇨🇿 Manažerské shrnutí

`prismatic_ir_pvm_web` je dedikované webové rozhraní pro systémy Prismatic Intermediate Representation (IR) a Process Virtual Machine (PVM). Slouží jako vizuální velín pro AI workflow — překlenuje propast mezi abstraktní logikou procesů a transparentním provozním pochopením, takže člověk může AI-driven automatizaci verifikovat, ladit a řídit.

**Co modul přináší:**

- **Interaktivní vizualizace IR workflow** — grafické zobrazení uzlů, hran a logiky zkompilované Intermediate Representation, srozumitelné i pro neprogramátorské stakeholdery (analytiky, audit).
- **Real-time monitoring PVM exekuce** — dashboardy s živými metrikami, traces a logy průběhu vykonávání bytecode na Process Virtual Machine.
- **Pokročilý PVM debugger** — krokování (step-through) s úplnou inspekcí stavu (PVM stack, registry, paměť, MCP kontext), breakpointy a forenzním dohledáním chybové větve AI rozhodnutí.
- **MCP context inspection** — náhled a správa Model-Context Protocol kontextů u běžících workflow, klíčové pro pochopení LLM interakcí.

**Architektura:** postaveno na Phoenix LiveView pro real-time UI s okamžitou zpětnou vazbou, integrované přes `prismatic_api` na backend `prismatic_ir_pvm`. Dodržuje principy Human-Computer Interaction pro komplexní výpočetní systémy a Explainable AI (XAI) — průhlednost AI-generovaných nebo AI-prováděných workflow je předpokladem důvěry, human-in-the-loop validace a auditovatelnosti. Všechny uživatelské akce prochází `prismatic_audit`, kontrola přístupu přes `prismatic_auth` (RBAC).

**Stav:** beta, mountované na `/ir-pvm` v hlavní webové aplikaci platformy.

---

## Original English content

## Abstract

`prismatic_ir_pvm_web` serves as the dedicated web-based interface for the Prismatic Intermediate Representation (IR) and Process Virtual Machine (PVM) systems. It provides crucial human oversight capabilities through interactive visualization of IR workflows, real-time monitoring of PVM execution, and advanced debugging functionalities including step-through execution and comprehensive state inspection. This module is essential for bridging the gap between abstract workflow logic and transparent operational understanding, thereby enhancing human verification, development, and control over complex, AI-driven automation processes, fostering trust and accountability in autonomous systems.

---

## 1. Theoretical Foundation

### 1.1 Problem Statement

AI-driven workflow automation, while powerful, often operates as a "black box," making it challenging for human operators to understand, verify, and debug complex processes. Lack of transparency and control can lead to distrust, errors, and difficulties in compliance. `prismatic_ir_pvm_web` addresses these by integrating principles from human-computer interaction, program visualization, and explainable AI:

-   **Human-Computer Interaction (HCI) for Complex Systems:** The design prioritizes principles of HCI for complex computational systems. It focuses on reducing cognitive load, providing clear visual metaphors for workflow logic, and enabling intuitive interactive controls for navigation and state inspection. This allows intelligence analysts and developers to quickly grasp the operational flow and identify anomalies.
-   **Interactive Program Visualization & Debugging:** Leverages theories of program visualization to graphically represent the Intermediate Representation (IR) and the dynamic execution of PVM bytecode. This visual approach enhances understanding of control flow, data transformations, and state changes, significantly aiding in fault diagnosis and verification compared to inspecting raw code or logs.
-   **Workflow Orchestration & Visual Programming:** Positions the web interface as a critical tool for workflow orchestration, where visual representations of workflows facilitate understanding, modification, and verification by a broader audience, including non-technical stakeholders. It acts as a visual programming environment for observing and manipulating AI-driven processes.
-   **Explainable AI (XAI) for Workflow Automation:** Serves as a key component for Explainable AI (XAI) in AI-driven workflow automation. By providing transparency into *how* AI-generated or AI-executed workflows operate, it enhances trust, enables human-in-the-loop validation, and supports debugging of complex autonomous behaviors.
-   **Real-time Web Applications (Phoenix LiveView):** Built on [Phoenix LiveView](#liveview), `prismatic_ir_pvm_web` delivers rich, interactive, and real-time user experiences. This architecture enables immediate feedback on workflow execution, dynamic updates to state, and seamless step-through debugging, ensuring that the UI reflects the true operational state of the PVM.

---

## 2. Architecture & Design

`prismatic_ir_pvm_web` is the dedicated graphical interface for the IR/PVM system, providing visual tools for understanding, monitoring, and debugging AI-driven workflows.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Human Operator
        A[Web Browser] --> B{Phoenix LiveView Client};
    end

    subgraph "Prismatic IR/PVM Web (prismatic_ir_pvm_web)"
        B -- Renders UI & Handles Interaction --> C[LiveView Controllers & Components];
        C -- Requests/Displays --> D[Workflow Visualization Engine];
        C -- Requests/Displays --> E[PVM Execution Monitor];
        C -- Requests/Displays --> F[PVM Debugger];
        C -- Communicates With --> G[Prismatic IR/PVM (Backend Services)];
    end

    subgraph Prismatic Platform Backend Services
        G -- Provides --> H[IR Generation & Management];
        G -- Provides --> I[PVM Compilation & Execution];
        G -- Provides --> J[Workflow State & History];
        J -- Stored In --> K[Prismatic Storage];
        K -- Audited By --> L[Prismatic Audit];
        G -- Guided By --> M[Prismatic AI Alignment Core];
        G -- Checked By --> N[App AI Safety];
        G -- Monitored By --> O[App AI Transparency];
        C -- Utilizes --> P[Prismatic Web (Shared UI/Auth)];
        G -- Exposed Via --> Q[Prismatic API (/api)];
        C -- Relies On --> R[Prismatic Core (Utilities)];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style C fill:#fff,stroke:#333,stroke-width:2px
    style D fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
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
```

### 2.2 Key Features

-   **IR Workflow Visualization**: Interactive graph display of compiled Intermediate Representation (IR) workflows, allowing users to visually understand the logic and flow of AI-driven processes.
-   **PVM Execution Monitoring**: Real-time dashboards displaying metrics, traces, and logs of Process Virtual Machine (PVM) execution, providing immediate feedback on workflow performance and status.
-   **Advanced PVM Debugging**: Step-through execution with comprehensive state inspection (PVM stack, registers, memory, context), enabling granular fault diagnosis and verification of AI-driven logic.
-   **Interactive Graph Navigation**: Intuitive exploration of IR nodes and edges, with filtering and search capabilities for complex workflows.
-   **Workflow Creation/Modification Interface**: (Future) Tools for visually building, editing, and deploying IR workflows, enhancing accessibility for non-developers.
-   **Context Inspection**: View and manage the Model-Context Protocol (MCP) context associated with running workflows, crucial for understanding LLM interactions.

---

## 3. Platform Integration & Usage

`prismatic_ir_pvm_web` is a critical component for human oversight, verification, and development of AI-driven automation within the Prismatic Platform, ensuring transparency and control over complex workflows.

-   **[Prismatic API (`/api`)]**: The web application communicates extensively with the `prismatic_api` to fetch workflow definitions, execution status, logs, and to send commands for workflow management (start, pause, debug).
-   **[Prismatic Academy (`/academy`)]**: The Academy offers specialized modules on workflow visualization, debugging techniques for AI systems, and UI/UX design for complex computational tools, using `prismatic_ir_pvm_web` as a key learning tool.
-   **[Prismatic IDE (`/ide`)]**: Provides a visual companion to text-based IR/PVM development in the IDE, offering an interactive debugging environment and enhancing the development experience for AI-driven workflows.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is utilized for visualizing simulated workflow executions, stress-testing the PVM under various conditions, and benchmarking UI responsiveness with large-scale workflow data.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_ir_pvm_web` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic IR/PVM (`prismatic_ir_pvm`)]**: This module serves as the primary backend, providing all core IR generation, PVM compilation, and execution services, which the web interface consumes and controls.
-   **[Prismatic Web (`prismatic_web`)]**: Leveraging `prismatic_web` for shared UI components, design systems (e.g., TailwindCSS/Flowbite), authentication, and overall brand consistency within the platform's web ecosystem.
-   **[Prismatic Auth (`prismatic_auth`)]**: Essential for user authentication and enforcing role-based access control (RBAC) to sensitive workflow debugging functionalities and execution controls.
-   **[Prismatic Audit (`prismatic_audit`)]**: All user interactions, debugging activities, and workflow management actions performed through the web interface are meticulously logged by `prismatic_audit`, providing a comprehensive audit trail for compliance and security oversight.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures transparent and ethical workflow execution by visually highlighting potential alignment issues, and providing tools for human-in-the-loop verification of AI decisions.
-   **[App AI Safety (`app_ai_safety`)]**: Monitors user interactions and workflow execution within the web interface for safety-critical operations, providing immediate alerts or intervention options for potential risks.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides comprehensive audit trails for all workflow visualization and debugging actions, enhancing accountability and traceability in AI-driven automation.

### 3.1 Quick Start

#### Access the Interface

Navigate to the `/ir-pvm` route within the main Prismatic web application.

#### Features Overview

1.  **Load IR**: Upload or paste IR JSON (or generate from natural language via `prismatic_ir_pvm`).
2.  **Visualize**: See the graphical representation of the workflow (nodes, edges, logic).
3.  **Execute**: Run the workflow on the PVM with real-time progress updates.
4.  **Debug**: Step through execution, setting breakpoints and inspecting state changes.
5.  **Inspect**: View PVM stack, registers, memory, and associated context at each step.

---

## 4. Key Modules

-   `PrismaticIrPvmWeb.IrPvmLive`: The main [Phoenix LiveView](#liveview) module orchestrating the web interface, state, and real-time updates.
-   `PrismaticIrPvmWeb.GraphComponent`: LiveView component for interactive visualization of IR graphs (e.g., using Graphviz or a custom D3.js integration).
-   `PrismaticIrPvmWeb.DebuggerComponent`: LiveView component providing step-through execution controls, state inspection panels, and breakpoint management.
-   `PrismaticIrPvmWeb.MonitorComponent`: LiveView component for displaying real-time execution metrics, logs, and traces from the PVM.
-   `PrismaticIrPvmWeb.Router`: Defines the URL routes for accessing the IR/PVM web interface (e.g., `/ir-pvm`, `/ir-pvm/debug/:id`).

---

## 5. References

-   [Interactive Program Visualization - Wikipedia](https://en.wikipedia.org/wiki/Program_visualization)
-   [Phoenix LiveView Documentation](https://hexdocs.pm/phoenix_live_view/)
-   [Human-Computer Interaction (HCI) - Wikipedia](https://en.wikipedia.org/wiki/Human%E2%80%93computer_interaction)
-   [Explainable AI (XAI) - IBM](https://www.ibm.com/watson/explainable-ai) (conceptual link)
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

- [`prismatic`](../prismatic/README.md)
- [`prismatic_ir_pvm`](../prismatic_ir_pvm/README.md)

### Sibling Apps — IR/PVM Compilation

- [`prismatic_ir_pvm`](../prismatic_ir_pvm/README.md)
- `prismatic_ir_pvm_web` _(this app)_


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticIrPvmWeb.Application`
- `PrismaticIrPvmWebWeb`
- `PrismaticIrPvmWebWeb.CoreComponents`
- `PrismaticIrPvmWebWeb.Endpoint`
- `PrismaticIrPvmWebWeb.ErrorHTML`
- `PrismaticIrPvmWebWeb.ExecutionLive.Index`
- `PrismaticIrPvmWebWeb.ExecutionLive.Show`
- `PrismaticIrPvmWebWeb.Gettext`
- `PrismaticIrPvmWebWeb.PageController`
- `PrismaticIrPvmWebWeb.Presence`
- `PrismaticIrPvmWebWeb.Router`
- `PrismaticIrPvmWebWeb.Telemetry`
- `PrismaticIrPvmWebWeb.WorkflowLive.Edit`
- `PrismaticIrPvmWebWeb.WorkflowLive.GraphComponent`
- `PrismaticIrPvmWebWeb.WorkflowLive.Index`
- `PrismaticIrPvmWebWeb.WorkflowLive.New`
- `PrismaticIrPvmWebWeb.WorkflowLive.Show`
<!-- /RDME:MODULE-INDEX -->
