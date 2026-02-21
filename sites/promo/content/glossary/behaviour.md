+++
title = "Behaviour"
weight = 42
[extra]
category = "elixir"
description = "Elixir callback specification for polymorphic module contracts"
related_terms = ["protocol", "genserver", "otp", "adapter-pattern", "sparkline", "dialyzer", "typespec", "supervisor"]
+++

## Definition

A Behaviour in Elixir is a module-level contract specification that defines a set of function signatures (callbacks) a conforming module must implement. Behaviours provide compile-time guarantees: when a module declares `@behaviour SomeBehaviour`, the compiler and [Dialyzer](@/glossary/dialyzer.md) verify that all required callbacks are implemented with the correct arity and type signatures. This mechanism enables polymorphism at the module level, where different modules can be used interchangeably as long as they satisfy the same behaviour contract.

Behaviours serve a fundamentally different role from [protocols](@/glossary/protocol.md) in Elixir's type system. Protocols dispatch on the data type of their first argument (similar to type classes in Haskell or interfaces in Go), making them ideal for defining operations on different data shapes. Behaviours dispatch on the module itself, making them ideal for defining pluggable subsystem interfaces where the implementation is a module, not a data type. The choice between protocol and behaviour depends on whether "what varies" is the data (protocol) or the implementation strategy (behaviour).

The OTP framework is built on behaviours: [GenServer](@/glossary/genserver.md), [Supervisor](@/glossary/supervisor.md), Application, GenStage, and Broadway all define behaviours that application modules implement. This architecture separates the generic (process lifecycle management, message handling boilerplate, fault tolerance) from the specific (business logic, domain rules, application state). Custom behaviours extend this principle to domain-specific contracts, enabling the same separation of generic infrastructure from specific implementation across the entire platform.

## Anatomy of a Behaviour

A behaviour is defined in a module using `@callback` attributes and consumed by implementing modules using `@behaviour` and `@impl` annotations.

### Defining a Behaviour

```elixir
defmodule PrismaticAgents.AgentBehaviour do
  @moduledoc "Contract for all Prismatic AIAD agents."

  @type agent_id :: binary()
  @type context :: map()
  @type result :: {:ok, term()} | {:error, term()}

  @doc "Initialize the agent with its configuration."
  @callback init(config :: map()) :: {:ok, state :: term()} | {:error, reason :: term()}

  @doc "Execute the agent's primary capability."
  @callback execute(context(), state :: term()) :: result()

  @doc "Return the agent's metadata (name, tier, domain)."
  @callback metadata() :: %{
    name: binary(),
    tier: atom(),
    domain: atom(),
    capabilities: [atom()]
  }

  @doc "Optional: Handle agent-specific cleanup."
  @callback terminate(reason :: term(), state :: term()) :: :ok

  @optional_callbacks [terminate: 2]
end
```

### Implementing a Behaviour

```elixir
defmodule PrismaticAgents.SecurityScanner do
  @behaviour PrismaticAgents.AgentBehaviour

  @impl true
  def init(config) do
    {:ok, %{
      scan_targets: config.targets,
      scan_depth: config[:depth] || :standard,
      findings: []
    }}
  end

  @impl true
  def execute(context, state) do
    findings =
      state.scan_targets
      |> Enum.flat_map(&scan_target(&1, state.scan_depth, context))
      |> Enum.map(&score_finding/1)

    {:ok, %{findings: findings, scanned_at: DateTime.utc_now()}}
  end

  @impl true
  def metadata do
    %{
      name: "security-scanner",
      tier: :l2_operational,
      domain: :security,
      capabilities: [:port_scan, :tls_analysis, :vulnerability_detection]
    }
  end

  # terminate/2 not implemented - uses default (optional callback)
end
```

## @callback Declarations

The `@callback` attribute defines the function signature that implementing modules must provide. It uses the same typespec syntax as `@spec` but declares an expectation rather than a description.

| Attribute | Purpose | Enforcement |
|-----------|---------|-------------|
| `@callback` | Required function signature | Compiler warning if missing |
| `@optional_callbacks` | List of callbacks that may be omitted | No warning if absent |
| `@macrocallback` | Required macro signature | Compile-time macro expansion |

### Callback Types and Guards

```elixir
defmodule PrismaticStorage.Core do
  # Simple callback
  @callback get(key :: binary()) :: {:ok, term()} | {:ok, nil} | {:error, term()}

  # Callback with complex return type
  @callback query(filters :: map(), opts :: keyword()) ::
    {:ok, [map()]} | {:error, :not_supported | :timeout | term()}

  # Callback with guard-like type constraints
  @callback bulk_put(entries :: [{binary(), term()}], opts :: keyword()) ::
    {:ok, non_neg_integer()} | {:error, term()}
end
```

## @impl Annotations

The `@impl` attribute marks a function as a behaviour callback implementation. This serves three purposes: documentation (clearly signals which functions are callbacks), compile-time validation ([Dialyzer](@/glossary/dialyzer.md) verifies the function matches a declared callback), and error prevention (catches accidental callback name mismatches).

```elixir
# Without @impl - works but fragile
def init(config) do
  # Is this a callback implementation or a regular function?
  # No way to tell without checking the behaviour definition
  {:ok, config}
end

# With @impl - clear, verified, enforced
@impl true
def init(config) do
  # Clearly a callback. Dialyzer verifies it matches @callback init/1
  {:ok, config}
end

# @impl with behaviour name (for modules implementing multiple behaviours)
@impl GenServer
def handle_call(:status, _from, state) do
  {:reply, state, state}
end

@impl PrismaticAgents.AgentBehaviour
def execute(context, state) do
  {:ok, process(context, state)}
end
```

The Prismatic Platform enforces `@impl` annotations on all 709+ callback implementations with zero violations. This is tracked as a quality metric and enforced by the pre-commit quality gate.

## Compile-Time Verification

Behaviours provide two levels of compile-time verification.

### Compiler Warnings

The Elixir compiler generates warnings when a module declares `@behaviour` but does not implement all required callbacks.

```
warning: function init/1 required by behaviour PrismaticAgents.AgentBehaviour
  is not implemented (in module PrismaticAgents.SecurityScanner)
```

### Dialyzer Verification

[Dialyzer](@/glossary/dialyzer.md) goes further, verifying that the implementation's [typespec](@/glossary/typespec.md) is compatible with the callback's declared type.

```
# This would be caught by Dialyzer:
@impl true
def get(key, _opts) do
  # Callback declares return {:ok, value} | {:ok, nil} | {:error, term()}
  # But this returns a bare value -- type violation!
  Map.get(@store, key)
end
```

| Check Level | What It Catches | When It Runs |
|-------------|----------------|--------------|
| **Compiler** | Missing callbacks, wrong arity | `mix compile` |
| **Dialyzer** | Type mismatches, spec violations | `mix dialyzer` |
| **Contract tests** | Behavioral violations (logic errors) | `mix test` |
| **Quality gates** | Missing `@impl`, missing `@spec` | `mix quality.gates` |

## OTP Behaviours

The OTP framework defines the foundational behaviours that underpin the Prismatic Platform's process architecture.

| Behaviour | Purpose | Key Callbacks | Prismatic Usage |
|-----------|---------|---------------|-----------------|
| **GenServer** | Stateful server process | `init/1`, `handle_call/3`, `handle_cast/2`, `handle_info/2` | Agents, registries, coordinators |
| **Supervisor** | Process supervision | `init/1` (child specs) | Application trees, pool supervisors |
| **Application** | OTP application lifecycle | `start/2`, `stop/1` | 89 umbrella app entry points |
| **GenStage** | Demand-driven data exchange | `init/1`, `handle_demand/2`, `handle_events/3` | Stream processing pipelines |
| **Broadway** | Production data pipelines | `handle_message/3`, `handle_batch/4` | OSINT ETL, security feeds |
| **Plug** | HTTP request processing | `init/1`, `call/2` | Middleware, authentication |
| **Phoenix.LiveView** | Real-time UI | `mount/3`, `handle_event/3`, `render/1` | Dashboards at `/perimeter` |

Each OTP behaviour separates the generic (process lifecycle, message routing, supervision strategy) from the specific (application logic). This separation is what enables OTP's legendary reliability: the generic parts are battle-tested framework code, and the specific parts are isolated, replaceable implementations.

## Prismatic's Custom Behaviours

Beyond OTP's standard behaviours, the Prismatic Platform defines domain-specific behaviours for its key subsystems.

### Storage Adapter Behaviour

The `PrismaticStorage.Core` behaviour (detailed in [Adapter Pattern](@/glossary/adapter-pattern.md)) defines the contract for all 7 storage backends. Each adapter implements this behaviour, enabling transparent backend switching and composition.

### Agent Behaviour

The `PrismaticAgents.AgentBehaviour` defines the contract for all 434 AIAD agents across 14 domains. Every agent, from OSINT extractors to epistemic verifiers, implements this behaviour.

### Registry Backend Behaviour

The `PrismaticSupervisor.Registry.Behaviour` defines the contract for process registry backends, with implementations for ETS (development) and Horde (production distributed).

```elixir
defmodule PrismaticSupervisor.Registry.Behaviour do
  @callback register(name :: term(), pid :: pid()) :: :ok | {:error, :already_registered}
  @callback lookup(name :: term()) :: {:ok, pid()} | {:error, :not_found}
  @callback unregister(name :: term()) :: :ok
  @callback list() :: [{term(), pid()}]
end

# Development: ETS-backed
defmodule PrismaticSupervisor.Registry.ETS do
  @behaviour PrismaticSupervisor.Registry.Behaviour
  # ... ETS implementation
end

# Production: Horde-backed (distributed)
defmodule PrismaticSupervisor.Registry.Horde do
  @behaviour PrismaticSupervisor.Registry.Behaviour
  # ... Horde implementation
end
```

### Pipeline Stage Behaviour

Custom behaviours for OSINT pipeline stages ensure that extractors, transformers, and loaders conform to consistent interfaces.

```elixir
defmodule PrismaticOsint.Extractor do
  @callback extract(query :: term(), opts :: keyword()) ::
    {:ok, %{source: atom(), records: [map()], extracted_at: DateTime.t()}} |
    {:error, term()}

  @callback supported_query_types() :: [atom()]
end

defmodule PrismaticOsint.Transformer do
  @callback transform(extraction_result :: map()) :: [map()]
  @callback output_schema() :: map()
end
```

## Behaviour vs Protocol

Understanding when to use behaviours versus protocols is critical for correct Elixir architecture.

| Dimension | Behaviour | Protocol |
|-----------|-----------|----------|
| **Dispatches on** | Module (implementation) | Data type (first argument) |
| **Definition** | `@callback` in a module | `defprotocol` with function specs |
| **Implementation** | `@behaviour` + `@impl` in module | `defimpl` for each type |
| **Compile-time check** | Missing callbacks warned | Missing impl warned (if consolidated) |
| **Use case** | Pluggable backends, strategies | Polymorphic data operations |
| **Example** | Storage adapters, agent contracts | Encoding, string representation |
| **Multiple impls per module** | Yes (module implements many behaviours) | No (one impl per type per protocol) |
| **Runtime selection** | Via module reference | Via data type of argument |

```elixir
# Behaviour: dispatch on module (which backend?)
adapter = Application.get_env(:app, :storage_adapter)  # PrismaticStorage.ETS
adapter.get("key", opts)  # Module dispatch

# Protocol: dispatch on data type (what is this data?)
Encoder.encode(%SecurityAsset{})  # Dispatches based on %SecurityAsset{} type
Encoder.encode(%Vulnerability{})  # Different dispatch, same function name
```

## Behaviour Composition

Modules can implement multiple behaviours, composing contracts from different domains.

```elixir
defmodule PrismaticAgents.EpistemicVerifier do
  @behaviour PrismaticAgents.AgentBehaviour
  @behaviour GenServer
  @behaviour PrismaticOsint.Transformer

  # GenServer callbacks
  @impl GenServer
  def init(config), do: {:ok, config}

  @impl GenServer
  def handle_call(:verify, _from, state) do
    result = execute(%{}, state)
    {:reply, result, state}
  end

  # Agent callbacks
  @impl PrismaticAgents.AgentBehaviour
  def execute(context, state) do
    # Epistemic verification logic
    {:ok, verify_claims(context, state)}
  end

  @impl PrismaticAgents.AgentBehaviour
  def metadata do
    %{name: "epistemic-verifier", tier: :l2_operational,
      domain: :epistemic, capabilities: [:trinity_gate, :nabla_check]}
  end

  # Transformer callbacks
  @impl PrismaticOsint.Transformer
  def transform(data), do: normalize_for_verification(data)

  @impl PrismaticOsint.Transformer
  def output_schema, do: %{verified: :boolean, confidence: :float}
end
```

## Quality Enforcement

The Prismatic Platform enforces behaviour usage through multiple quality gates.

| Quality Check | Enforcement | Current Status |
|---------------|-------------|----------------|
| `@impl` on all callbacks | Pre-commit quality gate | 709+ annotations, 0 violations |
| `@spec` on all public functions | Dialyzer + Credo | 0 violations |
| Callback type correctness | Dialyzer PLT analysis | 0 violations |
| Contract test coverage | Per-adapter test suite | All 7 adapters covered |
| Missing callback detection | Compiler warnings-as-errors | 0 warnings |

The `--warnings-as-errors` flag ensures that a missing behaviour callback implementation prevents compilation entirely, catching contract violations at the earliest possible moment.

## Related Terms

- [Protocol](@/glossary/protocol.md) - Type-based dispatch complementing module-based behaviours
- [GenServer](@/glossary/genserver.md) - Core OTP behaviour for stateful server processes
- [Supervisor](@/glossary/supervisor.md) - OTP behaviour for process supervision and fault tolerance
- [Adapter Pattern](@/glossary/adapter-pattern.md) - Storage pattern using behaviours for backend contracts
- [Dialyzer](@/glossary/dialyzer.md) - Static analysis tool verifying behaviour compliance
- [Typespec](@/glossary/typespec.md) - Type annotations used in `@callback` definitions
- [Sparkline](@/glossary/sparkline.md) - Contract-locked system relying on behaviour-based interfaces
- [Plug](@/glossary/plug.md) - HTTP middleware behaviour for composable request processing
- [Broadway](@/glossary/broadway.md) - Data pipeline behaviour for concurrent stream processing
- [Process Isolation](@/glossary/process-isolation.md) - BEAM property enabling independent behaviour implementations

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview and behaviour-based contracts
- [Technologies](@/technologies/_index.md) - Technology stack details and OTP behaviour usage
- [Agents](@/agents/_index.md) - Agent specifications implementing PrismaticAgents.AgentBehaviour

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)