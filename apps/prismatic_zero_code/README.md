# Prismatic Zero-Code (`prismatic_zero_code`)

## Abstract

Prismatic Zero-Code is a visual intelligence workflow platform for the Prismatic Platform. It enables non-technical users to create sophisticated OSINT investigations, data analysis pipelines, and intelligence workflows through drag-and-drop interfaces with automatic Elixir code generation and OTP-supervised execution. The system bridges all 127 OSINT tools, 20 Academy analytical frameworks, DD entity management, and Intelligence Fusion orchestration into a unified visual canvas with pre-built workflow templates.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Intelligence operations require chaining multiple tools (OSINT adapters, analytical frameworks, entity management, compliance checks) into coherent workflows. Traditionally this requires deep platform knowledge and Elixir programming skills. Zero-Code democratizes access by translating visual workflows into production-quality code with proper supervision, error handling, and fault tolerance.

### 1.2 Algorithmic Approach

- **Visual-to-AST Pipeline**: Workflow graph converted to Elixir AST via `quote`/`unquote` metaprogramming, then compiled to executable modules
- **DAG Execution**: Workflow components form a directed acyclic graph; entry nodes (zero in-degree) execute in parallel, downstream nodes fire when all dependencies complete
- **Component Auto-Discovery**: Platform registries (OSINT ToolRegistry, Academy TopicRegistry, DD SourceRegistry) scanned at boot for drag-drop palette generation
- **Template Instantiation**: Pre-built workflow templates (Entity Investigation, Threat Analysis, Compliance Automation, Market Research) provide starting points

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[PrismaticZeroCode Facade] --> B[ComponentRegistry - ETS]
    A --> C[WorkflowExecutor - GenServer]
    A --> D[CodeGenerator - AST]
    A --> E[Templates]
    B --> F[OSINT ToolRegistry]
    B --> G[Academy TopicRegistry]
    B --> H[DD SourceRegistry]
    C --> I[ExecutorSupervisor - DynamicSupervisor]
    C --> J[TaskSupervisor]
```

### 2.2 Supervision Tree

```
PrismaticZeroCode.Application (Supervisor)
  PrismaticZeroCode.ComponentRegistry (GenServer + 3 ETS tables)
  PrismaticZeroCode.ExecutorSupervisor (DynamicSupervisor)
  PrismaticZeroCode.TaskSupervisor (Task.Supervisor)
```

### 2.3 Data Flow

1. User designs workflow on visual LiveView canvas with drag-drop components
2. ComponentRegistry provides palette of 127 OSINT tools + 20 Academy topics + DD sources + utilities
3. Workflow validated in real-time (connection compatibility, cycle detection, required config)
4. CodeGenerator transforms workflow DAG into Elixir AST with GenServer, supervision tree, and error handling
5. WorkflowExecutor starts execution under DynamicSupervisor with parallel component dispatch
6. Results streamed back to LiveView via PubSub for real-time progress visualization
7. All workflows and executions exposed via PrismaticAPI REST endpoints

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticZeroCode`: Main facade with workflow CRUD, execution, template access
- `PrismaticZeroCode.ComponentRegistry`: ETS-backed auto-discovery of platform components (3 tables: components, categories, search_index)
- `PrismaticZeroCode.CodeGenerator`: AST-based Elixir code generation from visual workflows
- `PrismaticZeroCode.WorkflowExecutor`: OTP-supervised workflow execution with parallel component dispatch
- `PrismaticZeroCode.Templates`: Pre-built workflow templates (Entity Investigation, Threat Analysis, Compliance, Market Research)
- `PrismaticZeroCode.Component`: Component struct (type, slug, inputs, outputs, config_schema, metadata)
- `PrismaticZeroCode.Field`: Input/output field definition struct

### 3.2 Component Types

| Type | Source | Count | Description |
|------|--------|-------|-------------|
| `:osint_tool` | PrismaticOsintCore.ToolRegistry | 127 | External intelligence tools |
| `:academy_topic` | PrismaticAcademy.TopicRegistry | 20 | Analytical frameworks |
| `:dd_source` | PrismaticDd.SourceRegistry | 4+ | Due diligence entity sources |
| `:intelligence_fusion` | PrismaticIntelligenceFusion | 1 | Cross-system orchestration |
| `:data_transform` | Built-in | 1 | Data transformation between steps |
| `:condition` | Built-in | 1 | Conditional branching |

### 3.3 State Management

- **ComponentRegistry**: 3 ETS tables with concurrent read access, populated at boot via registry scanning
- **WorkflowExecutor**: Per-execution GenServer under DynamicSupervisor, tracks progress and results
- **CodeGenerator**: Stateless AST transformation (pure functions)

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec create_workflow(params :: map()) :: {:ok, workflow_id()} | {:error, reason()}
@spec add_component(workflow_id(), component_params :: map()) :: {:ok, component_id()} | {:error, reason()}
@spec connect_components(workflow_id(), source_id(), target_id(), type :: atom()) :: {:ok, connection_id()} | {:error, reason()}
@spec generate_code(workflow_id()) :: {:ok, generated_code()} | {:error, reason()}
@spec execute_workflow(workflow_id(), input_data :: map()) :: {:ok, execution_id()} | {:error, reason()}
@spec get_execution_results(execution_id()) :: {:ok, results()} | {:error, reason()}
@spec list_templates() :: [workflow_template()]
@spec list_components(opts :: keyword()) :: [component()]
```

### 4.2 Workflow Templates

| Template | Category | Complexity | Components |
|----------|----------|------------|------------|
| Entity Investigation | Investigation | Intermediate | OSINT -> Aggregation -> DD -> Risk + Compliance -> Report |
| Threat Analysis | Security | Advanced | Multi-source IoC -> Threat Hunting -> Risk Assessment -> Fusion |
| Compliance Automation | Compliance | Intermediate | Validation -> Sanctions Screening -> PEP Check -> Analysis -> Report |
| Market Research | Business Intelligence | Advanced | Company Discovery -> Financial + Web Analysis -> Trends -> Report |

---

## 5. Platform Integration

- **[Prismatic OSINT Core](../prismatic_osint_core/README.md)**: 127 OSINT tools as drag-drop components
- **[Prismatic Academy](../prismatic_academy/README.md)**: 20 analytical framework components
- **[Prismatic DD](../prismatic_dd/README.md)**: Entity management components
- **[Prismatic Intelligence Fusion](../prismatic_intelligence_fusion/README.md)**: Cross-system orchestration component
- **[Prismatic Web](../prismatic_web/README.md)**: LiveView visual workflow builder at `/zero-code/builder`
- **[Prismatic API](/api)**: REST endpoints at `/api/v1/zero_code/*`

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_zero_code, in_umbrella: true}
```

### 6.2 Examples

```elixir
# Create a workflow
{:ok, workflow_id} = PrismaticZeroCode.create_workflow(%{
  name: "Company Investigation",
  description: "Complete entity analysis workflow"
})

# Add OSINT component
{:ok, ares_id} = PrismaticZeroCode.add_component(workflow_id, %{
  type: :osint_tool,
  slug: "czech-ares",
  config: %{query: "${entity.name}"}
})

# Add analysis component
{:ok, analysis_id} = PrismaticZeroCode.add_component(workflow_id, %{
  type: :academy_topic,
  slug: "osint-signal-synthesis"
})

# Connect components
{:ok, _} = PrismaticZeroCode.connect_components(workflow_id, ares_id, analysis_id, :data)

# Generate and execute
{:ok, _code} = PrismaticZeroCode.generate_code(workflow_id)
{:ok, execution_id} = PrismaticZeroCode.execute_workflow(workflow_id, %{
  entity: %{name: "Navigara s.r.o.", type: :company}
})

# Get results
{:ok, results} = PrismaticZeroCode.get_execution_results(execution_id)
```

### 6.3 Testing

```bash
cd apps/prismatic_zero_code && mix test
```

---

## 7. References

- [Visual Programming](https://en.wikipedia.org/wiki/Visual_programming_language)
- [Directed Acyclic Graph](https://en.wikipedia.org/wiki/Directed_acyclic_graph)
- [Code Generation](https://en.wikipedia.org/wiki/Code_generation_(compiler))

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

---

[Back to Apps Overview](../README.md)
