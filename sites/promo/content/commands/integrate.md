+++
title = "/integrate"
weight = 830
[extra]
category = "Architecture"
description = "Cross-system integration design and implementation"
syntax = "/integrate [options]"
authority = "L3"
agent = "integration-specialist"
status = "Production"
usage = "medium"
+++

## Overview

**/integrate** is a production command in the **Architecture** category of the Prismatic Platform that designs and implements cross-system integrations between platform components, external services, and third-party APIs. In a platform with nearly 100 umbrella applications, the integration surface is vast: applications must communicate through well-defined interfaces, external services must be connected through adapters, and data must flow reliably between systems with different schemas, protocols, and availability characteristics.

This command operates under the **L3** authority level and is executed by the `integration-specialist` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard. The L3 authority level reflects the architectural significance of integration work: poorly designed integrations can introduce coupling, data inconsistency, and cascading failure modes that undermine the entire platform.

The integration-specialist agent approaches every integration through the lens of OTP principles: supervision trees for fault tolerance, GenServer patterns for state management, and behaviour contracts for interface definition. Integrations are never ad-hoc HTTP calls scattered throughout the codebase; they are structured components with defined contracts, error handling, retry policies, and circuit breakers.

## Architecture

The integration framework follows a layered architecture that separates interface definition from protocol implementation.

### Integration Layers

```
Business Logic Layer
         |
         v
Integration Contract (Behaviour)
         |
         v
Adapter Layer (Protocol-specific)
         |
         v
Transport Layer (HTTP, gRPC, AMQP, etc.)
         |
         v
External System
```

### Integration Patterns

| Pattern | Use Case | Implementation |
|---------|----------|---------------|
| **Request-Response** | Synchronous API calls | GenServer + HTTP client |
| **Event-Driven** | Asynchronous notifications | PubSub + event handlers |
| **Polling** | External systems without webhooks | GenServer + timer |
| **Batch** | Bulk data transfer | Flow + batch processor |
| **Saga** | Multi-step distributed transactions | Saga orchestrator |
| **Circuit Breaker** | Fault isolation | Circuit breaker GenServer |

### Adapter Architecture

Every external integration is implemented as an adapter that conforms to a platform-defined behaviour. This allows the business logic to remain decoupled from the specific external service.

```elixir
defmodule PrismaticIntegration.Adapter do
  @callback connect(config :: map()) :: {:ok, state :: term()} | {:error, reason :: term()}
  @callback request(state :: term(), operation :: atom(), params :: map()) :: {:ok, result :: term()} | {:error, reason :: term()}
  @callback disconnect(state :: term()) :: :ok
  @callback health_check(state :: term()) :: :healthy | :degraded | :unhealthy
end
```

## Usage

```bash
# Design a new integration
/integrate design --source=prismatic_web --target=external_api --protocol=rest

# Implement an integration adapter
/integrate implement --adapter=payment-gateway --protocol=rest

# Test integration connectivity
/integrate test --adapter=gitlab --verbose

# List all configured integrations
/integrate list

# Show integration health status
/integrate health

# Generate integration documentation
/integrate docs --adapter=meilisearch --format=markdown

# Configure retry and circuit breaker policies
/integrate configure --adapter=external-api --retries=3 --circuit-breaker=true

# Run integration test suite
/integrate verify --adapter=all

# Analyze integration dependencies
/integrate analyze --dependency-map
```

## Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `action` | string | required | Action: design, implement, test, list, health, docs, configure, verify, analyze |
| `--source` | string | none | Source system for integration design |
| `--target` | string | none | Target system for integration design |
| `--adapter` | string | none | Adapter name for implementation/test |
| `--protocol` | string | rest | Communication protocol: rest, grpc, amqp, websocket |
| `--retries` | integer | 3 | Number of retry attempts |
| `--circuit-breaker` | boolean | true | Enable circuit breaker pattern |
| `--timeout` | integer | 30 | Request timeout in seconds |
| `--format` | string | text | Output format: text, json, markdown |
| `--verbose` | flag | false | Show detailed output |
| `--dependency-map` | flag | false | Generate dependency visualization |

## Execution Flow

1. **Integration Assessment**: The integration-specialist agent analyzes the source and target systems to determine the optimal integration pattern. System characteristics (synchronous vs. asynchronous, reliability requirements, data volume) inform the pattern selection.

2. **Contract Definition**: A behaviour module is generated that defines the integration contract. This contract specifies the operations available, parameter types, return types, and error modes.

3. **Adapter Implementation**: A concrete adapter module is generated that implements the contract for the specific target system. The adapter handles protocol details, authentication, serialization, and error translation.

4. **Fault Tolerance Setup**: Supervision trees, circuit breakers, and retry policies are configured for the integration. Each integration runs under its own supervisor to prevent failures from cascading to other integrations.

5. **Testing**: Integration tests are generated and executed. Tests cover happy path, error handling, timeout behavior, retry logic, and circuit breaker activation.

6. **Documentation**: Integration documentation is generated including contract specification, configuration options, error codes, and usage examples.

7. **Registration**: The completed integration is registered in the platform's integration registry, making it discoverable by other commands and agents.

## Integration Points

| Component | Relationship | Details |
|-----------|-------------|---------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `integration-specialist` | Designs and implements integrations |
| [/analyze](@/commands/analyze.md) | Architecture analysis | Integration dependency mapping |
| [/architect](@/commands/architect.md) | Architecture design | Integration fits within architecture |
| [/code](@/commands/code.md) | Implementation | Adapter code generation |
| [/test](@/commands/test.md) | Testing | Integration test generation |
| [Quality Gates](@/glossary/quality-gates.md) | Quality validation | Integration code quality |
| [Telemetry](@/glossary/telemetry.md) | Health monitoring | Integration health [metrics](@/glossary/metrics.md) |
| [OTP Supervision](@/glossary/otp.md) | Fault tolerance | Supervision tree management |

## Best Practices

**Define contracts before implementing.** Always start with the behaviour definition that specifies what the integration must do. Implementation details should follow from the contract, not drive it.

**Use circuit breakers for all external integrations.** External services fail. Circuit breakers prevent cascading failures by stopping requests to unhealthy services and allowing them time to recover.

**Test failure modes, not just happy paths.** Integration tests should cover timeout scenarios, authentication failures, rate limiting, malformed responses, and service unavailability. Happy path testing alone provides false confidence.

**Separate configuration from code.** Integration endpoints, credentials, timeout values, and retry policies should be configurable through environment variables or configuration files, not hardcoded.

**Monitor integration health continuously.** Use the `health` action regularly to check the status of all integrations. Degraded integrations should be investigated before they become outages.

**Document error codes and recovery procedures.** Every integration should have clear documentation of what errors can occur and what the operator should do when they encounter each error type.

## Error Handling

| Error | Cause | Resolution |
|-------|-------|------------|
| `connection_refused` | Target system unreachable | Verify network connectivity and target service status |
| `authentication_failed` | Invalid credentials | Update credentials in environment configuration |
| `timeout` | Request exceeded configured timeout | Increase timeout or investigate target system performance |
| `circuit_open` | Circuit breaker has tripped | Wait for recovery period or manually reset circuit |
| `schema_mismatch` | Response does not match expected format | Update adapter to handle new response format |
| `rate_limited` | External API rate limit exceeded | Reduce request frequency or implement request queuing |
| `adapter_not_found` | Referenced adapter does not exist | Create the adapter or fix the reference |

## Advanced Usage

### Custom Adapter Development

Develop adapters for new external services.

```elixir
defmodule PrismaticIntegration.Adapters.CustomService do
  @behaviour PrismaticIntegration.Adapter

  @impl true
  def connect(%{url: url, api_key: key}) do
    {:ok, %{url: url, api_key: key, client: HTTPClient.new()}}
  end

  @impl true
  def request(state, :fetch_data, %{query: query}) do
    case HTTPClient.get(state.client, "#{state.url}/data", query: query) do
      {:ok, %{status: 200, body: body}} -> {:ok, Jason.decode!(body)}
      {:ok, %{status: status}} -> {:error, {:http_error, status}}
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  def health_check(state) do
    case HTTPClient.get(state.client, "#{state.url}/health") do
      {:ok, %{status: 200}} -> :healthy
      _ -> :unhealthy
    end
  end
end
```

### Integration Dependency Analysis

Map and visualize the integration dependency graph.

```bash
# Generate dependency map
/integrate analyze --dependency-map --format=json --output=integration-map.json

# Identify critical integration paths
/integrate analyze --critical-path

# Find circular dependencies
/integrate analyze --cycles
```

### Saga Pattern for Distributed Transactions

Implement multi-step transactions across integrated systems.

```bash
/integrate design --pattern=saga --steps="create_order,reserve_inventory,process_payment"
```

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations. Every integration must have error handling, circuit breakers, and tests. No ad-hoc integrations permitted.
- **NO DOUBTS**: Full investigation before action, evidence-based results. Integration design is based on thorough analysis of both source and target system characteristics.

## Related Commands

- [/analyze](@/commands/analyze.md) - System architecture analysis with dependency mapping
- [/architect](@/commands/architect.md) - Architecture design and recommendation generation
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/test](@/commands/test.md) - Comprehensive test generation and verification
- [/migrate](@/commands/migrate.md) - Safe migration planning with rollback strategies
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
