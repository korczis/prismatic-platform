defmodule Prismatic.Transcendence.Dashboard do
  @moduledoc """
  TRANSCENDENCE DASHBOARD - Real-time Visualization and Monitoring

  This module provides a comprehensive dashboard for monitoring transcendence
  metrics in real-time. It aggregates data from all transcendence components
  and presents unified views for operators and AI systems.

  ## Dashboard Views

  1. **Overview** - Total transcendence score with component breakdown
  2. **Innovation Timeline** - Chronological innovation event display
  3. **Emergence Map** - Visualization of self-organizing behaviors
  4. **Meta-Evolution Tracker** - Parameter optimization history
  5. **Synthesis Network** - Cross-domain integration visualization

  ## Integration

  - Phoenix.PubSub for real-time updates
  - MCP Blackboard for agent coordination
  - Telemetry for metrics collection
  - ETS for fast dashboard data access

  ## Usage

      # Get current dashboard state
      {:ok, dashboard} = Prismatic.Transcendence.Dashboard.get_state()

      # Subscribe to real-time updates
      :ok = Prismatic.Transcendence.Dashboard.subscribe()

      # Get specific view data
      {:ok, overview} = Prismatic.Transcendence.Dashboard.get_overview()
      {:ok, timeline} = Prismatic.Transcendence.Dashboard.get_innovation_timeline()

  """

  use GenServer
  require Logger

  alias Prismatic.Transcendence.Metrics

  @vsn "1.0.0"

  # Dashboard refresh configuration
  @refresh_interval_ms 30_000
  @ets_table :transcendence_dashboard
  @pubsub_topic "transcendence:dashboard"

  # State structure
  defstruct [
    :overview,
    :innovation_timeline,
    :emergence_map,
    :meta_evolution_tracker,
    :synthesis_network,
    :alerts,
    :milestones,
    :last_refresh,
    :subscribers
  ]

  @type dashboard_state :: %{
          overview: map(),
          innovation_timeline: list(),
          emergence_map: map(),
          meta_evolution_tracker: map(),
          synthesis_network: map(),
          alerts: list(),
          milestones: list(),
          last_refresh: DateTime.t()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the Transcendence Dashboard.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get the complete dashboard state.
  """
  @spec get_state() :: {:ok, dashboard_state()} | {:error, term()}
  def get_state do
    GenServer.call(__MODULE__, :get_state, 10_000)
  end

  @doc """
  Get dashboard overview with transcendence score and components.
  """
  @spec get_overview() :: {:ok, map()} | {:error, term()}
  def get_overview do
    GenServer.call(__MODULE__, :get_overview, 5_000)
  end

  @doc """
  Get innovation timeline with recent events.
  """
  @spec get_innovation_timeline(keyword()) :: {:ok, list()} | {:error, term()}
  def get_innovation_timeline(opts \\ []) do
    GenServer.call(__MODULE__, {:get_timeline, opts}, 5_000)
  end

  @doc """
  Get emergence pattern map.
  """
  @spec get_emergence_map() :: {:ok, map()} | {:error, term()}
  def get_emergence_map do
    GenServer.call(__MODULE__, :get_emergence_map, 5_000)
  end

  @doc """
  Get meta-evolution tracker data.
  """
  @spec get_meta_tracker() :: {:ok, map()} | {:error, term()}
  def get_meta_tracker do
    GenServer.call(__MODULE__, :get_meta_tracker, 5_000)
  end

  @doc """
  Get synthesis network visualization data.
  """
  @spec get_synthesis_network() :: {:ok, map()} | {:error, term()}
  def get_synthesis_network do
    GenServer.call(__MODULE__, :get_synthesis_network, 5_000)
  end

  @doc """
  Get current alerts and notifications.
  """
  @spec get_alerts() :: {:ok, list()} | {:error, term()}
  def get_alerts do
    GenServer.call(__MODULE__, :get_alerts, 5_000)
  end

  @doc """
  Get achieved milestones.
  """
  @spec get_milestones() :: {:ok, list()} | {:error, term()}
  def get_milestones do
    GenServer.call(__MODULE__, :get_milestones, 5_000)
  end

  @doc """
  Subscribe to dashboard updates via PubSub.
  """
  @spec subscribe() :: :ok | {:error, term()}
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @pubsub_topic)
  end

  @doc """
  Force dashboard refresh.
  """
  @spec refresh() :: :ok
  def refresh do
    GenServer.cast(__MODULE__, :refresh)
  end

  @doc """
  Get dashboard data formatted for JSON export.
  """
  @spec export_json() :: {:ok, String.t()} | {:error, term()}
  def export_json do
    case get_state() do
      {:ok, state} ->
        json =
          state
          |> sanitize_for_json()
          |> Jason.encode!(pretty: true)

        {:ok, json}

      error ->
        error
    end
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("[Transcendence.Dashboard] Initializing dashboard")

    # Initialize ETS table for fast access
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Register for transcendence events
    register_event_hooks()

    state = %__MODULE__{
      overview: %{},
      innovation_timeline: [],
      emergence_map: %{},
      meta_evolution_tracker: %{},
      synthesis_network: %{},
      alerts: [],
      milestones: [],
      last_refresh: nil,
      subscribers: MapSet.new()
    }

    # Perform initial refresh
    updated_state = perform_refresh(state)

    # Schedule periodic refreshes
    schedule_refresh()

    {:ok, updated_state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    dashboard = %{
      overview: state.overview,
      innovation_timeline: state.innovation_timeline,
      emergence_map: state.emergence_map,
      meta_evolution_tracker: state.meta_evolution_tracker,
      synthesis_network: state.synthesis_network,
      alerts: state.alerts,
      milestones: state.milestones,
      last_refresh: state.last_refresh
    }

    {:reply, {:ok, dashboard}, state}
  end

  @impl true
  def handle_call(:get_overview, _from, state) do
    {:reply, {:ok, state.overview}, state}
  end

  @impl true
  def handle_call({:get_timeline, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 50)
    timeline = Enum.take(state.innovation_timeline, limit)
    {:reply, {:ok, timeline}, state}
  end

  @impl true
  def handle_call(:get_emergence_map, _from, state) do
    {:reply, {:ok, state.emergence_map}, state}
  end

  @impl true
  def handle_call(:get_meta_tracker, _from, state) do
    {:reply, {:ok, state.meta_evolution_tracker}, state}
  end

  @impl true
  def handle_call(:get_synthesis_network, _from, state) do
    {:reply, {:ok, state.synthesis_network}, state}
  end

  @impl true
  def handle_call(:get_alerts, _from, state) do
    {:reply, {:ok, state.alerts}, state}
  end

  @impl true
  def handle_call(:get_milestones, _from, state) do
    {:reply, {:ok, state.milestones}, state}
  end

  @impl true
  def handle_cast(:refresh, state) do
    updated_state = perform_refresh(state)
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:scheduled_refresh, state) do
    schedule_refresh()
    updated_state = perform_refresh(state)
    {:noreply, updated_state}
  end

  @impl true
  def handle_info({:transcendence_event, event_type, data}, state) do
    updated_state = handle_transcendence_event(event_type, data, state)
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[Transcendence.Dashboard] Unhandled message: #{inspect(msg)}")
    {:noreply, state}
  end

  # ============================================================================
  # Private - Dashboard Refresh
  # ============================================================================

  defp schedule_refresh do
    Process.send_after(self(), :scheduled_refresh, @refresh_interval_ms)
  end

  defp perform_refresh(state) do
    Logger.debug("[Transcendence.Dashboard] Refreshing dashboard data")

    # Fetch all metrics
    overview = build_overview()
    innovation_timeline = build_innovation_timeline()
    emergence_map = build_emergence_map()
    meta_tracker = build_meta_tracker()
    synthesis_network = build_synthesis_network()
    alerts = build_alerts(overview)

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_state = %{
      state
      | overview: overview,
        innovation_timeline: innovation_timeline,
        emergence_map: emergence_map,
        meta_evolution_tracker: meta_tracker,
        synthesis_network: synthesis_network,
        alerts: alerts,
        last_refresh: now
    }

    # Store in ETS for fast access
    store_in_ets(updated_state)

    # Broadcast update
    broadcast_update(updated_state)

    updated_state
  end

  defp build_overview do
    case Metrics.get_transcendence_score() do
      {:ok, score} ->
        %{
          transcendence_score: score.total,
          baseline_quality: score.baseline,
          components: %{
            innovation_velocity: %{
              score: score.innovation_velocity,
              weight: 25,
              contribution: score.innovation_velocity * 0.25
            },
            emergence_complexity: %{
              score: score.emergence_complexity,
              weight: 25,
              contribution: score.emergence_complexity * 0.25
            },
            meta_intelligence: %{
              score: score.meta_intelligence,
              weight: 25,
              contribution: score.meta_intelligence * 0.25
            },
            cross_domain_synthesis: %{
              score: score.cross_domain_synthesis,
              weight: 25,
              contribution: score.cross_domain_synthesis * 0.25
            }
          },
          status: calculate_status(score.total),
          trend: calculate_trend(),
          calculated_at: score.calculated_at
        }

      {:error, _reason} ->
        %{
          transcendence_score: 100.0,
          baseline_quality: 100.0,
          components: %{},
          status: :baseline,
          trend: :stable,
          calculated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
    end
  end

  defp build_innovation_timeline do
    case Metrics.get_innovation_velocity() do
      {:ok, velocity} ->
        velocity
        |> Map.get(:last_7d, %{})
        |> build_timeline_entries()

      {:error, _} ->
        []
    end
  end

  defp build_timeline_entries(velocity_data) do
    # Build timeline from velocity data
    [
      %{
        type: :summary,
        period: :last_7d,
        breakthroughs: Map.get(velocity_data, :breakthroughs, 0),
        incrementals: Map.get(velocity_data, :incrementals, 0),
        total: Map.get(velocity_data, :total, 0),
        avg_magnitude: Map.get(velocity_data, :avg_magnitude, 0.0),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    ]
  end

  defp build_emergence_map do
    case Metrics.get_emergence_complexity() do
      {:ok, complexity} ->
        %{
          total_patterns: complexity.total_patterns,
          by_complexity: complexity.by_complexity_level,
          self_organizing_ratio: complexity.self_organizing_ratio,
          cross_domain_ratio: complexity.cross_domain_ratio,
          max_depth: complexity.max_propagation_depth,
          avg_depth: complexity.avg_propagation_depth,
          trend: complexity.emergence_trend,
          visualization: build_emergence_visualization(complexity)
        }

      {:error, _} ->
        %{
          total_patterns: 0,
          by_complexity: %{},
          self_organizing_ratio: 0.0,
          cross_domain_ratio: 0.0,
          max_depth: 0,
          avg_depth: 0.0,
          trend: :unknown,
          visualization: %{}
        }
    end
  end

  defp build_emergence_visualization(complexity) do
    # Build a simplified visualization structure
    %{
      nodes:
        Enum.map(1..5, fn level ->
          %{
            id: "level_#{level}",
            level: level,
            count: Map.get(complexity.by_complexity_level, level, 0)
          }
        end),
      connections: [],
      metrics: %{
        density: complexity.self_organizing_ratio + complexity.cross_domain_ratio,
        complexity_score: complexity.complexity_score
      }
    }
  end

  defp build_meta_tracker do
    case Metrics.get_meta_intelligence() do
      {:ok, meta} ->
        %{
          evolution_cycles: meta.evolution_cycles,
          success_rate: meta.success_rate,
          improvement_trend: meta.improvement_trend,
          learning_curve: meta.learning_curve,
          meta_score: meta.meta_score,
          recommendations: meta.recommendations,
          history_chart: build_meta_history_chart(meta)
        }

      {:error, _} ->
        %{
          evolution_cycles: 0,
          success_rate: 0.0,
          improvement_trend: :unknown,
          learning_curve: :unknown,
          meta_score: 0.0,
          recommendations: [],
          history_chart: %{}
        }
    end
  end

  defp build_meta_history_chart(_meta) do
    # Placeholder for history chart data
    %{
      data_points: [],
      x_axis: "time",
      y_axis: "improvement",
      trend_line: nil
    }
  end

  defp build_synthesis_network do
    case Metrics.get_synthesis_metrics() do
      {:ok, synthesis} ->
        %{
          attempts: synthesis.attempts,
          successes: synthesis.successes,
          success_rate: synthesis.success_rate,
          patterns_transferred: synthesis.patterns_transferred,
          domains_connected: synthesis.domains_connected,
          domain_count: synthesis.domain_count,
          efficiency: synthesis.efficiency,
          network_graph: build_network_graph(synthesis)
        }

      {:error, _} ->
        %{
          attempts: 0,
          successes: 0,
          success_rate: 0.0,
          patterns_transferred: 0,
          domains_connected: [],
          domain_count: 0,
          efficiency: 0.0,
          network_graph: %{}
        }
    end
  end

  defp build_network_graph(synthesis) do
    domains = synthesis.domains_connected
    domains_count = Enum.count(domains)

    nodes =
      Enum.with_index(domains)
      |> Enum.map(fn {domain, idx} ->
        %{
          id: domain,
          label: to_string(domain),
          x: :math.cos(idx * 2 * :math.pi() / max(1, domains_count)) * 100,
          y: :math.sin(idx * 2 * :math.pi() / max(1, domains_count)) * 100
        }
      end)

    # Create edges between all connected domains
    edges =
      for d1 <- domains, d2 <- domains, d1 < d2 do
        %{
          source: d1,
          target: d2,
          weight: synthesis.success_rate
        }
      end

    edges_count = Enum.count(edges)

    %{
      nodes: nodes,
      edges: edges,
      metrics: %{
        connectivity: edges_count / max(1, domains_count),
        efficiency: synthesis.efficiency
      }
    }
  end

  defp build_alerts(overview) do
    alerts = []

    # Check for low scores
    alerts =
      if overview.transcendence_score < 105 do
        [
          %{
            level: :info,
            message: "Transcendence score near baseline - innovation opportunities available",
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }
          | alerts
        ]
      else
        alerts
      end

    # Check component imbalances
    alerts =
      case overview.components do
        %{} = components when map_size(components) > 0 ->
          scores = Enum.map(components, fn {_k, v} -> v.score end)
          max_score = Enum.max(scores)
          min_score = Enum.min(scores)

          if max_score - min_score > 30 do
            [
              %{
                level: :warning,
                message: "Component imbalance detected - consider balanced evolution",
                timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
              }
              | alerts
            ]
          else
            alerts
          end

        _ ->
          alerts
      end

    # Check for declining trends
    alerts =
      if overview.trend == :declining do
        [
          %{
            level: :warning,
            message: "Transcendence trend declining - review evolution parameters",
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }
          | alerts
        ]
      else
        alerts
      end

    alerts
  end

  defp calculate_status(score) do
    cond do
      score >= 150 -> :legendary
      score >= 130 -> :transcendent
      score >= 120 -> :advanced
      score >= 110 -> :elevated
      score >= 105 -> :emerging
      true -> :baseline
    end
  end

  defp calculate_trend do
    case Metrics.get_score_history(limit: 10) do
      {:ok, [_, _ | _] = history} ->
        recent = Enum.take(history, 5) |> Enum.map(& &1.score) |> Enum.sum()
        older = Enum.drop(history, 5) |> Enum.take(5) |> Enum.map(& &1.score) |> Enum.sum()

        cond do
          recent > older * 1.05 -> :improving
          recent < older * 0.95 -> :declining
          true -> :stable
        end

      _ ->
        :unknown
    end
  end

  # ============================================================================
  # Private - Event Handling
  # ============================================================================

  defp register_event_hooks do
    # Register for breakthrough events
    Metrics.register_hook(:breakthrough_detected, fn event ->
      send(self(), {:transcendence_event, :breakthrough, event})
    end)

    # Register for emergence events
    Metrics.register_hook(:emergence_detected, fn pattern ->
      send(self(), {:transcendence_event, :emergence, pattern})
    end)

    # Register for milestone events
    Metrics.register_hook(:transcendence_milestone, fn milestone ->
      send(self(), {:transcendence_event, :milestone, milestone})
    end)

    # Register for synthesis events
    Metrics.register_hook(:synthesis_success, fn synthesis ->
      send(self(), {:transcendence_event, :synthesis, synthesis})
    end)
  rescue
    _ -> :ok
  end

  defp handle_transcendence_event(:breakthrough, event, state) do
    Logger.info("[Transcendence.Dashboard] Breakthrough detected: #{inspect(event)}")

    # Add to timeline
    timeline_entry = %{
      type: :breakthrough,
      event: event,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_timeline = [timeline_entry | state.innovation_timeline] |> Enum.take(100)

    # Broadcast alert
    broadcast_alert(:breakthrough, event)

    %{state | innovation_timeline: updated_timeline}
  end

  defp handle_transcendence_event(:emergence, pattern, state) do
    Logger.info("[Transcendence.Dashboard] Emergence pattern detected")

    # Update emergence map
    updated_map = update_emergence_map(state.emergence_map, pattern)

    %{state | emergence_map: updated_map}
  end

  defp handle_transcendence_event(:milestone, milestone, state) do
    Logger.info("[Transcendence.Dashboard] Milestone achieved: #{milestone.milestone}")

    milestone_entry = %{
      score: milestone.milestone,
      achieved_at: DateTime.utc_now() |> DateTime.truncate(:second),
      current_score: milestone.score
    }

    updated_milestones = [milestone_entry | state.milestones]

    # Broadcast celebration
    broadcast_milestone(milestone_entry)

    %{state | milestones: updated_milestones}
  end

  defp handle_transcendence_event(:synthesis, synthesis, state) do
    Logger.info("[Transcendence.Dashboard] Synthesis success recorded")

    # Update synthesis network
    updated_network = update_synthesis_network(state.synthesis_network, synthesis)

    %{state | synthesis_network: updated_network}
  end

  defp update_emergence_map(current_map, _pattern) do
    # Increment pattern count
    Map.update(current_map, :total_patterns, 1, &(&1 + 1))
  end

  defp update_synthesis_network(current_network, _synthesis) do
    # Increment success count
    Map.update(current_network, :successes, 1, &(&1 + 1))
  end

  # ============================================================================
  # Private - Storage and Broadcasting
  # ============================================================================

  defp store_in_ets(state) do
    :ets.insert(@ets_table, {:overview, state.overview})
    :ets.insert(@ets_table, {:timeline, state.innovation_timeline})
    :ets.insert(@ets_table, {:emergence, state.emergence_map})
    :ets.insert(@ets_table, {:meta_tracker, state.meta_evolution_tracker})
    :ets.insert(@ets_table, {:synthesis, state.synthesis_network})
    :ets.insert(@ets_table, {:alerts, state.alerts})
    :ets.insert(@ets_table, {:milestones, state.milestones})
    :ets.insert(@ets_table, {:last_refresh, state.last_refresh})
  end

  defp broadcast_update(state) do
    update = %{
      type: :dashboard_update,
      overview: state.overview,
      timestamp: state.last_refresh
    }

    Phoenix.PubSub.broadcast(Prismatic.PubSub, @pubsub_topic, update)
  rescue
    _ -> :ok
  end

  defp broadcast_alert(type, data) do
    alert = %{
      type: :alert,
      alert_type: type,
      data: data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Phoenix.PubSub.broadcast(Prismatic.PubSub, @pubsub_topic, alert)
  rescue
    _ -> :ok
  end

  defp broadcast_milestone(milestone) do
    message = %{
      type: :milestone,
      milestone: milestone,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Phoenix.PubSub.broadcast(Prismatic.PubSub, @pubsub_topic, message)
  rescue
    _ -> :ok
  end

  defp sanitize_for_json(state) do
    state
    |> Map.from_struct()
    |> Map.drop([:subscribers, :hooks])
    |> convert_datetimes()
    |> convert_mapsets()
  end

  defp convert_datetimes(data) when is_map(data) do
    Enum.reduce(data, %{}, fn {k, v}, acc ->
      converted = convert_datetimes(v)
      Map.put(acc, k, converted)
    end)
  end

  defp convert_datetimes(%DateTime{} = dt) do
    DateTime.to_iso8601(dt)
  end

  defp convert_datetimes(list) when is_list(list) do
    Enum.map(list, &convert_datetimes/1)
  end

  defp convert_datetimes(other), do: other

  defp convert_mapsets(data) when is_map(data) do
    Enum.reduce(data, %{}, fn {k, v}, acc ->
      converted = convert_mapsets(v)
      Map.put(acc, k, converted)
    end)
  end

  defp convert_mapsets(%MapSet{} = mapset) do
    MapSet.to_list(mapset)
  end

  defp convert_mapsets(list) when is_list(list) do
    Enum.map(list, &convert_mapsets/1)
  end

  defp convert_mapsets(other), do: other
end
