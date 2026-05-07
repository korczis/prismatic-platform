defmodule Prismatic.Benchmarks.Suites.MyceliumCommander do
  @moduledoc """
  Comprehensive Benchee benchmark suite for Mycelium Commander operations.

  This suite provides 24 benchmarks covering:
  - Signal propagation and filtering
  - Pattern detection and aggregation
  - Hub registration and node discovery
  - Network routing and load balancing
  - Failover handling and consensus protocols
  - State synchronization and metric aggregation

  ## Usage

      # Run all benchmarks
      Prismatic.Benchmarks.Suites.MyceliumCommander.run()

      # Get benchmark definitions
      Prismatic.Benchmarks.Suites.MyceliumCommander.benchmarks()

      # Get performance thresholds
      Prismatic.Benchmarks.Suites.MyceliumCommander.thresholds()
  """

  require Logger

  @doc """
  Returns the benchmark suite name.
  """
  @spec name() :: String.t()
  def name, do: "mycelium_commander"

  @doc """
  Returns the benchmark descriptions for this suite.
  """
  @spec benchmarks() :: map()
  def benchmarks do
    %{
      # Original 8 benchmarks
      "mycelium_signal_propagate" => fn -> benchmark_signal_propagation() end,
      "mycelium_pattern_detect" => fn -> benchmark_pattern_detection() end,
      "mycelium_event_dispatch" => fn -> benchmark_event_dispatch() end,
      "mycelium_task_coordinate" => fn -> benchmark_task_coordination() end,
      "mycelium_state_snapshot" => fn -> benchmark_state_snapshot() end,
      "mycelium_recovery" => fn -> benchmark_recovery() end,
      "mycelium_broadcast" => fn -> benchmark_broadcast() end,
      "mycelium_subscription" => fn -> benchmark_subscription() end,
      # New 16 benchmarks for 3x coverage
      "mycelium_signal_filter" => fn -> benchmark_signal_filtering() end,
      "mycelium_pattern_aggregate" => fn -> benchmark_pattern_aggregation() end,
      "mycelium_hub_register" => fn -> benchmark_hub_registration() end,
      "mycelium_node_discovery" => fn -> benchmark_node_discovery() end,
      "mycelium_route_calculate" => fn -> benchmark_route_calculation() end,
      "mycelium_load_balance" => fn -> benchmark_load_balancing() end,
      "mycelium_failover" => fn -> benchmark_failover_handling() end,
      "mycelium_consensus" => fn -> benchmark_consensus_protocol() end,
      "mycelium_partition_detect" => fn -> benchmark_partition_detection() end,
      "mycelium_heal_network" => fn -> benchmark_network_healing() end,
      "mycelium_priority_queue" => fn -> benchmark_priority_queuing() end,
      "mycelium_pattern_dedupe" => fn -> benchmark_pattern_deduplication() end,
      "mycelium_signal_compress" => fn -> benchmark_signal_compression() end,
      "mycelium_state_sync" => fn -> benchmark_state_synchronization() end,
      "mycelium_metric_aggregate" => fn -> benchmark_metric_aggregation() end,
      "mycelium_threshold_check" => fn -> benchmark_threshold_checking() end
    }
  end

  @doc """
  Returns performance thresholds for each benchmark (in microseconds).
  """
  @spec thresholds() :: map()
  def thresholds do
    %{
      # Original 8 benchmarks
      "mycelium_signal_propagate" => %{target: 500, warning: 1000, critical: 2000},
      "mycelium_pattern_detect" => %{target: 1000, warning: 2000, critical: 5000},
      "mycelium_event_dispatch" => %{target: 200, warning: 500, critical: 1000},
      "mycelium_task_coordinate" => %{target: 1500, warning: 3000, critical: 6000},
      "mycelium_state_snapshot" => %{target: 2000, warning: 4000, critical: 8000},
      "mycelium_recovery" => %{target: 5000, warning: 10_000, critical: 20_000},
      "mycelium_broadcast" => %{target: 100, warning: 300, critical: 800},
      "mycelium_subscription" => %{target: 50, warning: 150, critical: 500},
      # New 16 benchmarks
      "mycelium_signal_filter" => %{target: 300, warning: 600, critical: 1500},
      "mycelium_pattern_aggregate" => %{target: 800, warning: 1600, critical: 4000},
      "mycelium_hub_register" => %{target: 400, warning: 800, critical: 2000},
      "mycelium_node_discovery" => %{target: 1000, warning: 2000, critical: 5000},
      "mycelium_route_calculate" => %{target: 600, warning: 1200, critical: 3000},
      "mycelium_load_balance" => %{target: 200, warning: 500, critical: 1200},
      "mycelium_failover" => %{target: 3000, warning: 6000, critical: 12_000},
      "mycelium_consensus" => %{target: 2000, warning: 4000, critical: 10_000},
      "mycelium_partition_detect" => %{target: 500, warning: 1000, critical: 2500},
      "mycelium_heal_network" => %{target: 4000, warning: 8000, critical: 15_000},
      "mycelium_priority_queue" => %{target: 100, warning: 250, critical: 600},
      "mycelium_pattern_dedupe" => %{target: 400, warning: 800, critical: 2000},
      "mycelium_signal_compress" => %{target: 150, warning: 400, critical: 1000},
      "mycelium_state_sync" => %{target: 2500, warning: 5000, critical: 10_000},
      "mycelium_metric_aggregate" => %{target: 300, warning: 700, critical: 1800},
      "mycelium_threshold_check" => %{target: 100, warning: 200, critical: 500}
    }
  end

  @doc """
  Run all benchmarks in this suite.

  Note: Requires Benchee to be available (dev/test environments only).
  Returns `{:error, :benchee_not_available}` in production.
  """
  @spec run(keyword()) :: map() | {:error, :benchee_not_available}
  def run(opts \\ []) do
    if Code.ensure_loaded?(Benchee) do
      config = build_config(opts)

      Logger.info("Running Mycelium Commander benchmark suite (24 benchmarks)")

      # Use apply/3 to avoid compile-time warning when Benchee is not available
      apply(Benchee, :run, [benchmarks(), config])
    else
      Logger.warning("Benchee not available - skipping Mycelium Commander benchmarks")
      {:error, :benchee_not_available}
    end
  end

  # Configuration builder
  defp build_config(opts) do
    time = Keyword.get(opts, :time, 3)
    warmup = Keyword.get(opts, :warmup, 1)
    memory_time = Keyword.get(opts, :memory_time, 1)

    [
      time: time,
      warmup: warmup,
      memory_time: memory_time,
      print: [configuration: false, benchmarking: false],
      formatters: []
    ]
  end

  # ============================================================================
  # Original 8 benchmark implementations
  # ============================================================================

  defp benchmark_signal_propagation do
    signal = %{
      id: generate_uuid(),
      type: :data_update,
      source: "node_1",
      payload: %{key: "test", value: :rand.uniform(1000)},
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    propagate_signal(signal, 5)
  end

  defp benchmark_pattern_detection do
    events = generate_events(50)

    patterns = [
      %{type: :sequence, match: [:event_a, :event_b, :event_c]},
      %{type: :frequency, match: :event_a, threshold: 10},
      %{type: :anomaly, baseline: 100, deviation: 2.0}
    ]

    detect_patterns(events, patterns)
  end

  defp benchmark_event_dispatch do
    event = %{
      type: :user_action,
      data: %{action: "click", target: "button_1"},
      metadata: %{session_id: generate_uuid()}
    }

    dispatch_event(event, [:logger, :analytics, :metrics])
  end

  defp benchmark_task_coordination do
    tasks = generate_tasks(10)
    coordinate_tasks(tasks)
  end

  defp benchmark_state_snapshot do
    state = generate_large_state(100)
    create_snapshot(state)
  end

  defp benchmark_recovery do
    checkpoint = %{
      id: generate_uuid(),
      state: %{counter: 100, data: %{}},
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    perform_recovery(checkpoint)
  end

  defp benchmark_broadcast do
    message = %{type: :notification, content: "test_message"}
    broadcast_to_subscribers(message, 10)
  end

  defp benchmark_subscription do
    topic = "events:#{:rand.uniform(100)}"
    subscribe_to_topic(topic)
  end

  # ============================================================================
  # New 16 benchmark implementations for 3x coverage
  # ============================================================================

  defp benchmark_signal_filtering do
    signals = generate_signals(100)

    filters = [
      fn s -> s.priority > 5 end,
      fn s -> s.type in [:urgent, :important] end,
      fn s -> s.source != "internal" end
    ]

    filter_signals(signals, filters)
  end

  defp benchmark_pattern_aggregation do
    patterns = generate_patterns(50)
    aggregate_patterns(patterns, :by_type)
  end

  defp benchmark_hub_registration do
    hub_info = %{
      id: generate_uuid(),
      name: "hub_#{:rand.uniform(100)}",
      capabilities: [:routing, :storage, :compute],
      capacity: :rand.uniform(1000)
    }

    register_hub(hub_info)
  end

  defp benchmark_node_discovery do
    discovery_params = %{
      scope: :cluster,
      filters: [:active, :healthy],
      limit: 50
    }

    discover_nodes(discovery_params)
  end

  defp benchmark_route_calculation do
    source = "node_#{:rand.uniform(100)}"
    destination = "node_#{:rand.uniform(100)}"
    constraints = %{max_hops: 5, prefer: :low_latency}

    calculate_route(source, destination, constraints)
  end

  defp benchmark_load_balancing do
    requests = generate_requests(20)
    nodes = generate_node_stats(10)

    balance_load(requests, nodes)
  end

  defp benchmark_failover_handling do
    failed_node = %{
      id: "node_42",
      status: :failed,
      last_seen:
        DateTime.utc_now()
        |> DateTime.truncate(:second)
        |> DateTime.add(-300, :second)
        |> DateTime.truncate(:second)
    }

    handle_failover(failed_node)
  end

  defp benchmark_consensus_protocol do
    proposal = %{
      id: generate_uuid(),
      type: :config_change,
      value: %{setting: "max_connections", new_value: 1000}
    }

    run_consensus(proposal, 5)
  end

  defp benchmark_partition_detection do
    network_state = generate_network_state(20)
    detect_partitions(network_state)
  end

  defp benchmark_network_healing do
    partition = %{
      id: generate_uuid(),
      affected_nodes: ["node_1", "node_2", "node_3"],
      detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    heal_network(partition)
  end

  defp benchmark_priority_queuing do
    items = generate_priority_items(50)
    queue_with_priority(items)
  end

  defp benchmark_pattern_deduplication do
    patterns = generate_patterns_with_duplicates(100)
    deduplicate_patterns(patterns)
  end

  defp benchmark_signal_compression do
    signals = generate_signals(100)
    compress_signals(signals)
  end

  defp benchmark_state_synchronization do
    local_state = generate_large_state(50)
    remote_state = generate_large_state(50)

    synchronize_states(local_state, remote_state)
  end

  defp benchmark_metric_aggregation do
    metrics = generate_metrics(100)
    aggregate_metrics(metrics, [:sum, :avg, :max, :min, :p99])
  end

  defp benchmark_threshold_checking do
    value = :rand.uniform(1000)

    thresholds_config = %{
      warning: 500,
      critical: 800,
      fatal: 950
    }

    check_thresholds(value, thresholds_config)
  end

  # ============================================================================
  # Utility functions
  # ============================================================================

  defp generate_uuid do
    <<u0::48, _::4, u1::12, _::2, u2::62>> = :crypto.strong_rand_bytes(16)

    <<u0::48, 4::4, u1::12, 2::2, u2::62>>
    |> Base.encode16(case: :lower)
    |> String.replace(~r/(.{8})(.{4})(.{4})(.{4})(.{12})/, "\\1-\\2-\\3-\\4-\\5")
  end

  defp generate_events(count) do
    types = [:event_a, :event_b, :event_c, :event_d]

    for i <- 1..count do
      %{
        id: i,
        type: Enum.random(types),
        value: :rand.uniform(200),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end
  end

  defp generate_tasks(count) do
    for i <- 1..count do
      %{
        id: generate_uuid(),
        name: "task_#{i}",
        priority: :rand.uniform(10),
        dependencies: if(i > 1, do: ["task_#{i - 1}"], else: [])
      }
    end
  end

  defp generate_large_state(size) do
    for i <- 1..size, into: %{} do
      {"key_#{i}", %{value: :rand.uniform(1000), metadata: %{index: i}}}
    end
  end

  defp generate_signals(count) do
    types = [:urgent, :important, :normal, :low]
    sources = ["internal", "external", "api", "webhook"]

    for _ <- 1..count do
      %{
        id: generate_uuid(),
        type: Enum.random(types),
        source: Enum.random(sources),
        priority: :rand.uniform(10),
        payload: %{data: :rand.uniform(1000)}
      }
    end
  end

  defp generate_patterns(count) do
    types = [:sequence, :frequency, :anomaly, :correlation]

    for i <- 1..count do
      %{
        id: i,
        type: Enum.random(types),
        confidence: :rand.uniform() * 100,
        matches: :rand.uniform(20)
      }
    end
  end

  defp generate_patterns_with_duplicates(count) do
    base_patterns = generate_patterns(div(count, 2))
    duplicates = Enum.take_random(base_patterns, div(count, 4))

    Enum.shuffle(base_patterns ++ duplicates)
  end

  defp generate_requests(count) do
    for _ <- 1..count do
      %{
        id: generate_uuid(),
        type: :compute,
        weight: :rand.uniform(100),
        deadline:
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.add(:rand.uniform(60), :second)
          |> DateTime.truncate(:second)
      }
    end
  end

  defp generate_node_stats(count) do
    for i <- 1..count do
      %{
        id: "node_#{i}",
        load: :rand.uniform() * 100,
        capacity: :rand.uniform(1000),
        health: Enum.random([:healthy, :degraded, :healthy, :healthy])
      }
    end
  end

  defp generate_network_state(node_count) do
    nodes =
      for i <- 1..node_count do
        %{
          id: "node_#{i}",
          status: Enum.random([:active, :active, :active, :inactive]),
          connections: Enum.take_random(1..node_count, :rand.uniform(5))
        }
      end

    %{nodes: nodes, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
  end

  defp generate_priority_items(count) do
    for _ <- 1..count do
      %{
        id: generate_uuid(),
        priority: :rand.uniform(10),
        data: %{value: :rand.uniform(1000)}
      }
    end
  end

  defp generate_metrics(count) do
    metric_names = [:latency, :throughput, :error_rate, :memory_usage, :cpu_usage]

    for _ <- 1..count do
      %{
        name: Enum.random(metric_names),
        value: :rand.uniform() * 1000,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        tags: %{node: "node_#{:rand.uniform(10)}"}
      }
    end
  end

  # Simulated operations (would call actual Mycelium modules in production)

  defp propagate_signal(signal, hop_count) do
    Enum.reduce(1..hop_count, signal, fn _, acc ->
      Map.update!(acc, :payload, fn p -> Map.put(p, :hop, Map.get(p, :hop, 0) + 1) end)
    end)
  end

  defp detect_patterns(events, patterns) do
    Enum.map(patterns, fn pattern ->
      matches =
        Enum.filter(events, fn event ->
          case pattern.type do
            :sequence -> event.type in pattern.match
            :frequency -> event.type == pattern.match
            :anomaly -> event.value > pattern.baseline * pattern.deviation
          end
        end)

      %{pattern: pattern.type, matches: length(matches)}
    end)
  end

  defp dispatch_event(event, handlers) do
    Enum.each(handlers, fn handler ->
      {handler, event}
    end)

    :ok
  end

  defp coordinate_tasks(tasks) do
    sorted = Enum.sort_by(tasks, & &1.priority, :desc)

    Enum.reduce(sorted, [], fn task, acc ->
      completed_names = Enum.map(acc, fn t -> t.name end)
      deps_satisfied = Enum.all?(task.dependencies, fn dep -> dep in completed_names end)
      if deps_satisfied, do: [task | acc], else: acc
    end)
  end

  defp create_snapshot(state) do
    %{
      id: generate_uuid(),
      data: :erlang.term_to_binary(state),
      size: map_size(state),
      checksum: :erlang.phash2(state),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp perform_recovery(checkpoint) do
    %{
      status: :recovered,
      state: checkpoint.state,
      recovery_time: DateTime.utc_now() |> DateTime.truncate(:second),
      checkpoint_id: checkpoint.id
    }
  end

  defp broadcast_to_subscribers(message, subscriber_count) do
    for i <- 1..subscriber_count do
      %{subscriber: "sub_#{i}", message: message, delivered: true}
    end
  end

  defp subscribe_to_topic(topic) do
    %{
      subscription_id: generate_uuid(),
      topic: topic,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp filter_signals(signals, filters) do
    Enum.filter(signals, fn signal ->
      Enum.all?(filters, fn filter -> filter.(signal) end)
    end)
  end

  defp aggregate_patterns(patterns, :by_type) do
    Enum.group_by(patterns, & &1.type)
    |> Enum.map(fn {type, ps} ->
      %{
        type: type,
        count: length(ps),
        avg_confidence: Enum.sum(Enum.map(ps, & &1.confidence)) / length(ps)
      }
    end)
  end

  defp register_hub(hub_info) do
    %{
      registration_id: generate_uuid(),
      hub: hub_info,
      status: :registered,
      registered_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp discover_nodes(params) do
    node_count = min(params.limit, 20)

    for i <- 1..node_count do
      %{
        id: "discovered_node_#{i}",
        status: :active,
        capabilities: [:compute, :storage],
        discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end
  end

  defp calculate_route(source, destination, constraints) do
    hop_count = min(:rand.uniform(constraints.max_hops), 3)

    hops =
      for i <- 1..hop_count do
        "intermediate_#{i}"
      end

    %{
      source: source,
      destination: destination,
      hops: [source] ++ hops ++ [destination],
      latency_estimate: :rand.uniform(100),
      calculated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp balance_load(requests, nodes) do
    healthy_nodes = Enum.filter(nodes, &(&1.health == :healthy))

    Enum.map(requests, fn request ->
      node = Enum.min_by(healthy_nodes, & &1.load)
      %{request: request.id, assigned_to: node.id}
    end)
  end

  defp handle_failover(failed_node) do
    %{
      failed_node: failed_node.id,
      action: :redistribute,
      backup_node: "node_backup_#{:rand.uniform(10)}",
      handled_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp run_consensus(proposal, voter_count) do
    votes = for _ <- 1..voter_count, do: Enum.random([:accept, :accept, :accept, :reject])
    accepts = Enum.count(votes, &(&1 == :accept))

    %{
      proposal_id: proposal.id,
      result: if(accepts > div(voter_count, 2), do: :accepted, else: :rejected),
      votes: %{accept: accepts, reject: voter_count - accepts}
    }
  end

  defp detect_partitions(network_state) do
    inactive_nodes = Enum.filter(network_state.nodes, &(&1.status == :inactive))

    %{
      partitions_detected: inactive_nodes != [],
      affected_nodes: Enum.map(inactive_nodes, & &1.id),
      detection_time: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp heal_network(partition) do
    %{
      partition_id: partition.id,
      healed_nodes: partition.affected_nodes,
      healing_strategy: :reconnect,
      healed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp queue_with_priority(items) do
    Enum.sort_by(items, & &1.priority, :desc)
  end

  defp deduplicate_patterns(patterns) do
    patterns
    |> Enum.uniq_by(& &1.id)
  end

  defp compress_signals(signals) do
    compressed = :erlang.term_to_binary(signals, [:compressed])

    %{
      original_count: length(signals),
      compressed_size: byte_size(compressed),
      compression_ratio: byte_size(compressed) / byte_size(:erlang.term_to_binary(signals))
    }
  end

  defp synchronize_states(local_state, remote_state) do
    local_keys = Map.keys(local_state) |> MapSet.new()
    remote_keys = Map.keys(remote_state) |> MapSet.new()

    %{
      common_keys: MapSet.intersection(local_keys, remote_keys) |> MapSet.size(),
      local_only: MapSet.difference(local_keys, remote_keys) |> MapSet.size(),
      remote_only: MapSet.difference(remote_keys, local_keys) |> MapSet.size(),
      synced_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp aggregate_metrics(metrics, aggregations) do
    grouped = Enum.group_by(metrics, & &1.name)

    Enum.map(grouped, fn {name, ms} ->
      values = Enum.map(ms, & &1.value)

      aggregated =
        Enum.map(aggregations, fn agg ->
          value =
            case agg do
              :sum -> Enum.sum(values)
              :avg -> Enum.sum(values) / length(values)
              :max -> Enum.max(values)
              :min -> Enum.min(values)
              :p99 -> Enum.at(Enum.sort(values), trunc(length(values) * 0.99))
            end

          {agg, value}
        end)
        |> Map.new()

      %{name: name, aggregations: aggregated}
    end)
  end

  defp check_thresholds(value, thresholds_config) do
    status =
      cond do
        value >= thresholds_config.fatal -> :fatal
        value >= thresholds_config.critical -> :critical
        value >= thresholds_config.warning -> :warning
        true -> :ok
      end

    %{value: value, status: status, thresholds: thresholds_config}
  end
end
