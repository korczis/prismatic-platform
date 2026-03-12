+++
title = "Integration"
weight = 50
[extra]
description = "The process of connecting separate software systems, services, or components to function as a coordinated whole."
category = "architecture"
related_terms = ["api", "integration-test", "microservices", "adapter"]
complexity_level = "beginner"
platform_integration = "core"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["integration", "system integration", "API integration", "architecture", "glossary", "Prismatic Platform"]
tags = ["glossary", "architecture"]
quality_score = 75
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Integration - Prismatic Platform"
+++

## Definition & Overview

Integration in software engineering refers to the process of connecting separate systems, services, or components so they can exchange data and coordinate behavior as a unified whole. It encompasses everything from simple function calls between modules to complex distributed system orchestration across network boundaries. Integration is both a design challenge (how to define clean interfaces) and an operational challenge (how to handle failures, latency, and data format mismatches in production).

Modern platforms rarely operate in isolation. They consume external APIs, publish events to message brokers, synchronize data with third-party systems, and coordinate workflows across service boundaries. The quality of these integration points largely determines the reliability, performance, and maintainability of the overall system. Poorly designed integrations create brittle coupling, cascading failures, and debugging nightmares.

The Prismatic Platform is fundamentally an integration platform. Its 115 umbrella applications communicate through well-defined Elixir behaviours and protocols. The 127 OSINT tools integrate with external intelligence APIs. The DD pipeline integrates with Czech government registries. The Perimeter module integrates with security scanning infrastructure. Each integration point follows consistent patterns for error handling, retry logic, telemetry, and testing.

## Technical Deep Dive

Integration patterns fall into several categories, each with distinct trade-offs. Synchronous request-response (HTTP REST, gRPC) provides immediate feedback but creates temporal coupling between caller and callee. Asynchronous messaging (message queues, event streams) decouples systems in time but adds complexity for request-reply workflows. Shared database integration (multiple services reading the same tables) is simple but creates tight schema coupling. File-based integration (batch file transfers) is robust for large data volumes but introduces latency.

The Prismatic Platform primarily uses three integration patterns. Internal integration between umbrella apps uses direct Elixir function calls with behaviour-based contracts, providing compile-time safety and zero serialization overhead. External API integration uses Tesla HTTP client with middleware for authentication, retry, rate limiting, and telemetry. Event-based integration uses Phoenix PubSub for real-time UI updates and inter-process communication within the BEAM.

```elixir
defmodule PrismaticOsintCore.Integration.ExternalApi do
  @moduledoc """
  Standard integration pattern for external OSINT API calls.
  Provides retry, circuit breaking, rate limiting, and telemetry.
  """

  @type api_result :: {:ok, map()} | {:error, term()}

  @spec call_external(Tesla.Client.t(), String.t(), map()) :: api_result()
  def call_external(client, endpoint, params) do
    start_time = System.monotonic_time()

    result =
      client
      |> Tesla.get(endpoint, query: Map.to_list(params))
      |> handle_response()

    duration = System.monotonic_time() - start_time

    :telemetry.execute(
      [:prismatic, :osint, :external_api],
      %{duration: duration},
      %{endpoint: endpoint, status: elem(result, 0)}
    )

    result
  end

  defp handle_response({:ok, %Tesla.Env{status: status, body: body}})
       when status in 200..299 do
    {:ok, body}
  end

  defp handle_response({:ok, %Tesla.Env{status: 429}}) do
    {:error, :rate_limited}
  end

  defp handle_response({:ok, %Tesla.Env{status: status}}) do
    {:error, {:http_error, status}}
  end

  defp handle_response({:error, reason}) do
    {:error, {:connection_error, reason}}
  end
end
```

The adapter pattern is central to the platform's integration strategy. Each external system is accessed through an adapter module that implements a common behaviour, allowing the business logic to remain decoupled from the specifics of any particular external API. This makes it straightforward to add new data sources, swap providers, or mock integrations for testing.

Circuit breakers prevent cascading failures when external integrations become unavailable. When an external API starts returning errors, the circuit breaker opens after a configurable threshold, short-circuiting subsequent calls and allowing the external system to recover. This pattern is implemented at the Tesla middleware level and applies to all external HTTP integrations uniformly.

## Architecture & Implementation

The Prismatic Platform's umbrella architecture provides a natural integration boundary model. Each umbrella app exposes a public API through its top-level module (the facade pattern). Internal integrations between apps call these facade functions directly, benefiting from BEAM's lightweight process model and zero-copy message passing for same-node communication.

The integration architecture follows a layered approach. The transport layer handles HTTP, WebSocket, and BEAM-native communication. The protocol layer manages serialization (JSON for external, native Elixir terms for internal). The contract layer enforces type safety through behaviours, protocols, and typespecs. The monitoring layer provides telemetry for all integration points with standardized metrics (latency, error rate, throughput).

For external integrations, the platform maintains a registry of all connected services with their health status, SLA requirements, and fallback strategies. When a primary data source becomes unavailable, the system can automatically failover to cached data or alternative providers, ensuring continuous operation of intelligence workflows.

## Usage in Prismatic Platform

The self-registering pattern exemplifies the platform's approach to internal integration:

```elixir
defmodule PrismaticOsintCore.Tool do
  @moduledoc """
  Behaviour and macro for self-registering OSINT tool integration.
  Tools register via metaprogramming, creating a zero-configuration
  integration point between adapter modules and the UI/API layers.
  """

  @callback search(map()) :: {:ok, map()} | {:error, term()}
  @callback run(map()) :: {:ok, map()} | {:error, term()}

  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticOsintCore.Tool
      import PrismaticOsintCore.Tool, only: [register_tool: 1]

      @before_compile PrismaticOsintCore.Tool
    end
  end

  defmacro register_tool(config) do
    quote do
      @tool_config unquote(config)
      @after_compile {PrismaticOsintCore.ToolRegistry, :register_from_compile}
    end
  end
end

# Integration consumer - LiveView automatically discovers registered tools
defmodule PrismaticWeb.OsintToolboxLive do
  use PrismaticWeb, :live_view

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    tools = PrismaticOsintCore.ToolRegistry.all()
    categories = PrismaticOsintCore.ToolRegistry.categories()

    {:ok, assign(socket, tools: tools, categories: categories)}
  end
end
```

This pattern is replicated across three subsystems (OSINT ToolRegistry, Academy TopicRegistry, DD SourceRegistry), demonstrating how consistent integration patterns scale across the platform. Each registry provides the same interface: `all/0`, `get/1`, `by_category/1`, enabling uniform consumption by LiveView, REST API, and CLI consumers.

## Cross-References

- [Integration Test](@/glossary/integration-test.md) - Verifying integration correctness
- [API](@/glossary/api.md) - Primary external integration mechanism
- [Adapter](@/glossary/adapter.md) - Pattern for encapsulating external integrations
- [Behaviour](@/glossary/behaviour.md) - Elixir contract system for integration boundaries
- [Telemetry](@/glossary/telemetry.md) - Monitoring integration health

---
**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
