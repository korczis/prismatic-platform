# Prismatic Labs (`prismatic_labs`)

## Abstract

Prismatic Labs provides a high-fidelity, sandboxed environment for the experimentation, stress-testing, and validation of autonomous agents, complex algorithms, and distributed systems developed on the Prismatic Platform. It serves as the critical bridge between initial development in the `/ide` and deployment to production, enabling developers to analyze behavior, measure performance, and ensure stability in a controlled, observable setting.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Deploying complex and autonomous systems into production carries inherent risks. Unforeseen interactions, performance bottlenecks, and cascading failures can emerge under real-world conditions. Prismatic Labs mitigates these risks by providing an environment built on established engineering principles:

- **Digital Twin:** The Labs environment acts as a "digital twin" of the core Prismatic Platform. It runs the same supervision structure and core services, providing a realistic simulation of the production environment where experiments can be conducted without impacting live systems.
- **Chaos Engineering:** The Labs are designed to facilitate chaos experiments. Developers can inject faults, simulate network partitions, or induce high load to proactively discover and remedy systemic weaknesses before they manifest in production.
- **Scientific Method:** The Labs encourage a hypothesis-driven approach to development. A developer forms a hypothesis about their system's behavior, designs an experiment to test it, runs it in the Labs, and analyzes the resulting data to validate or refute the hypothesis.

### 1.2 Algorithmic Approach

- **Scenario Simulation:** The Labs use a scenario-based engine to simulate different world states and event streams, allowing for the repeatable testing of agents under specific conditions.
- **Resource Metering:** All processes within a Labs experiment are metered for CPU, memory, and message queue length, providing detailed performance data and preventing any single experiment from consuming excessive resources.

---

## 2. Architecture & Design

### 2.1 System Composition

Prismatic Labs is an application that dynamically creates isolated, supervised sandboxes for running experiments. It collects metrics and reports on the outcome.

```mermaid
graph TD
    subgraph "Platform UI / API"
        A[User Defines Experiment] -- Starts --> B[Experiment Runner];
    end
    subgraph "Prismatic Labs"
        B -- Creates --> C{Sandbox};
        C -- Spawns --> D[Agent/System Under Test];
        C -- Simulates --> E[Scenario Manager];
        C -- Monitors --> F[Metrics Collector];
    end
    subgraph "Sandbox Internal"
        D -- Interacts with --> G[Mirrored Core Services];
        E -- Feeds Events to --> D;
    end
    F -- Reports to --> H[(Results Database)];
```elixir

### 2.2 Supervision Tree

Each experiment runs within its own dynamically created supervision tree. This is the core safety mechanism of the Labs. If an agent or system under test crashes, its entire supervision tree is torn down, but it has no effect on the `ExperimentRunner` or any other concurrent experiments. This provides maximum isolation.

### 2.3 Data Flow

1.  A developer submits an "Experiment Definition" (a data structure specifying the code to run, the scenario, and duration) to the `ExperimentRunner`.
2.  The `ExperimentRunner` validates the definition and spins up a new `Sandbox` process.
3.  The `Sandbox` creates a new supervision tree and starts the specified agent/system.
4.  The `ScenarioManager` begins feeding simulated events to the system under test.
5.  The `MetricsCollector` attaches to the sandboxed processes and begins recording performance data.
6.  At the conclusion of the experiment (either by timeout or completion), the sandbox is destroyed, and the collected metrics are persisted for analysis.

---

## 3. Implementation Details

### 3.1 Key Modules

- `Labs.ExperimentRunner`: A GenServer that manages the queue of experiments and their lifecycles.
- `Labs.Sandbox`: A module responsible for creating and tearing down the isolated supervision trees for each experiment.
- `Labs.MetricsCollector`: Uses `:telemetry` and process monitoring functions to gather detailed performance data from within a sandbox.
- `Labs.ScenarioManager`: A data-driven engine that can play back predefined event sequences or generate procedural scenarios.

### 3.2 State Management

- **Experiment Definitions:** Scenarios and experiment definitions are stored as data files (e.g., JSON or YAML) and are loaded by the `ScenarioManager` on demand.
- **Experiment Results:** The raw metrics and final reports from each experiment are stored persistently in a database, allowing for historical comparison and trend analysis.

---

## 4. API Specification

### 4.1 Public Interface

The Labs are controlled via a programmatic API for defining and launching experiments.

```elixir
@doc "Defines an experiment to be run in the labs."
@type experiment_def :: %{
  name: String.t(),
  system_under_test: module,
  scenario: String.t(),
  duration: :timer.seconds
}

@doc "Submits an experiment to the runner."
@spec run_experiment(def :: experiment_def) :: {:ok, experiment_id :: integer} | {:error, :invalid_def}
```text

---

## 5. Platform Integration & Usage

Prismatic Labs is where theory meets practice. It is the designated space for rigorous, evidence-based validation of new components.

- **[Prismatic IDE (`/ide`)]**: The code for agents and systems to be tested in the Labs is written and refined in the `/ide`. The IDE may feature a "Send to Labs" button for seamless integration.
- **[Prismatic Academy (`/academy`)]**: The `/academy` provides courses on advanced topics like performance tuning and resilient system design, with practical exercises that must be completed and verified within the Labs.
- **[Prismatic API (`/api`)]**: The systems running inside a Labs sandbox interact with a mirrored version of the `/api`, ensuring that they are being tested against a realistic dependency environment.

### 5.1 Installation

To include the Labs in the platform, add it to your `mix.exs` dependencies:

```elixir
def deps do
  [
    {:prismatic_labs, in_umbrella: true}
    ...
  ]
end
```text

And mount the Labs routes in your main `router.ex`:

```elixir
# in prismatic_web/lib/prismatic_web/router.ex
scope "/labs", PrismaticLabs.Web do
  pipe_through :browser
  live "/", ExperimentLive, :index
  live "/experiments/:id", ExperimentLive, :show
end
```

---

## 6. References

- [Digital Twin: Manufacturing Excellence through Virtual Factory Replication](https://www.researchgate.net/publication/316814343_Digital_Twin_Manufacturing_Excellence_through_Virtual_Factory_Replication)
- [Chaos Engineering by Netflix](https://netflix.github.io/chaosmonkey/)
- **[Back to Apps Overview](../README.md)**

---
---
---
---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
