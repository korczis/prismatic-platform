+++
title = "Testing Integration Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/testing-integration-patterns.md"
provider = "any"
variables = ["customization_notes", "domain_name", "email_address", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 12282
use_cases = ["Code snippet integration", "Reusable component", "Data visualization", "Elixir module generation", "Test pattern reference"]
related_prompts = ["chatgpt-integration-patterns", "storage-testing-patterns", "testing-patterns", "cross-domain-integration-patterns", "development-coordination-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Overview

This fragment provides comprehensive testing strategies for cross-domain integration in the
Prismatic Platform. It covers end-to-end workflows, contract testing between domains, performance
testing across components, and chaos engineering patterns for resilience validation.

## Test Architecture Foundation

### 1. **Cross-Domain Test Framework**

Base framework for integration testing across storage, web, and analytics domains.

```elixir
defmodule PrismaticPlatform.TestFramework do
  @moduledoc """
  Comprehensive testing framework for cross-domain integration testing.
  Provides utilities for setup, coordination, and validation across domains.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      use ExUnit.Case
      import PrismaticPlatform.TestFramework
      import Phoenix.LiveViewTest
      import Phoenix.ConnTest

      alias PrismaticStorage
      alias Prismatic.PubSub
      alias PrismaticPlatform.TestSupport.{DataFactory, MetricsCollector, EventTracker}

      @endpoint PrismaticWebWeb.Endpoint
    end
  end

  @doc """
  Sets up complete test environment with all domains initialized.
  """
  def setup_cross_domain_test(context \\ %{}) do
    # Start test registry for process isolation
    start_supervised!({Registry, keys: :unique, name: PrismaticTest.Registry})

    # Initialize storage adapters for testing
    storage_config = setup_test_storage_adapters()

    # Setup analytics collection
    analytics_pid = start_supervised!({PrismaticStorage.Analytics, test_mode: true})

    # Setup event tracking
    event_tracker = start_supervised!({PrismaticPlatform.TestSupport.EventTracker, []})

    # Setup PubSub for real-time testing
    pubsub_pid = start_supervised!({Phoenix.PubSub, name: PrismaticTest.PubSub})

    # Setup telemetry test handler
    telemetry_handler_id = "test-telemetry-#{:erlang.unique_integer()}"
    :telemetry.attach_many(
      telemetry_handler_id,
      [
        [:prismatic_storage, :operation, :start],
        [:prismatic_storage, :operation, :stop],
        [:prismatic_storage, :operation, :exception],
        [:prismatic_web, :request, :start],
        [:prismatic_web, :request, :stop],
        [:prismatic_analytics, :metric, :collected]
      ],
      &PrismaticPlatform.TestSupport.EventTracker.handle_telemetry/4,
      %{tracker_pid: event_tracker}
    )

    on_exit(fn ->
      :telemetry.detach(telemetry_handler_id)
    end)

    Map.merge(context, %{
      storage_config: storage_config,
      analytics_pid: analytics_pid,
      event_tracker: event_tracker,
      pubsub_pid: pubsub_pid,
      telemetry_handler_id: telemetry_handler_id
    })
  end

  @doc """
  Setup test storage adapters with isolated configurations.
  """
  def setup_test_storage_adapters do
    # ETS test adapter with isolated table
    ets_table = :"test_ets_#{:erlang.unique_integer()}"
    :ets.new(ets_table, [:named_table, :public, :set])

    # Test database adapter (using sandbox)
    Ecto.Adapters.SQL.Sandbox.mode(PrismaticStorage.TestRepo, :manual)
    {:ok, _} = Ecto.Adapters.SQL.Sandbox.start_owner(PrismaticStorage.TestRepo, shared: true)

    # In-memory test configurations
    %{
      ets_cache: {PrismaticStorageEts, table: ets_table},
      test_db: {PrismaticStorageEcto, repo: PrismaticStorage.TestRepo},
      mock_search: {PrismaticPlatform.TestSupport.MockSearchAdapter, []}
    }
  end

  @doc """
  Asserts that cross-domain events occur in expected sequence with correlation.
  """
  def assert_cross_domain_event_sequence(event_tracker, expected_events, timeout \\ 5000) do
    start_time = System.monotonic_time(:millisecond)

    events = collect_events_until_complete(event_tracker, expected_events, start_time, timeout)

    assert length(events) == length(expected_events),
           "Expected #{length(expected_events)} events, got #{length(events)}: #{inspect(events)}"

    # Verify event sequence and correlation
    events
    |> Enum.zip(expected_events)
    |> Enum.each(fn {actual_event, expected_pattern} ->
      assert_event_matches_pattern(actual_event, expected_pattern)
    end)

    # Verify correlation IDs are consistent across domains
    correlation_ids = Enum.map(events, &extract_correlation_id/1)
    unique_correlation_ids = Enum.uniq(correlation_ids)

    assert length(unique_correlation_ids) <= 1,
           "Events should share correlation ID, found: #{inspect(unique_correlation_ids)}"

    events
  end

  @doc """
  Measures end-to-end latency across domains for performance testing.
  """
  def measure_cross_domain_latency(operation_fun, expected_events) do
    event_tracker = start_supervised!({PrismaticPlatform.TestSupport.EventTracker, []})

    start_time = System.monotonic_time(:microsecond)
    result = operation_fun.()
    end_time = System.monotonic_time(:microsecond)

    # Wait for all expected events
    :timer.sleep(100) # Small buffer for async events
    events = PrismaticPlatform.TestSupport.EventTracker.get_events(event_tracker)

    # Calculate domain-specific latencies
    domain_latencies = calculate_domain_latencies(events)

    %{
      total_latency_us: end_time - start_time,
      result: result,
      events: events,
      domain_latencies: domain_latencies,
      event_count: length(events)
    }
  end

  @doc """
  Verifies data consistency across multiple storage adapters.
  """
  def assert_cross_adapter_consistency(key, expected_value, adapters, opts \\ []) do
    correlation_id = Keyword.get(opts, :correlation_id, generate_correlation_id())
    timeout = Keyword.get(opts, :timeout, 5000)

    # Fetch from all adapters concurrently
    tasks = Enum.map(adapters, fn adapter ->
      Task.async(fn ->
        case PrismaticStorage.get(adapter, key, correlation_id: correlation_id) do
          {:ok, value} -> {adapter, :ok, value}
          {:error, reason} -> {adapter, :error, reason}
        end
      end)
    end)

    results = Task.await_many(tasks, timeout)

    # Verify all successful reads have consistent values
    successful_reads = Enum.filter(results, fn {_adapter, status, _value} -> status == :ok end)

    assert length(successful_reads) > 0,
           "No adapters successfully read the value"

    values = Enum.map(successful_reads, fn {_adapter, _status, value} -> value end)
    unique_values = Enum.uniq(values)

    assert length(unique_values) == 1,
           "Inconsistent values across adapters: #{inspect(Enum.zip(successful_reads, values))}"

    assert hd(unique_values) == expected_value,
           "Read value #{inspect(hd(unique_values))} doesn't match expected #{inspect(expected_value)}"

    results
  end

  defp collect_events_until_complete(event_tracker, expected_events, start_time, timeout) do
    current_time = System.monotonic_time(:millisecond)

    if current_time - start_time > timeout do
      events = PrismaticPlatform.TestSupport.EventTracker.get_events(event_tracker)
      raise "Timeout waiting for events. Expected #{length(expected_events)}, got #{length(events)}: #{inspect(events)}"
    end

    events = PrismaticPlatform.TestSupport.EventTracker.get_events(event_tracker)

    if length(events) >= length(expected_events) do
      Enum.take(events, length(expected_events))
    else
      :timer.sleep(50)
      collect_events_until_complete(event_tracker, expected_events, start_time, timeout)
    end
  end

  defp assert_event_matches_pattern({event_name, _measurements, metadata}, expected_pattern) do
    case expected_pattern do
      {expected_domain, expected_operation} ->
        assert extract_domain_from_event(event_name) == expected_domain
        assert metadata[:operation] == expected_operation

      {expected_domain, expected_operation, metadata_assertions} ->
        assert extract_domain_from_event(event_name) == expected_domain
        assert metadata[:operation] == expected_operation

        Enum.each(metadata_assertions, fn {key, expected_value} ->
          assert metadata[key] == expected_value,
                 "Expected metadata.#{key} to be #{inspect(expected_value)}, got #{inspect(metadata[key])}"
        end)

      event_name_pattern when is_list(event_name_pattern) ->
        assert event_name == event_name_pattern
    end
  end

  defp extract_correlation_id({_event_name, _measurements, metadata}) do
    metadata[:correlation_id]
  end

  defp extract_domain_from_event([:prismatic_storage | _]), do: :storage
  defp extract_domain_from_event([:prismatic_web | _]), do: :web
  defp extract_domain_from_event([:prismatic_analytics | _]), do: :analytics
  defp extract_domain_from_event(_), do: :unknown

  defp calculate_domain_latencies(events) do
    events
    |> Enum.group_by(fn {event_name, _measurements, _metadata} ->
      extract_domain_from_event(event_name)
    end)
    |> Enum.map(fn {domain, domain_events} ->
      latencies = Enum.map(domain_events, fn {_event_name, measurements, _metadata} ->
        measurements[:duration] || 0
      end)

      {domain, %{
        count: length(domain_events),
        total_latency_us: Enum.sum(latencies),
        avg_latency_us: if(length(latencies) > 0, do: Enum.sum(latencies) / length(latencies), else: 0),
        max_latency_us: if(length(latencies) > 0, do: Enum.max(latencies), else: 0)
      }}
    end)
    |> Enum.into(%{})
  end

  defp generate_correlation_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end
end
```

### 2. **Event Tracking Support Module**

Helper module for tracking and verifying cross-domain events during tests.

```elixir
defmodule PrismaticPlatform.TestSupport.EventTracker do
  @moduledoc """
  Tracks telemetry events during tests for verification and analysis.
  """

  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts)
  end

  def init(_opts) do
    {:ok, %{events: [], start_time: System.monotonic_time(:microsecond)}}
  end

  def handle_telemetry(event_name, measurements, metadata, %{tracker_pid: pid}) do
    GenServer.cast(pid, {:record_event, event_name, measurements, metadata})
  end

  def handle_cast({:record_event, event_name, measurements, metadata}, state) do
    timestamp = System.monotonic_time(:microsecond)
    relative_time = timestamp - state.start_time

    event = {event_name, Map.put(measurements, :relative_time_us, relative_time), metadata}
    new_events = [event | state.events]

    {:noreply, %{state | events: new_events}}
  end

  def handle_call(:get_events, _from, state) do
    # Return events in chronological order
    events = Enum.reverse(state.events)
    {:reply, events, state}
  end

  def handle_call(:clear_events, _from, state) do
    {:reply, :ok, %{state | events: [], start_time: System.monotonic_time(:microsecond)}}
  end

  def get_events(pid) do
    GenServer.call(pid, :get_events)
  end

  def clear_events(pid) do
    GenServer.call(pid, :clear_events)
  end

  def filter_events(pid, filter_fun) do
    pid
    |> get_events()
    |> Enum.filter(filter_fun)
  end

  def get_events_for_domain(pid, domain) do
    filter_events(pid, fn {event_name, _measurements, _metadata} ->
      case event_name do
        [^domain | _] -> true
        _ -> false
      end
    end)
  end

  def get_events_with_correlation_id(pid, correlation_id) do
    filter_events(pid, fn {_event_name, _measurements, metadata} ->
      metadata[:correlation_id] == correlation_id
    end)
  end
end
```

## Contract Testing Between Domains

### 3. **Domain Contract Tests**

Ensure consistent interfaces between domains using contract testing.

```elixir
defmodule PrismaticPlatform.ContractTest do
  @moduledoc """
  Contract tests ensuring consistent interfaces between domains.
  """

  use PrismaticPlatform.TestFramework

  describe "Storage → Analytics Contract" do
    test "storage operations generate expected analytics events", context do
      correlation_id = "contract-test-#{:erlang.unique_integer()}"

      # Execute storage operation
      {:ok, _} = PrismaticStorage.put(:ets_cache, "test_key", "test_value",
        correlation_id: correlation_id)

      # Verify analytics received expected events
      expected_events = [
        [:prismatic_storage, :operation, :start],
        [:prismatic_storage, :operation, :stop]
      ]

      events = assert_cross_domain_event_sequence(context.event_tracker, expected_events)

      # Verify analytics-specific contract requirements
      start_event = Enum.find(events, fn {event_name, _, _} ->
        event_name == [:prismatic_storage, :operation, :start]
      end)

      stop_event = Enum.find(events, fn {event_name, _, _} ->
        event_name == [:prismatic_storage, :operation, :stop]
      end)

      {_, _, start_metadata} = start_event
      {_, stop_measurements, stop_metadata} = stop_event

      # Contract: Start event must include adapter, operation, and key
      assert start_metadata[:adapter] == :ets_cache
      assert start_metadata[:operation] == :put
      assert start_metadata[:key] == "test_key"
      assert start_metadata[:correlation_id] == correlation_id

      # Contract: Stop event must include duration and result
      assert is_integer(stop_measurements[:duration])
      assert stop_measurements[:duration] > 0
      assert stop_metadata[:correlation_id] == correlation_id
    end

    test "storage health checks generate analytics health events", context do
      correlation_id = "health-test-#{:erlang.unique_integer()}"

      # Execute health check
      {:ok, status} = PrismaticStorage.health_check(:ets_cache, correlation_id: correlation_id)

      # Verify health event structure
      health_events = PrismaticPlatform.TestSupport.EventTracker.filter_events(
        context.event_tracker,
        fn {event_name, _measurements, metadata} ->
          event_name == [:prismatic_storage, :adapter, :health_check] and
          metadata[:correlation_id] == correlation_id
        end
      )

      assert length(health_events) == 1

      {_, measurements, metadata} = hd(health_events)

      # Contract: Health event must include duration, healthy status, and details
      assert is_integer(measurements[:duration])
      assert is_boolean(measurements[:healthy])
      assert metadata[:adapter] == :ets_cache
      assert metadata[:status] in [:healthy, :degraded, :unhealthy]
      assert is_map(metadata[:details])
    end
  end

  describe "Analytics → Web Contract" do
    test "analytics metrics generate web dashboard events", context do
      correlation_id = "analytics-web-#{:erlang.unique_integer()}"

      # Subscribe to web domain events
      Phoenix.PubSub.subscribe(PrismaticTest.PubSub, "domain:web")

      # Trigger analytics collection
      PrismaticStorage.Analytics.collect_metrics(:ets_cache, correlation_id: correlation_id)

      # Verify web received dashboard update
      assert_receive {:metric_update, metric_data}, 5000

      # Contract: Metric update must include specific fields
      assert metric_data[:type] == :metric_update
      assert is_binary(metric_data[:correlation_id])
      assert %DateTime{} = metric_data[:timestamp]
      assert is_map(metric_data[:value]) or is_number(metric_data[:value])
    end

    test "analytics aggregation triggers web real-time updates", context do
      correlation_id = "aggregation-test-#{:erlang.unique_integer()}"

      # Subscribe to web chart updates
      Phoenix.PubSub.subscribe(PrismaticTest.PubSub, "charts:operations")

      # Trigger analytics aggregation
      :telemetry.execute(
        [:prismatic_analytics, :aggregation, :completed],
        %{aggregated_count: 1500, processing_time_ms: 250},
        %{type: :operations_per_second, correlation_id: correlation_id}
      )

      # Verify web received chart update
      assert_receive {:chart_update, "operations", chart_data}, 5000

      # Contract: Chart update must be Chart.js compatible
      assert is_map(chart_data)
      assert is_list(chart_data[:data]) or is_map(chart_data[:data])
      assert chart_data[:correlation_id] == correlation_id
    end
  end

  describe "Web → Storage Contract" do
    test "web requests generate storage telemetry with correlation", context do
      correlation_id = "web-storage-#{:erlang.unique_integer()}"

      # Simulate web request that triggers storage operation
      conn = build_conn()
        |> put_req_header("x-correlation-id", correlation_id)
        |> get("/api/adapters/ets_cache/health")

      assert response(conn, 200)

      # Verify storage operations were correlated
      storage_events = PrismaticPlatform.TestSupport.EventTracker.get_events_with_correlation_id(
        context.event_tracker,
        correlation_id
      )

      assert length(storage_events) > 0

      # Contract: All storage events must maintain correlation ID
      Enum.each(storage_events, fn {_event_name, _measurements, metadata} ->
        assert metadata[:correlation_id] == correlation_id
      end)
    end

    test "web form submissions trigger cross-domain workflows", context do
      correlation_id = "form-submission-#{:erlang.unique_integer()}"

      # Simulate adapter configuration form submission
      conn = build_conn()
        |> put_req_header("x-correlation-id", correlation_id)
        |> post("/api/adapters", %{
          "adapter" => %{
            "name" => "test_adapter",
            "type" => "ets",
            "config" => %{"table_name" => "test_table"}
          }
        })

      assert response(conn, 201)

      # Verify workflow events across domains
      events = PrismaticPlatform.TestSupport.EventTracker.get_events_with_correlation_id(
        context.event_tracker,
        correlation_id
      )

      # Contract: Form submission should trigger storage validation and analytics tracking
      domain_events = Enum.group_by(events, fn {event_name, _, _} ->
        case event_name do
          [:prismatic_storage | _] -> :storage
          [:prismatic_web | _] -> :web
          [:prismatic_analytics | _] -> :analytics
          _ -> :other
        end
      end)

      assert Map.has_key?(domain_events, :storage), "Storage events missing"
      assert Map.has_key?(domain_events, :web), "Web events missing"
    end
  end
end
```

## End-to-End Workflow Testing

### 4. **Complete Integration Workflows**

Test entire user workflows spanning multiple domains.

```elixir
defmodule PrismaticPlatform.E2EWorkflowTest do
  @moduledoc """
  End-to-end workflow testing across all domains.
  """

  use PrismaticPlatform.TestFramework
  import Phoenix.LiveViewTest

  describe "Data Migration Workflow" do
    test "complete migration from ETS to database with monitoring", context do
      correlation_id = "migration-e2e-#{:erlang.unique_integer()}"

      # Step 1: Populate source adapter with test data
      test_data = %{
        "user:1" => %{name: "Alice", email: "alice@example.com"},
        "user:2" => %{name: "Bob", email: "bob@example.com"},
        "user:3" => %{name: "Carol", email: "carol@example.com"}
      }

      Enum.each(test_data, fn {key, value} ->
        {:ok, _} = PrismaticStorage.put(:ets_cache, key, value, correlation_id: correlation_id)
      end)

      # Step 2: Start migration via web interface
      {:ok, live_view, _html} = live(build_conn(), "/migrations/new")

      # Fill migration form
      live_view
      |> form("#migration-form", migration: %{
        source_adapter: "ets_cache",
        target_adapter: "test_db",
        query: "all"
      })
      |> render_submit()

      # Verify migration started
      assert_receive {:live_redirect, %{to: "/migrations/" <> migration_id}}, 5000

      # Step 3: Monitor migration progress
      {:ok, migration_view, _html} = live(build_conn(), "/migrations/#{migration_id}")

      # Wait for migration completion
      assert_receive_migration_completion(migration_view, 30_000)

      # Step 4: Verify data integrity across adapters
      Enum.each(test_data, fn {key, expected_value} ->
        assert_cross_adapter_consistency(key, expected_value,
          [:ets_cache, :test_db], correlation_id: correlation_id)
      end)

      # Step 5: Verify analytics tracked the migration
      migration_events = PrismaticPlatform.TestSupport.EventTracker.filter_events(
        context.event_tracker,
        fn {event_name, _measurements, metadata} ->
          String.starts_with?(to_string(List.last(event_name)), "migration") and
          metadata[:correlation_id] == correlation_id
        end
      )

      assert length(migration_events) >= 3 # start, progress, stop events

      # Step 6: Verify web dashboard shows updated metrics
      {:ok, dashboard_view, html} = live(build_conn(), "/dashboard")

      assert html =~ "Migration Completed"
      assert html =~ "3 items migrated"
    end

    defp assert_receive_migration_completion(live_view, timeout) do
      start_time = System.monotonic_time(:millisecond)
      wait_for_migration_completion(live_view, start_time, timeout)
    end

    defp wait_for_migration_completion(live_view, start_time, timeout) do
      current_time = System.monotonic_time(:millisecond)

      if current_time - start_time > timeout do
        flunk("Migration did not complete within timeout")
      end

      html = render(live_view)

      if html =~ "Migration Status: Completed" do
        :ok
      else
        :timer.sleep(500)
        wait_for_migration_completion(live_view, start_time, timeout)
      end
    end
  end

  describe "Real-time Dashboard Workflow" do
    test "dashboard updates reflect cross-domain operations in real-time", context do
      correlation_id = "dashboard-e2e-#{:erlang.unique_integer()}"

      # Step 1: Connect to live dashboard
      {:ok, dashboard_view, initial_html} = live(build_conn(), "/dashboard")

      # Verify initial state
      assert initial_html =~ "Operations/sec"
      assert initial_html =~ "System Health"

      # Step 2: Perform storage operations that should update dashboard
      operations = [
        {:put, "key1", "value1"},
        {:put, "key2", "value2"},
        {:get, "key1", nil},
        {:delete, "key2", nil}
      ]

      Enum.each(operations, fn {op, key, value} ->
        case op do
          :put -> PrismaticStorage.put(:ets_cache, key, value, correlation_id: correlation_id)
          :get -> PrismaticStorage.get(:ets_cache, key, correlation_id: correlation_id)
          :delete -> PrismaticStorage.delete(:ets_cache, key, correlation_id: correlation_id)
        end

        :timer.sleep(100) # Small delay between operations
      end)

      # Step 3: Verify dashboard receives real-time updates
      :timer.sleep(2000) # Allow time for aggregation and updates

      updated_html = render(dashboard_view)

      # Verify operations count increased
      assert updated_html =~ ~r/\d+ operations/
      assert updated_html =~ "ETS Cache: Healthy"

      # Step 4: Verify chart data updates via JavaScript hooks
      assert_push_event(dashboard_view, "update_operations", %{operations: ops_count})
      assert is_integer(ops_count)
      assert ops_count >= 4 # At least the operations we performed

      # Step 5: Verify analytics metrics are reflected
      analytics_events = PrismaticPlatform.TestSupport.EventTracker.filter_events(
        context.event_tracker,
        fn {event_name, _measurements, metadata} ->
          event_name == [:prismatic_analytics, :metric, :collected] and
          metadata[:correlation_id] == correlation_id
        end
      )

      assert length(analytics_events) > 0
    end
  end

  describe "Error Handling Workflow" do
    test "cross-domain error propagation and recovery", context do
      correlation_id = "error-handling-#{:erlang.unique_integer()}"

      # Step 1: Simulate adapter failure
      # For testing, we'll trigger an operation on a non-existent adapter
      {:error, reason} = PrismaticStorage.get(:non_existent_adapter, "test_key",
        correlation_id: correlation_id)

      assert reason in [:adapter_not_found, :adapter_unavailable]

      # Step 2: Verify error events are properly tracked
      error_events = PrismaticPlatform.TestSupport.EventTracker.filter_events(
        context.event_tracker,
        fn {event_name, _measurements, metadata} ->
          event_name == [:prismatic_storage, :operation, :exception] and
          metadata[:correlation_id] == correlation_id
        end
      )

      assert length(error_events) > 0

      # Step 3: Verify web interface shows error state
      {:ok, dashboard_view, html} = live(build_conn(), "/dashboard")

      # Should show degraded health or error indicators
      assert html =~ ~r/(Error|Degraded|Unhealthy)/

      # Step 4: Verify analytics tracks error metrics
      # Error rate should be reflected in analytics
      :timer.sleep(1000)

      error_metrics = PrismaticStorage.Analytics.get_error_rate(:non_existent_adapter)
      assert error_metrics > 0

      # Step 5: Verify recovery when adapter becomes available again
      # Simulate adapter recovery by using working adapter
      {:ok, _} = PrismaticStorage.put(:ets_cache, "recovery_test", "recovered",
        correlation_id: correlation_id)

      # Wait for health to recover
      :timer.sleep(2000)

      updated_html = render(dashboard_view)
      # Should show improved health status
      assert updated_html =~ ~r/(Healthy|Operational)/
    end
  end
end
```

## Performance Testing Across Components

### 5. **Cross-Domain Performance Testing**

Measure and validate performance characteristics across all domains.

```elixir
defmodule PrismaticPlatform.PerformanceTest do
  @moduledoc """
  Performance testing across domains with benchmarking and regression detection.
  """

  use PrismaticPlatform.TestFramework
  alias PrismaticPlatform.TestSupport.PerformanceBenchmark

  @moduletag :performance

  describe "Cross-Domain Latency Benchmarks" do
    test "storage → analytics → web latency chain", context do
      correlation_id = "perf-latency-#{:erlang.unique_integer()}"

      # Benchmark complete cross-domain operation chain
      benchmark_result = measure_cross_domain_latency(
        fn ->
          # Storage operation
          {:ok, _} = PrismaticStorage.put(:ets_cache, "perf_test", "data",
            correlation_id: correlation_id)

          # Analytics collection (triggered by telemetry)
          :timer.sleep(50) # Allow analytics processing

          # Web dashboard update (should be triggered by analytics)
          :timer.sleep(50) # Allow web update propagation

          :ok
        end,
        [
          {:storage, :put},
          {:analytics, :metric_collected},
          {:web, :dashboard_updated}
        ]
      )

      # Assert performance requirements
      assert benchmark_result.total_latency_us < 100_000, # 100ms total
        "Cross-domain operation took #{benchmark_result.total_latency_us}μs, exceeding 100ms limit"

      # Verify domain-specific latencies
      storage_latency = benchmark_result.domain_latencies[:storage][:avg_latency_us]
      analytics_latency = benchmark_result.domain_latencies[:analytics][:avg_latency_us]

      assert storage_latency < 10_000, # 10ms for storage
        "Storage latency #{storage_latency}μs exceeds 10ms limit"

      assert analytics_latency < 50_000, # 50ms for analytics
        "Analytics latency #{analytics_latency}μs exceeds 50ms limit"

      # Log performance metrics for monitoring
      PerformanceBenchmark.record_benchmark("cross_domain_latency", benchmark_result)
    end

    test "concurrent cross-domain operations performance", context do
      correlation_id = "perf-concurrent-#{:erlang.unique_integer()}"
      operation_count = 100

      # Benchmark concurrent operations
      start_time = System.monotonic_time(:microsecond)

      tasks = Enum.map(1..operation_count, fn i ->
        Task.async(fn ->
          key = "concurrent_key_#{i}"
          value = "concurrent_value_#{i}"

          result = PrismaticStorage.put(:ets_cache, key, value,
            correlation_id: "#{correlation_id}_#{i}")

          # Verify immediate read consistency
          {:ok, read_value} = PrismaticStorage.get(:ets_cache, key,
            correlation_id: "#{correlation_id}_#{i}")

          assert read_value == value
          result
        end)
      end)

      results = Task.await_many(tasks, 30_000)
      end_time = System.monotonic_time(:microsecond)

      # Verify all operations succeeded
      successful_operations = Enum.count(results, fn
        {:ok, _} -> true
        _ -> false
      end)

      assert successful_operations == operation_count,
        "Only #{successful_operations}/#{operation_count} operations succeeded"

      # Calculate throughput metrics
      total_time_ms = (end_time - start_time) / 1000
      throughput_ops_per_sec = operation_count / (total_time_ms / 1000)

      assert throughput_ops_per_sec > 1000,
        "Throughput #{throughput_ops_per_sec} ops/sec below minimum 1000 ops/sec"

      # Verify analytics captured all operations
      :timer.sleep(1000) # Allow analytics processing

      analytics_events = PrismaticPlatform.TestSupport.EventTracker.filter_events(
        context.event_tracker,
        fn {event_name, _measurements, metadata} ->
          event_name == [:prismatic_storage, :operation, :stop] and
          String.starts_with?(metadata[:correlation_id] || "", correlation_id)
        end
      )

      assert length(analytics_events) >= operation_count * 2, # put + get operations
        "Analytics missed operations: expected >= #{operation_count * 2}, got #{length(analytics_events)}"

      PerformanceBenchmark.record_benchmark("concurrent_operations", %{
        operation_count: operation_count,
        total_time_ms: total_time_ms,
        throughput_ops_per_sec: throughput_ops_per_sec,
        successful_operations: successful_operations
      })
    end
  end

  describe "Memory and Resource Usage" do
    test "memory usage during large cross-domain workflow", context do
      correlation_id = "perf-memory-#{:erlang.unique_integer()}"

      # Baseline memory measurement
      baseline_memory = :erlang.memory(:total)

      # Execute large workflow with memory monitoring
      large_dataset = generate_large_dataset(10_000)

      memory_samples = []

      Enum.each(large_dataset, fn {key, value} ->
        PrismaticStorage.put(:ets_cache, key, value, correlation_id: correlation_id)

        # Sample memory every 100 operations
        if rem(String.to_integer(String.slice(key, -4..-1)), 100) == 0 do
          current_memory = :erlang.memory(:total)
          memory_samples = [current_memory | memory_samples]
        end
      end)

      # Final memory measurement
      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - baseline_memory

      # Verify memory growth is reasonable
      max_expected_growth = 100 * 1024 * 1024 # 100MB
      assert memory_growth < max_expected_growth,
        "Memory growth #{memory_growth} bytes exceeds limit #{max_expected_growth}"

      # Verify analytics doesn't cause memory leaks
      :timer.sleep(2000) # Allow analytics processing

      post_analytics_memory = :erlang.memory(:total)
      analytics_overhead = post_analytics_memory - final_memory

      max_analytics_overhead = 10 * 1024 * 1024 # 10MB
      assert analytics_overhead < max_analytics_overhead,
        "Analytics memory overhead #{analytics_overhead} bytes exceeds limit #{max_analytics_overhead}"

      PerformanceBenchmark.record_benchmark("memory_usage", %{
        baseline_memory: baseline_memory,
        final_memory: final_memory,
        memory_growth: memory_growth,
        analytics_overhead: analytics_overhead,
        dataset_size: length(large_dataset)
      })
    end

    defp generate_large_dataset(count) do
      Enum.map(1..count, fn i ->
        key = "large_key_#{String.pad_leading(to_string(i), 4, "0")}"
        value = %{
          id: i,
          data: String.duplicate("x", 1000), # 1KB per record
          timestamp: DateTime.utc_now()
        }
        {key, value}
      end)
    end
  end

  describe "Load Testing with Real Web Interface" do
    @tag :load_test
    test "web interface under load with real-time updates", context do
      correlation_id = "load-test-#{:erlang.unique_integer()}"
      concurrent_users = 10
      operations_per_user = 50

      # Start multiple LiveView connections
      live_views = Enum.map(1..concurrent_users, fn user_id ->
        {:ok, live_view, _html} = live(build_conn(), "/dashboard")
        {user_id, live_view}
      end)

      # Generate load with concurrent users performing operations
      user_tasks = Enum.map(live_views, fn {user_id, live_view} ->
        Task.async(fn ->
          user_correlation_id = "#{correlation_id}_user_#{user_id}"

          Enum.map(1..operations_per_user, fn op_id ->
            key = "load_test_user_#{user_id}_op_#{op_id}"
            value = "data_#{user_id}_#{op_id}"

            # Perform storage operation
            result = PrismaticStorage.put(:ets_cache, key, value,
              correlation_id: user_correlation_id)

            # Small delay to simulate realistic user behavior
            :timer.sleep(:rand.uniform(100))

            result
          end)
        end)
      end)

      # Wait for all user tasks to complete
      user_results = Task.await_many(user_tasks, 60_000)

      # Verify all operations succeeded
      total_operations = concurrent_users * operations_per_user
      successful_operations = user_results
        |> List.flatten()
        |> Enum.count(fn
          {:ok, _} -> true
          _ -> false
        end)

      assert successful_operations == total_operations,
        "Load test: #{successful_operations}/#{total_operations} operations succeeded"

      # Verify web interfaces remained responsive
      Enum.each(live_views, fn {_user_id, live_view} ->
        html = render(live_view)
        assert html =~ "Operations/sec"
        assert html =~ ~r/\d+ operations/ # Should show updated count
      end)

      # Verify analytics processed all events
      :timer.sleep(5000) # Allow time for analytics processing

      load_test_events = PrismaticPlatform.TestSupport.EventTracker.filter_events(
        context.event_tracker,
        fn {event_name, _measurements, metadata} ->
          event_name == [:prismatic_storage, :operation, :stop] and
          String.contains?(metadata[:correlation_id] || "", correlation_id)
        end
      )

      assert length(load_test_events) >= total_operations,
        "Analytics processed #{length(load_test_events)}/#{total_operations} events"

      PerformanceBenchmark.record_benchmark("load_test", %{
        concurrent_users: concurrent_users,
        operations_per_user: operations_per_user,
        total_operations: total_operations,
        successful_operations: successful_operations,
        analytics_events_processed: length(load_test_events)
      })
    end
  end
end
```

## Chaos Engineering Patterns

### 6. **Chaos Testing for Resilience**

Test system behavior under various failure conditions.

```elixir
defmodule PrismaticPlatform.ChaosTest do
  @moduledoc """
  Chaos engineering tests for validating system resilience under failure conditions.
  """

  use PrismaticPlatform.TestFramework

  describe "Network Failure Simulation" do
    test "system resilience during adapter network failures", context do
      correlation_id = "chaos-network-#{:erlang.unique_integer()}"

      # Step 1: Establish baseline operations
      baseline_operations = 10

      Enum.each(1..baseline_operations, fn i ->
        {:ok, _} = PrismaticStorage.put(:ets_cache, "baseline_#{i}", "data_#{i}",
          correlation_id: correlation_id)
      end)

      # Verify baseline success
      baseline_events = PrismaticPlatform.TestSupport.EventTracker.filter_events(
        context.event_tracker,
        fn {event_name, _measurements, metadata} ->
          event_name == [:prismatic_storage, :operation, :stop] and
          metadata[:correlation_id] == correlation_id
        end
      )

      assert length(baseline_events) == baseline_operations

      # Step 2: Inject network failures using chaos module
      PrismaticPlatform.TestSupport.ChaosEngine.inject_network_failure(:ets_cache, %{
        failure_rate: 0.5, # 50% failure rate
        duration_ms: 10_000 # 10 seconds
      })

      # Step 3: Continue operations during failure
      chaos_operations = 20

      chaos_results = Enum.map(1..chaos_operations, fn i ->
        result = PrismaticStorage.put(:ets_cache, "chaos_#{i}", "data_#{i}",
          correlation_id: correlation_id)

        :timer.sleep(100) # Spread operations over time
        result
      end)

      # Step 4: Analyze failure handling
      successful_chaos_ops = Enum.count(chaos_results, fn
        {:ok, _} -> true
        _ -> false
      end)

      failed_chaos_ops = chaos_operations - successful_chaos_ops

      # Should have some failures due to chaos injection
      assert failed_chaos_ops > 0, "No failures detected during chaos test"
      assert successful_chaos_ops > 0, "No operations succeeded during chaos test"

      # Step 5: Stop chaos injection and verify recovery
      PrismaticPlatform.TestSupport.ChaosEngine.stop_injection(:ets_cache)

      # Allow system to recover
      :timer.sleep(2000)

      # Step 6: Verify recovery operations
      recovery_operations = 5

      recovery_results = Enum.map(1..recovery_operations, fn i ->
        PrismaticStorage.put(:ets_cache, "recovery_#{i}", "data_#{i}",
          correlation_id: correlation_id)
      end)

      successful_recovery_ops = Enum.count(recovery_results, fn
        {:ok, _} -> true
        _ -> false
      end)

      # Should recover to normal operation
      assert successful_recovery_ops == recovery_operations,
        "Recovery failed: #{successful_recovery_ops}/#{recovery_operations} operations succeeded"

      # Step 7: Verify analytics tracked failures appropriately
      error_events = PrismaticPlatform.TestSupport.EventTracker.filter_events(
        context.event_tracker,
        fn {event_name, _measurements, metadata} ->
          event_name == [:prismatic_storage, :operation, :exception] and
          metadata[:correlation_id] == correlation_id
        end
      )

      assert length(error_events) >= failed_chaos_ops,
        "Analytics should track failure events"
    end
  end

  describe "Memory Pressure Simulation" do
    test "system behavior under memory pressure", context do
      correlation_id = "chaos-memory-#{:erlang.unique_integer()}"

      # Step 1: Baseline memory usage
      baseline_memory = :erlang.memory(:total)

      # Step 2: Create memory pressure
      memory_pressure_data = create_memory_pressure(50_000) # 50MB of data

      # Step 3: Perform operations under memory pressure
      pressure_operations = 100

      pressure_results = Enum.map(1..pressure_operations, fn i ->
        result = PrismaticStorage.put(:ets_cache, "pressure_#{i}", "data_#{i}",
          correlation_id: correlation_id)

        # Check memory periodically
        if rem(i, 10) == 0 do
          current_memory = :erlang.memory(:total)
          if current_memory > baseline_memory * 3 do
            # Trigger garbage collection if memory usage is too high
            :erlang.garbage_collect()
          end
        end

        result
      end)

      # Step 4: Verify operations succeeded despite memory pressure
      successful_pressure_ops = Enum.count(pressure_results, fn
        {:ok, _} -> true
        _ -> false
      end)

      # Should still maintain reasonable success rate under pressure
      success_rate = successful_pressure_ops / pressure_operations
      assert success_rate > 0.8, "Success rate #{success_rate} too low under memory pressure"

      # Step 5: Release memory pressure
      memory_pressure_data = nil
      :erlang.garbage_collect()

      # Step 6: Verify recovery
      :timer.sleep(1000)

      recovery_memory = :erlang.memory(:total)
      memory_recovered = recovery_memory < baseline_memory * 1.5

      assert memory_recovered, "Memory did not recover after pressure release"

      # Clean up
      memory_pressure_data
    end

    defp create_memory_pressure(target_bytes) do
      chunk_size = 1024 * 1024 # 1MB chunks
      chunk_count = div(target_bytes, chunk_size)

      Enum.map(1..chunk_count, fn _i ->
        :crypto.strong_rand_bytes(chunk_size)
      end)
    end
  end

  describe "Cascade Failure Simulation" do
    test "circuit breaker prevents cascade failures", context do
      correlation_id = "chaos-cascade-#{:erlang.unique_integer()}"

      # Step 1: Configure circuit breaker for testing
      {:ok, _pid} = PrismaticPlatform.CircuitBreaker.start_link(
        name: :test_adapter_circuit,
        failure_threshold: 3,
        timeout: 5000
      )

      # Step 2: Simulate adapter failure that would cause cascade
      PrismaticPlatform.TestSupport.ChaosEngine.inject_adapter_failure(:test_db, %{
        failure_mode: :exception,
        duration_ms: 15_000
      })

      # Step 3: Perform operations that would trigger circuit breaker
      circuit_test_results = Enum.map(1..10, fn i ->
        result = PrismaticPlatform.CircuitBreaker.call(
          :test_adapter_circuit,
          :storage,
          :put,
          fn ->
            PrismaticStorage.put(:test_db, "circuit_test_#{i}", "data_#{i}",
              correlation_id: correlation_id)
          end,
          correlation_id: correlation_id
        )

        :timer.sleep(200)
        result
      end)

      # Step 4: Verify circuit breaker activated
      circuit_open_responses = Enum.count(circuit_test_results, fn
        {:error, :circuit_open} -> true
        _ -> false
      end)

      assert circuit_open_responses > 0, "Circuit breaker should have opened"

      # Step 5: Verify other adapters remain functional
      other_adapter_results = Enum.map(1..5, fn i ->
        PrismaticStorage.put(:ets_cache, "other_adapter_#{i}", "data_#{i}",
          correlation_id: correlation_id)
      end)

      successful_other_ops = Enum.count(other_adapter_results, fn
        {:ok, _} -> true
        _ -> false
      end)

      assert successful_other_ops == 5,
        "Other adapters should remain functional during cascade failure"

      # Step 6: Stop failure injection and verify recovery
      PrismaticPlatform.TestSupport.ChaosEngine.stop_injection(:test_db)

      # Wait for circuit breaker timeout
      :timer.sleep(6000)

      # Step 7: Verify circuit breaker recovers
      recovery_result = PrismaticPlatform.CircuitBreaker.call(
        :test_adapter_circuit,
        :storage,
        :put,
        fn ->
          PrismaticStorage.put(:test_db, "recovery_test", "recovery_data",
            correlation_id: correlation_id)
        end,
        correlation_id: correlation_id
      )

      assert match?({:ok, _}, recovery_result), "Circuit breaker should recover"
    end
  end
end
```

### 7. **Chaos Engine Support Module**

Support module for injecting various types of failures during chaos testing.

```elixir
defmodule PrismaticPlatform.TestSupport.ChaosEngine do
  @moduledoc """
  Chaos engineering support for injecting failures during testing.
  """

  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    {:ok, %{active_injections: %{}}}
  end

  @doc """
  Inject network failures for a specific adapter.
  """
  def inject_network_failure(adapter, config) do
    GenServer.call(__MODULE__, {:inject_failure, adapter, :network, config})
  end

  @doc """
  Inject adapter-specific failures.
  """
  def inject_adapter_failure(adapter, config) do
    GenServer.call(__MODULE__, {:inject_failure, adapter, :adapter, config})
  end

  @doc """
  Stop failure injection for a specific adapter.
  """
  def stop_injection(adapter) do
    GenServer.call(__MODULE__, {:stop_injection, adapter})
  end

  @doc """
  Stop all failure injections.
  """
  def stop_all_injections do
    GenServer.call(__MODULE__, :stop_all_injections)
  end

  def handle_call({:inject_failure, adapter, failure_type, config}, _from, state) do
    # Start failure injection process
    injection_config = Map.merge(config, %{
      adapter: adapter,
      failure_type: failure_type,
      start_time: System.monotonic_time(:millisecond)
    })

    # Install failure hook based on type
    case failure_type do
      :network ->
        install_network_failure_hook(adapter, injection_config)
      :adapter ->
        install_adapter_failure_hook(adapter, injection_config)
    end

    new_state = put_in(state.active_injections[adapter], injection_config)

    {:reply, :ok, new_state}
  end

  def handle_call({:stop_injection, adapter}, _from, state) do
    case Map.get(state.active_injections, adapter) do
      nil ->
        {:reply, :not_found, state}

      injection_config ->
        remove_failure_hook(adapter, injection_config)
        new_state = %{state | active_injections: Map.delete(state.active_injections, adapter)}
        {:reply, :ok, new_state}
    end
  end

  def handle_call(:stop_all_injections, _from, state) do
    Enum.each(state.active_injections, fn {adapter, injection_config} ->
      remove_failure_hook(adapter, injection_config)
    end)

    {:reply, :ok, %{state | active_injections: %{}}}
  end

  defp install_network_failure_hook(adapter, config) do
    # Mock network failure by intercepting adapter calls
    failure_rate = Map.get(config, :failure_rate, 0.5)
    duration_ms = Map.get(config, :duration_ms, 10_000)

    # Install telemetry handler that simulates network failures
    :telemetry.attach(
      "chaos-network-#{adapter}",
      [:prismatic_storage, :operation, :start],
      fn _event, _measurements, metadata, _config ->
        if metadata[:adapter] == adapter and should_inject_failure?(failure_rate) do
          # Simulate network timeout or connection refused
          Process.send_after(self(), {:chaos_network_failure, metadata}, 0)
        end
      end,
      config
    )

    # Schedule automatic removal
    Process.send_after(self(), {:remove_injection, adapter}, duration_ms)
  end

  defp install_adapter_failure_hook(adapter, config) do
    failure_mode = Map.get(config, :failure_mode, :timeout)
    duration_ms = Map.get(config, :duration_ms, 10_000)

    # Install hook that causes adapter operations to fail
    :telemetry.attach(
      "chaos-adapter-#{adapter}",
      [:prismatic_storage, :operation, :start],
      fn _event, _measurements, metadata, _config ->
        if metadata[:adapter] == adapter do
          case failure_mode do
            :exception ->
              raise "Chaos injection: Adapter failure"
            :timeout ->
              Process.sleep(30_000) # Simulate timeout
            :connection_refused ->
              throw({:error, :connection_refused})
          end
        end
      end,
      config
    )

    # Schedule automatic removal
    Process.send_after(self(), {:remove_injection, adapter}, duration_ms)
  end

  defp remove_failure_hook(adapter, injection_config) do
    case injection_config.failure_type do
      :network ->
        :telemetry.detach("chaos-network-#{adapter}")
      :adapter ->
        :telemetry.detach("chaos-adapter-#{adapter}")
    end
  end

  defp should_inject_failure?(failure_rate) do
    :rand.uniform() < failure_rate
  end

  def handle_info({:remove_injection, adapter}, state) do
    case Map.get(state.active_injections, adapter) do
      nil ->
        {:noreply, state}

      injection_config ->
        remove_failure_hook(adapter, injection_config)
        new_state = %{state | active_injections: Map.delete(state.active_injections, adapter)}
        {:noreply, new_state}
    end
  end

  def handle_info({:chaos_network_failure, metadata}, state) do
    # Log chaos injection for debugging
    require Logger
    Logger.warning("Chaos injection: Network failure for adapter #{metadata[:adapter]}")
    {:noreply, state}
  end

  def handle_info(_msg, state) do
    {:noreply, state}
  end
end
```

These testing integration patterns provide comprehensive coverage for validating cross-domain
functionality, ensuring consistent behavior between domains, measuring performance characteristics,
and validating resilience under various failure conditions. They form the foundation for maintaining
high quality and reliability in the Prismatic Platform's integrated architecture.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
