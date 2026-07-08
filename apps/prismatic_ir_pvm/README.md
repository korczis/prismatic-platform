# Prismatic IR/PVM (`prismatic_ir_pvm`) — Intermediate Representation a Process Virtual Machine

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-workflow%20automation-blue.svg)]()

## 🇨🇿 Manažerské shrnutí

`prismatic_ir_pvm` je revoluční workflow engine Prismatic Platformy, který překlenuje propast mezi lidským záměrem (přirozený jazyk) a strojovou exekucí komplexních dynamických procesů. Tvoří jádro AI-driven automatizace — od popisu úkolu v češtině/angličtině po deterministicky verifikovatelný běh bytecode.

**Pětistupňová kompilační pipeline:**

1. **HIR (High-level IR)** — záměr workflow + strategie (cíl, vstupy, výstupy).
2. **MIR (Mid-level IR)** — fáze + operace s cost odhady.
3. **LIR (Low-level IR)** — DAG s uzly, hranami a graf závislostí.
4. **PVM bytecode** — instrukce stack-based virtuálního stroje (`READ`, `WRITE`, `CALL`, `BRANCH`, `LOOP`, `PARALLEL`, `JOIN`, `CHECKPOINT`, `RETURN`).
5. **Runtime execution** — robustní state management, checkpointing, fair scheduling, circuit breakers, audit trail.

**Klíčové schopnosti:**

- **Natural Language → IR** přes LLM providery (Anthropic Claude, OpenAI GPT-4, Ollama, LM Studio, vlastní endpoint) s rate limitingem a Model-Context Protocol (MCP) integrací.
- **Validace + linting IR** v pěti vrstvách: strukturální, artifact konzistence, acyklicita, constraints, type safety.
- **Darwinizace** — evoluční optimalizace workflow (populace 20, mutace 15 %, crossover 30 %, fitness funkce přes čas/přesnost/cenu).
- **Mycelium koordinace** pro multi-agent propagaci výsledků napříč sítí.
- **Formální verifikace** přes hooky do `prismatic_lean4`, logické vyhodnocení přes `prismatic_logic_prolog`.

**Stav:** production. 170 modulů, ~78 147 LOC, 109 testovacích souborů. Public API přes `PrismaticIrPvm.Workflows.create_and_execute/2` umí celý cyklus generate→compile→execute jedním voláním.

---

## Original English content

## Abstract

`prismatic_ir_pvm` is a revolutionary workflow engine within the Prismatic Platform, designed to bridge the gap between human intent and machine execution for complex, dynamic processes. It features an advanced architecture capable of converting natural language descriptions into structured Intermediate Representation (IR), compiling this IR into optimized bytecode for a custom Process Virtual Machine (PVM), and executing these workflows with robust state management and LLM integration. Positioned at the forefront of AI-driven automation, `prismatic_ir_pvm` enables the platform to autonomously generate, verify, and execute multi-step tasks, critical for dynamic intelligence operations, agent orchestration, and ensuring computational semantics reflect original human intent.

---

## 1. Theoretical Foundation

### 1.1 Problem Statement

Automating complex, multi-step workflows in dynamic environments—especially those involving human-AI collaboration—presents significant challenges. Traditional scripting often lacks flexibility and robustness, while direct AI control can be opaque and hard to verify. `prismatic_ir_pvm` addresses these by integrating principles from compiler theory, virtual machine design, and natural language processing:

-   **Intermediate Representation (IR) in Compilers & Workflows:** At its core, `prismatic_ir_pvm` leverages the concept of an Intermediate Representation (IR) – an abstract, structured representation of a program or workflow that sits between the source (natural language) and the target (PVM bytecode). IRs are crucial for optimization, portability, and analysis, allowing complex workflows to be formally defined, validated, and transformed before execution.
-   **Process Virtual Machines (PVMs) & Runtime Environments:** The Process Virtual Machine (PVM) is a custom, stack-based virtual machine specifically designed for executing workflow bytecode. This specialized VM provides a secure, isolated, and deterministic runtime environment for workflows, abstracting away underlying system complexities. Its design enables robust state management, checkpointing, and error recovery, essential for long-running, mission-critical operations.
-   **Natural Language to Code/Workflow Generation:** Addresses the profound challenge of translating high-level, often ambiguous, natural language descriptions of tasks into precise, executable code or structured workflows. It employs sophisticated [Large Language Models (LLMs)](#llm-large-language-model) and [Natural Language Processing (NLP)](#natural-language-processing-nlp) techniques (from [prismatic_3nl](#prismatic_3nl)) for semantic parsing and IR generation, effectively bridging the human-machine communication divide.
-   **Computational Semantics & Workflow Verification:** Ensures that the executed workflow accurately and reliably reflects the original natural language intent. This involves applying principles of computational semantics to the IR and PVM bytecode, enabling potential formal verification of workflow correctness and adherence to safety or alignment protocols.
-   **Model-Context Protocol (MCP) & Context Management:** Deep integration with the [Model-Context Protocol (MCP)](#mcp-model-context-protocol) facilitates advanced context management for LLM-driven IR generation. This allows the system to maintain coherence and state across iterative refinement cycles of workflow definition and execution, crucial for complex, interactive automation.
-   **AI-Driven Automation & Human-in-the-Loop:** `prismatic_ir_pvm` enables highly autonomous, AI-driven automation while providing clear interfaces for human oversight and intervention. This hybrid approach allows AI to rapidly generate and execute workflows, with human intelligence providing validation and strategic guidance where necessary.

---

## 2. Architecture & Design

`prismatic_ir_pvm` provides a complete end-to-end solution for AI-driven workflow automation, from natural language intent to secure, verifiable execution.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Human/AI Intent
        A[Natural Language Description (Human/LLM)] --> B{LLM-based IR Generator};
        C[Structured Workflow Definition (e.g., JSON)] --> D[IR Parser/Validator];
    end

    subgraph "Prismatic IR/PVM (prismatic_ir_pvm)"
        B -- Produces --> E[Intermediate Representation (IR)];
        D -- Produces --> E;
        E -- Submitted To --> F[PVM Compiler];
        F -- Generates --> G[PVM Bytecode];
        G -- Executed By --> H[PVM Executor (Runtime)];
        H -- Interacts With --> I[External Services/APIs];
        H -- Manages --> J[Workflow State & Checkpointing];
        H -- Records --> K[Execution History & Audit Trails];
    end

    subgraph Prismatic Platform Services
        B -- Leverages --> L[LLM Providers (prismatic_claude)];
        L -- Uses --> M[MCP (Model Context Protocol)];
        B -- Uses --> N[Prismatic 3NL (NLP)];
        K -- Stores In --> O[Prismatic Storage];
        K -- Audited By --> P[Prismatic Audit];
        E -- Verified By --> Q[Prismatic Lean4];
        H -- Reasoning By --> R[Prismatic Logic Prolog];
        H -- Context From --> S[Prismatic Blackboard];
        H -- Guided By --> T[Prismatic AI Alignment Core];
        H -- Monitored By --> U[App AI Safety];
        H -- Traced By --> V[App AI Transparency];
        H -- Exposes Status Via --> W[Prismatic API (/api)];
        H -- Utilizes --> X[Prismatic Core (Utilities)];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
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
    style Q fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style T fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style U fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style V fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style W fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style X fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```

### 2.2 Key Features

-   **IR (Intermediate Representation) Generation**: Converts natural language descriptions of workflows into a graph-based, structured IR (nodes, edges) suitable for formal analysis and optimization.
-   **PVM (Process Virtual Machine) Compilation**: Transforms the IR into optimized, stack-based bytecode designed for efficient and deterministic execution on the custom Process Virtual Machine.
-   **Workflow Execution Engine**: Executes compiled PVM programs with robust state management, checkpointing, error handling, and recovery mechanisms for long-running workflows.
-   **LLM Integration**: Seamlessly integrates with multiple [Large Language Models (LLMs)](#llm-large-language-model) (Anthropic Claude, OpenAI, local models) for advanced natural language understanding and IR generation from human intent.
-   **MCP (Model-Context Protocol) Support**: Leverages [MCP (Model-Context Protocol)](#mcp-model-context-protocol) for sophisticated context management during LLM interactions, ensuring coherence and state preservation in iterative workflow definition.
-   **Workflow Verification**: Supports validation of IR structure and PVM bytecode, with hooks for formal verification using [Lean4](#lean4) ([prismatic_lean4](#prismatic_lean4)) to ensure correctness and safety properties.
-   **Execution History & Audit Trails**: Maintains detailed, auditable records of all workflow executions, including state transitions, decisions made, and LLM interactions, for transparency and debugging.

---

## 3. Platform Integration & Usage

`prismatic_ir_pvm` is a core enabler for the Prismatic Platform's AI-driven automation capabilities, transforming natural language intent into verifiable, executable workflows.

-   **[Prismatic API (`/api`)]**: Workflow generation, compilation, and execution services are exposed via the `prismatic_api`, enabling programmatic access for various platform components and external automation tools.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers specialized modules on compiler design, virtual machines, natural language to code generation, and AI workflow automation, utilizing `prismatic_ir_pvm` for practical demonstrations.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to define and visualize IR, debug PVM bytecode, create custom workflow logic, and interactively generate executable processes from natural language descriptions.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for simulating complex workflow execution scenarios, stress-testing the PVM runtime under various conditions, and benchmarking the efficiency and reliability of LLM-based IR generation.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_ir_pvm` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: AI agents utilize `prismatic_ir_pvm` to execute complex, multi-step tasks derived from natural language intent, allowing them to perform sophisticated operations in a verifiable and structured manner.
-   **[Prismatic 3NL (`prismatic_3nl`)]**: Serves as the advanced natural language processing (NLP) and natural language understanding (NLU) layer, converting human language descriptions into structured inputs suitable for `prismatic_ir_pvm`'s IR generation.
-   **[Prismatic Logic Prolog (`prismatic_logic_prolog`)]**: Integrated for formal logic and reasoning components within the IR/PVM, particularly for evaluating decision nodes and ensuring logical consistency of workflows.
-   **[Prismatic Lean4 (`prismatic_lean4`)]**: Provides the theorem proving capabilities for formal verification of IR properties and PVM bytecode, ensuring mathematical correctness and safety of workflows.
-   **[Prismatic Blackboard (`prismatic_blackboard`)]**: Used for robust state management and contextual information during workflow execution, enabling complex, long-running processes to maintain coherence.
-   **[Prismatic Claude (`prismatic_claude`)]**: Integrated as a primary LLM provider for `prismatic_ir_pvm`'s IR generation, leveraging its advanced language understanding and generation capabilities.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that the generated workflows align with human intent and ethical guidelines, providing mechanisms for monitoring workflow execution for potential misalignments.
-   **[App AI Safety (`app_ai_safety`)]**: Monitors workflow execution for safety-critical operations, detecting and mitigating risks related to unintended actions or violations of safety constraints.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides comprehensive audit trails for all workflow generation and execution activities, ensuring accountability and traceability in AI-driven automation.

### 3.1 Quick Start

#### Generate IR from Natural Language
```elixir
# Generate Intermediate Representation (IR) from a natural language description
{:ok, ir_case} = PrismaticIrPvm.Workflows.generate_ir_from_description("""
Create a workflow that:
1. Fetches user data from API
2. Validates the data
3. If valid, saves to database
4. If invalid, sends error notification
5. Logs the result
""")

# View generated IR
IO.inspect(ir_case)
```

#### Compile IR to PVM Bytecode
```elixir
# Compile the generated IR into optimized bytecode for the Process Virtual Machine
{:ok, program} = PrismaticIrPvm.Workflows.compile_ir_to_pvm(ir_case)

# View compiled bytecode instructions
IO.inspect(program.instructions)
```

#### Execute PVM Program
```elixir
# Execute the compiled PVM program with an initial state
{:ok, execution} = PrismaticIrPvm.Workflows.execute_program(
  program,
  %{user_id: 123, api_url: "https://api.example.com"}
)

# Check execution status and retrieve results
IO.inspect(execution.status)  # E.g., :completed, :running, :failed
IO.inspect(execution.result)
```

#### Complete End-to-End Workflow (Generate, Compile, Execute)
```elixir
# Automatically generate, compile, and execute a workflow from natural language in one step
{:ok, result} = PrismaticIrPvm.Workflows.create_and_execute("""
Process customer order:
1. Validate order data
2. Check inventory
3. If available, create shipment
4. Send confirmation email
5. Update database
""", %{order_id: "ORD-12345"})

IO.inspect(result)
```

---

## 4. Key Modules

-   `PrismaticIrPvm.IR.Generator`: The LLM-based engine for converting natural language into structured Intermediate Representation.
-   `PrismaticIrPvm.IR.Validator`: Ensures the logical consistency and structural integrity of generated IR.
-   `PrismaticIrPvm.PVM.Compiler`: Transforms validated IR into optimized, stack-based PVM bytecode.
-   `PrismaticIrPvm.PVM.Executor`: The core runtime engine for executing PVM bytecode with robust state management.
-   `PrismaticIrPvm.LLM.Client`: Manages integration with various Large Language Model providers (Anthropic Claude, OpenAI, local models).
-   `PrismaticIrPvm.MCP.Adapter`: Facilitates advanced context management using the Model-Context Protocol during LLM interactions.
-   `PrismaticIrPvm.Workflows`: Provides high-level APIs for end-to-end workflow creation, compilation, and execution.
-   `PrismaticIrPvm.Telemetry`: Integrates with the platform's telemetry system for monitoring workflow execution and performance.

---

## 5. References

-   [Intermediate Representation (IR) - Wikipedia](https://en.wikipedia.org/wiki/Intermediate_representation)
-   [Virtual Machine - Wikipedia](https://en.wikipedia.org/wiki/Virtual_machine)
-   [Natural Language to Code Generation - IEEE Xplore](https://ieeexplore.ieee.org/document/9253724) (conceptual link)
-   [Computational Semantics - Stanford Encyclopedia of Philosophy](https://plato.stanford.edu/entries/semantics-computational/)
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

- [`config/`](./config/README.md)
- [`scripts/`](./scripts/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_mcp`](../prismatic_mcp/README.md)
- [`prismatic_storage`](../prismatic_storage/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_claude`](../prismatic_claude/README.md)
- [`prismatic_compliance`](../prismatic_compliance/README.md)
- [`prismatic_ir_pvm_web`](../prismatic_ir_pvm_web/README.md)

### Sibling Apps — IR/PVM Compilation

- `prismatic_ir_pvm` _(this app)_
- [`prismatic_ir_pvm_web`](../prismatic_ir_pvm_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Darwinization.Config`
- `Darwinization.DarwinEngine`
- `Darwinization.Evolution.Config`
- `Darwinization.Evolution.Pipeline`
- `Darwinization.Fitness`
- `Darwinization.FitnessSample`
- `Darwinization.FitnessStats`
- `Darwinization.IR.VariantGenerator`
- `Darwinization.Lineage`
- `Darwinization.Mendel.AdvancedCrossover`
- `Darwinization.Mendel.FitnessEvaluator`
- `Darwinization.Mendel.GeneticIREngine`
- `Darwinization.Mendel.GenomeCompressor`
- `Darwinization.Mendel.Island.Evolution`
- `Darwinization.Mendel.Island.Migration`
- `Darwinization.Mendel.NeuralMutation`
- `Darwinization.Mycelial.IRPropagator`
- `Darwinization.Mycelial.SwarmCoordinator`
- `Darwinization.RuntimeIntegration`
- `Darwinization.Schemas.FitnessSampleSchema`
- `Darwinization.Schemas.FitnessStatsSchema`
- `Darwinization.Schemas.LineageSchema`
- `Darwinization.Storage`
- `Darwinization.Storage.ETSStorage`
- `Darwinization.StorageBehaviour`
- `Darwinization.Telemetry`
- `Estimate`
- `HIR.Compiler`
- `HIR.Workflow`
- `IR.ArtifactBinding`
- `IR.BeliefNetwork`
- `IR.Case`
- `IR.Edge`
- `IR.EdgeInvariants`
- `IR.Evidence`
- `IR.Examples.E2EOSINT`
- `IR.Examples.MCPIntegrationExample`
- `IR.FieldValidators`
- `IR.FlowAnalysis`
- `IR.Hypothesis`
- `IR.Invariants`
- `IR.Linter`
- `IR.Node`
- `IR.Serializer`
- `IR.TypeGuards`
- `IR.Validator`
- `IRPVM.ArchitectureHardening`
- `IRPipeline`
- `IRPipeline.BlackboardAdapter`
- `IRPipeline.BlackboardIndexes`
- `IRPipeline.CrossSystemCoordinator`
- `IRPipeline.Examples.EndToEndExample`
- `IRPipeline.Examples.MyceliumIntegrationExample`
- `IRPipeline.MyceliumCoordinator`
- `IRPipeline.NextGen`
- `IRPipeline.SessionContextAdapter`
- `IRPipeline.UnifiedPipeline`
- `LIR.Case`
- `LIR.Edge`
- `LIR.Node`
- `LIR.Validator`
- `LLM.ClaudeClient`
- `LLM.ClientBehaviour`
- `LLM.Config`
- `LLM.GPT4Client`
- `LLM.IRGenerator`
- `LLM.LMStudioClient`
- `LLM.LocalClient`
- `LLM.MCPIntegration`
- `LLM.MCPRegistry`
- `LLM.MockClient`
- `LLM.OllamaClient`
- `LLM.OsintIRGenerator`
- `LLM.Prompts`
- `LLM.RateLimiter`
- `MIR.Compiler`
- `MIR.Plan`
- `Metrics`
- `Mix.Tasks.Darwin.Lineages`
- `Mix.Tasks.Darwin.Promote`
- `Mix.Tasks.Darwin.Stats`
- `Mix.Tasks.Ir.Lint`
- `Mix.Tasks.Phoenix.LoadTest`
- `Mix.Tasks.Phoenix.Validate`
- `Mix.Tasks.Pvm.Baseline`
- `Mix.Tasks.Pvm.Benchmark`
- `Mix.Tasks.Pvm.Estimate`
- `PVM.Benchmark`
- `PVM.Blackboard`
- `PVM.BlackboardTracer`
- `PVM.Checkpoint`
- `PVM.Checkpoint.Serializer`
- `PVM.CircuitBreaker`
- `PVM.Compiler`
- `PVM.CostModel`
- `PVM.CostModel.History`
- `PVM.Dashboard.CostProfiler`
- `PVM.DependencyAnalyzer`
- `PVM.ExecutionCoordinator`
- `PVM.ExecutionSupervisor`
- `PVM.Executor`
- `PVM.ExecutorEnhanced`
- `PVM.ExecutorPool`
- `PVM.ExecutorPool.Monitor`
- `PVM.ExecutorPool.Worker`
- `PVM.FaultModel`
- `PVM.GenServerExecutor`
- `PVM.GraphMemory`
- `PVM.Instruction`
- `PVM.IntegratedExecutor`
- `PVM.Learning.ExecutionAnalyzer`
- `PVM.Learning.PatternClassifier`
- `PVM.MCPBridge`
- `PVM.MemoryAnalyzer`
- `PVM.Mycelium.Orchestrator`
- `PVM.Optimizer.BranchPredictor`
- `PVM.Optimizer.EarlyTerminator`
- `PVM.ParallelExecutor`
- `PVM.PhoenixHealthDashboard`
- `PVM.ProcessPool`
- `PVM.ProcessPool.Monitor`
- `PVM.ProcessPool.PoolSupervisor`
- `PVM.ProcessPool.ResourceManager`
- `PVM.ProcessPool.ResourceManager.ConnectionPool`
- `PVM.ProcessPool.ResourceManager.HealthMonitor`
- `PVM.ProcessPool.ResourceManager.LoadBalancer`
- `PVM.ProcessPool.Stats`
- `PVM.ProcessPool.Worker`
- `PVM.Profiler`
- `PVM.Program`
- `PVM.Runtime`
- `PVM.RuntimeETS`
- `PVM.RuntimeRegistry`
- `PVM.Scheduler`
- `PVM.Scheduler.Adaptive`
- `PVM.Scheduler.CostBudget`
- `PVM.Scheduler.FairScheduler`
- `PVM.Scheduler.PreemptionManager`
- `PVM.Scheduler.PriorityQueue`
- `PVM.Scheduler.SchedulerStats`
- `PVM.Scheduler.StrategySelector`
- `PVM.StateManager`
- `PVM.StateManager.Cache`
- `PVM.StateManager.Metrics`
- `PVM.StateManager.Snapshot`
- `PVM.Tracer`
- `PVM.TypeSystem`
- `PVM.Visualization.TimelineVisualizer`
- `Prismatic.IR.BEAM.Capability`
- `Prismatic.IR.BEAM.Constraints`
- `Prismatic.IR.BEAM.CostProfile`
- `Prismatic.IR.BEAM.IOProfile`
- `Prismatic.IR.BEAM.Registry`
- `Prismatic.IR.BEAM.Scanner`
- `Prismatic.IR.BEAM.TelemetryAdapter`
- `PrismaticIRPVM.MCPClientAdapter`
- `PrismaticIrPvm.Application`
- `PrismaticIrPvm.Cache`
- `PrismaticIrPvm.LLM.ProviderProfileExecutor`
- `PrismaticIrPvm.MyceliumIntegration`
- `PrismaticIrPvm.Release`
- `PrismaticIrPvm.Repo`
- `PrismaticIrPvm.Schemas.Execution`
- `PrismaticIrPvm.Schemas.IRCase`
- `PrismaticIrPvm.Schemas.ModelPerformance`
- `PrismaticIrPvm.Schemas.PVMProgram`
- `PrismaticIrPvm.Schemas.PredictionModel`
- `PrismaticIrPvm.Schemas.PredictionResult`
- `PrismaticIrPvm.Schemas.SessionAnalysis`
- `PrismaticIrPvm.Schemas.SessionCollaboration`
- `PrismaticIrPvm.Schemas.SessionMetadata`
- `PrismaticIrPvm.Schemas.Tenant`
- `PrismaticIrPvm.Schemas.TrainingDataset`
- `PrismaticIrPvm.Schemas.User`
- `PrismaticIrPvm.Schemas.WorkflowVersion`
- `PrismaticIrPvm.SeadfIntegration`
- `PrismaticIrPvm.Stores.CaseStore`
- `PrismaticIrPvm.Stores.ExecutionStore`
- `PrismaticIrPvm.Stores.ProgramStore`
- `PrismaticIrPvm.WorkflowExecutor`
- `PrismaticIrPvm.Workflows`
- `State`
- `Violation`
- `WorkerInfo`
<!-- /RDME:MODULE-INDEX -->
