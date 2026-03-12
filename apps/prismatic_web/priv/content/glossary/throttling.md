+++
title = "Throttling"
weight = 50
[extra]
description = "Rate limiting enforcement mechanism that controls request frequency to protect system resources and ensure fair usage"
category = "performance"
related_terms = ["rate-limiting", "backpressure", "circuit-breaker", "ttl"]
complexity_level = "intermediate"
platform_integration = "core"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["throttling", "rate limiting", "request control", "API protection", "glossary", "Prismatic Platform"]
tags = ["glossary", "performance"]
quality_score = 75
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Throttling - Prismatic Platform"
+++

## Definition & Overview

Throttling is a control mechanism that regulates the rate at which requests, operations, or events are processed within a system. Unlike simple rate limiting which outright rejects excess requests, throttling introduces deliberate delays or queuing to smooth out traffic spikes while still eventually processing all legitimate requests. This distinction makes throttling a more graceful degradation strategy.

In distributed systems like the Prismatic Platform, throttling serves multiple critical purposes: protecting downstream services from overload, ensuring fair resource allocation among tenants, complying with external API rate limits imposed by third-party providers, and maintaining consistent response times under variable load conditions. Without throttling, a sudden burst of OSINT queries could overwhelm external intelligence providers and degrade the entire platform.

Throttling strategies range from simple fixed-window counters to sophisticated token bucket and leaky bucket algorithms, each offering different trade-offs between burst tolerance, fairness, and implementation complexity. The choice of algorithm depends on the specific use case, whether protecting an internal GenServer from message queue overflow or respecting an external API's published rate limits.

## Technical Deep Dive

The two most common throttling algorithms are the **token bucket** and **leaky bucket** patterns. The token bucket allows controlled bursts by accumulating tokens over time up to a maximum capacity, while the leaky bucket enforces a strict constant output rate regardless of input patterns.

```elixir
defmodule PrismaticThrottle.TokenBucket do
  @moduledoc """
  Token bucket throttling implementation using ETS for
  sub-millisecond state lookups and atomic updates.
  """

  use GenServer

  @refill_interval_ms 1_000
  @default_capacity 100
  @default_refill_rate 10

  defstruct [:table, :capacity, :refill_rate]

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    table = :ets.new(:throttle_buckets, [:set, :public, :named_table,
                                          write_concurrency: true,
                                          read_concurrency: true])
    capacity = Keyword.get(opts, :capacity, @default_capacity)
    refill_rate = Keyword.get(opts, :refill_rate, @default_refill_rate)

    schedule_refill()

    {:ok, %__MODULE__{table: table, capacity: capacity, refill_rate: refill_rate}}
  end

  @spec acquire(String.t(), pos_integer()) :: {:ok, non_neg_integer()} | {:error, :throttled}
  def acquire(key, cost \\ 1) do
    case :ets.lookup(:throttle_buckets, key) do
      [{^key, tokens, _last_refill}] when tokens >= cost ->
        :ets.update_counter(:throttle_buckets, key, {2, -cost})
        {:ok, tokens - cost}

      [{^key, _tokens, _last_refill}] ->
        {:error, :throttled}

      [] ->
        capacity = @default_capacity
        :ets.insert(:throttle_buckets, {key, capacity - cost, System.monotonic_time(:millisecond)})
        {:ok, capacity - cost}
    end
  end

  @impl true
  def handle_info(:refill, %{capacity: capacity, refill_rate: rate} = state) do
    :ets.foldl(fn {key, tokens, last_refill}, _acc ->
      new_tokens = min(tokens + rate, capacity)
      :ets.insert(:throttle_buckets, {key, new_tokens, last_refill})
    end, nil, :throttle_buckets)

    schedule_refill()
    {:noreply, state}
  end

  defp schedule_refill do
    Process.send_after(self(), :refill, @refill_interval_ms)
  end
end
```

For external API throttling, the platform uses per-provider rate tracking that respects published limits. Each OSINT tool adapter declares its rate constraints in the tool configuration, and the throttle layer enforces them automatically across all concurrent requests.

Backpressure-based throttling integrates with OTP's GenServer mailbox monitoring. When a process mailbox exceeds a configurable threshold, upstream producers are signaled to slow down rather than continuing to enqueue messages that will only increase latency.

## Architecture & Implementation

The Prismatic Platform implements throttling at three distinct layers, each serving a different architectural purpose:

**Edge Layer**: The Phoenix endpoint applies per-IP and per-API-key throttling using Plug-based middleware. This protects the entire application from external abuse before requests reach business logic. The throttle state is stored in ETS for sub-millisecond lookups, with configurable windows per route group.

**Service Layer**: Internal GenServer-to-GenServer communication uses demand-driven throttling inspired by GenStage. When the OSINT ToolRegistry dispatches concurrent tool executions, it maintains a bounded concurrency pool that prevents any single category from monopolizing system resources.

**External Layer**: Each OSINT adapter that communicates with third-party APIs (Shodan, VirusTotal, Censys) has provider-specific throttle configuration baked into its `register_tool/1` metadata. The throttle coordinator reads these declarations and enforces per-provider limits globally, even when multiple users trigger the same adapter simultaneously.

```elixir
# Tool registration with throttle metadata
register_tool(%{
  slug: "shodan-search",
  name: "Shodan Internet Search",
  category: :global,
  throttle: %{
    max_requests_per_second: 1,
    max_requests_per_minute: 30,
    burst_allowance: 3
  }
})
```

## Usage in Prismatic Platform

Throttling permeates the Prismatic Platform's operational architecture. The OSINT toolbox, which exposes 127 self-registering intelligence adapters, relies heavily on throttling to manage interactions with rate-limited external APIs. Without coordinated throttling, concurrent user sessions could quickly exhaust API quotas.

```elixir
defmodule PrismaticOsintCore.ThrottleCoordinator do
  @moduledoc """
  Coordinates throttle enforcement across all OSINT tool
  adapters, respecting per-provider rate limits.
  """

  def execute_with_throttle(tool_slug, params) do
    with {:ok, tool} <- PrismaticOsintCore.ToolRegistry.get_tool(tool_slug),
         {:ok, _remaining} <- PrismaticThrottle.TokenBucket.acquire(tool_slug) do
      tool.module.run(params)
    else
      {:error, :throttled} ->
        {:error, :rate_limited, "Provider rate limit reached. Retry after cooldown."}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
```

The DD pipeline's Scheduler also uses throttling when performing periodic fetches from Czech registry sources (ARES, Justice, Commercial Register). Each source group has configurable fetch intervals (1h to 168h), and the scheduler enforces these intervals as a form of temporal throttling to prevent overwhelming government data sources.

The PrismaticAPI gateway on port 4004 applies per-endpoint throttling that maps to the underlying module's computational cost. Lightweight lookups get generous limits, while expensive operations like full attack surface discovery via Prismatic Perimeter receive stricter throttling.

## Cross-References

- [Rate Limiting](@/glossary/rate-limiting.md) - Related request control mechanism
- [Circuit Breaker](@/glossary/circuit-breaker.md) - Failure-based traffic control
- [Backpressure](@/glossary/backpressure.md) - Demand-driven flow control
- **TTL** - Time-based expiry used in throttle windows
- [ETS](@/glossary/ets.md) - Storage backend for throttle state

---
**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
