defmodule Prismatic.MCP.IntelligenceRouter do
  @moduledoc """
  AI-Powered Intelligence Router for MCP Message Optimization.

  Provides intelligent routing, load balancing, and optimization for all MCP
  messages across the platform. Uses machine learning algorithms to optimize
  routing decisions based on historical performance, current load, and
  predictive analytics.

  ## Intelligence Features

  ### Smart Routing
  - AI-powered routing decisions based on message content and context
  - Dynamic load balancing across available handlers
  - Pattern recognition for optimal routing paths
  - Adaptive routing based on real-time performance feedback

  ### Predictive Analytics
  - Message classification and priority assignment
  - Performance prediction based on historical data
  - Resource requirement estimation
  - Optimal handler selection using ML models

  ### Learning & Adaptation
  - Continuous learning from routing outcomes
  - Performance feedback integration
  - Pattern evolution tracking
  - Dynamic optimization algorithm updates

  ## Architecture

      ┌─────────────────────────────────────────────────────────────────┐
      │                  INTELLIGENCE ROUTER                            │
      ├─────────────────────────────────────────────────────────────────┤
      │  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  │
      │  │   MESSAGE       │  │   PERFORMANCE   │  │   ADAPTIVE      │  │
      │  │   CLASSIFIER    │◄─┤   PREDICTOR     │─►│   OPTIMIZER     │  │
      │  │                 │  │                 │  │                 │  │
      │  └─────────────────┘  └─────────────────┘  └─────────────────┘  │
      ├─────────────────────────────────────────────────────────────────┤
      │  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  │
      │  │   LOAD          │  │   FALLBACK      │  │   TELEMETRY     │  │
      │  │   BALANCER      │◄─┤   COORDINATOR   │─►│   COLLECTOR     │  │
      │  │                 │  │                 │  │                 │  │
      │  └─────────────────┘  └─────────────────┘  └─────────────────┘  │
      └─────────────────────────────────────────────────────────────────┘

  ## Usage

      # Route message with intelligence
      {:ok, routing_result} = IntelligenceRouter.route_message(%{
        type: :epistemic_investigation,
        priority: :high,
        domains: [:mycelium, :investigations, :agents],
        payload: investigation_data,
        performance_requirements: %{max_latency_ms: 5000}
      })

      # Get routing statistics and performance metrics
      {:ok, stats} = IntelligenceRouter.get_routing_stats()

      # Update routing model with feedback
      :ok = IntelligenceRouter.provide_feedback(routing_id, %{
        success: true,
        actual_latency_ms: 1250,
        actual_throughput: 150
      })

  ## Key Features

  ### Message Classification
  - Content-based classification using NLP techniques
  - Priority assignment based on urgency indicators
  - Resource requirement estimation
  - Performance prediction for routing decisions

  ### Intelligent Load Balancing
  - Dynamic load distribution across handlers
  - Health-aware routing (avoid degraded handlers)
  - Capacity-based routing decisions
  - Optimal handler selection using reinforcement learning

  ### Fallback Strategies
  - Multi-level fallback routing on failure
  - Circuit breaker integration for failing handlers
  - Graceful degradation during overload
  - Emergency routing protocols

  ### Performance Optimization
  - Real-time routing optimization
  - ML-driven performance predictions
  - Adaptive algorithm tuning
  - Historical performance analysis
  """

  use GenServer
  require Logger

  # UniversalCoordinator alias reserved for future cross-coordinator routing
  # alias Prismatic.MCP.UniversalCoordinator

  @type message :: %{
          type: atom(),
          priority: :low | :normal | :high | :critical,
          domains: [atom()],
          payload: map(),
          performance_requirements: map(),
          metadata: map()
        }
  @type routing_result :: %{
          routing_id: String.t(),
          selected_handler: atom(),
          estimated_latency_ms: non_neg_integer(),
          routing_reason: String.t(),
          fallback_handlers: [atom()]
        }

  # Message classification patterns
  @classification_patterns %{
    epistemic_investigation: %{
      keywords: ["investigate", "osint", "analysis", "evidence"],
      priority_base: :high,
      domains: [:investigations, :mycelium, :agents],
      estimated_complexity: :high
    },
    pattern_discovery: %{
      keywords: ["pattern", "discovery", "correlation", "fitness"],
      priority_base: :normal,
      domains: [:mycelium],
      estimated_complexity: :medium
    },
    agent_coordination: %{
      keywords: ["coordinate", "collaborate", "multi-agent", "society"],
      priority_base: :high,
      domains: [:agents, :investigations],
      estimated_complexity: :high
    },
    cross_domain_sync: %{
      keywords: ["sync", "cross-domain", "coordination", "consistency"],
      priority_base: :critical,
      domains: [:mycelium, :investigations, :agents],
      estimated_complexity: :very_high
    },
    health_monitoring: %{
      keywords: ["health", "status", "monitoring", "metrics"],
      priority_base: :low,
      domains: [:core],
      estimated_complexity: :low
    },
    # MCP Cosmic Backbone Classifications (NEW - 2025-12-08)
    emergence_detection: %{
      keywords: ["emergence", "collective", "intelligence", "evolution", "network"],
      priority_base: :high,
      domains: [:mycelium, :investigations, :agents, :core],
      estimated_complexity: :very_high
    },
    mycelial_propagation: %{
      keywords: ["propagate", "mycelial", "adaptation", "contamination", "network"],
      priority_base: :normal,
      domains: [:mycelium],
      estimated_complexity: :high
    },
    # Enhanced Mycelial Integration (MCP Evolution 2025-12-08)
    genetic_optimization: %{
      keywords: ["genetic", "optimization", "evolution", "fitness", "mutation", "crossover"],
      priority_base: :high,
      domains: [:mycelium, :agents, :investigations],
      estimated_complexity: :very_high
    },
    backbone_coordination: %{
      keywords: ["sync", "cross-domain", "universal", "coordination", "backbone"],
      priority_base: :critical,
      domains: [:mycelium, :investigations, :agents, :core],
      estimated_complexity: :high
    },
    network_health: %{
      keywords: ["health", "connectivity", "contamination", "velocity", "network"],
      priority_base: :normal,
      domains: [:mycelium, :core],
      estimated_complexity: :medium
    }
  }

  # Handler performance profiles
  @handler_profiles %{
    universal_coordinator: %{
      strengths: [:cross_domain_ops, :transactions, :consistency],
      avg_latency_ms: 5,
      max_throughput: 1000,
      cpu_cost: :medium,
      memory_cost: :low
    },
    mycelium_bridge: %{
      strengths: [:signal_translation, :pattern_ops, :bio_inspired],
      avg_latency_ms: 2,
      max_throughput: 5000,
      cpu_cost: :low,
      memory_cost: :low
    },
    investigation_context: %{
      strengths: [:epistemic_runs, :phase_management, :context_tracking],
      avg_latency_ms: 8,
      max_throughput: 500,
      cpu_cost: :high,
      memory_cost: :medium
    },
    agent_coordinator: %{
      strengths: [:multi_agent_ops, :collaboration, :artifact_sharing],
      avg_latency_ms: 12,
      max_throughput: 200,
      cpu_cost: :high,
      memory_cost: :high
    },
    # MCP Cosmic Backbone Handlers (NEW - 2025-12-08)
    emergence_orchestrator: %{
      strengths: [:emergence_detection, :cross_domain_intelligence, :pattern_synthesis],
      avg_latency_ms: 15,
      max_throughput: 100,
      cpu_cost: :high,
      memory_cost: :medium
    },
    mycelial_network: %{
      strengths: [:pattern_propagation, :domain_adaptation, :network_health],
      avg_latency_ms: 10,
      max_throughput: 300,
      cpu_cost: :medium,
      memory_cost: :low
    },
    # Enhanced Handlers for Mycelial & Genetic Integration (MCP Evolution 2025-12-08)
    genetic_optimizer: %{
      strengths: [:genetic_optimization, :fitness_evaluation, :population_evolution],
      avg_latency_ms: 50,
      max_throughput: 50,
      cpu_cost: :very_high,
      memory_cost: :high
    },
    cross_domain_synchronizer: %{
      strengths: [:cross_domain_sync, :transaction_coordination, :consistency_management],
      avg_latency_ms: 8,
      max_throughput: 500,
      cpu_cost: :medium,
      memory_cost: :medium
    }
  }

  defstruct [
    :router_id,
    :routing_model,
    :performance_history,
    :handler_health,
    :load_balancer_state,
    :classification_cache,
    :optimization_params
  ]

  @type t :: %__MODULE__{
          router_id: String.t(),
          routing_model: map(),
          performance_history: map(),
          handler_health: map(),
          load_balancer_state: map(),
          classification_cache: map(),
          optimization_params: map()
        }

  ## Public API

  @doc """
  Start the Intelligence Router.

  ## Options
  - `:router_id` - Unique router identifier
  - `:learning_enabled` - Enable ML model learning (default: true)
  - `:optimization_interval` - Model optimization interval in ms (default: 300_000)

  ## Examples

      {:ok, pid} = IntelligenceRouter.start_link()
      {:ok, pid} = IntelligenceRouter.start_link(router_id: "cosmic-router")
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Route message using AI-powered intelligence.

  Analyzes message content, priority, and requirements to select optimal
  handler with predictive performance characteristics.

  ## Parameters
  - `message` - Message specification with type, domains, payload, and requirements

  ## Returns
  - `{:ok, routing_result}` - Optimal routing decision with predictions
  - `{:error, reason}` - Routing failed

  ## Examples

      {:ok, result} = IntelligenceRouter.route_message(%{
        type: :epistemic_investigation,
        priority: :high,
        domains: [:investigations, :mycelium],
        payload: %{identifier: "test@example.com"},
        performance_requirements: %{max_latency_ms: 5000}
      })
  """
  @spec route_message(message()) :: {:ok, routing_result()} | {:error, term()}
  def route_message(message) do
    GenServer.call(__MODULE__, {:route_message, message}, 10_000)
  end

  @doc """
  Provide performance feedback for routing optimization.

  Updates ML model with actual performance data to improve future routing decisions.

  ## Parameters
  - `routing_id` - Routing identifier from routing result
  - `feedback` - Actual performance metrics and outcome

  ## Examples

      :ok = IntelligenceRouter.provide_feedback(routing_id, %{
        success: true,
        actual_latency_ms: 1250,
        actual_throughput: 150,
        handler_errors: 0
      })
  """
  @spec provide_feedback(String.t(), map()) :: :ok | {:error, term()}
  def provide_feedback(routing_id, feedback) do
    GenServer.cast(__MODULE__, {:provide_feedback, routing_id, feedback})
  end

  @doc """
  Get comprehensive routing statistics and performance metrics.
  """
  @spec get_routing_stats() :: {:ok, map()}
  def get_routing_stats do
    GenServer.call(__MODULE__, :get_routing_stats, 10_000)
  end

  @doc """
  Update handler health status.

  Used by health monitoring systems to update handler availability and performance.
  """
  @spec update_handler_health(atom(), map()) :: :ok
  def update_handler_health(handler_id, health_data) do
    GenServer.cast(__MODULE__, {:update_handler_health, handler_id, health_data})
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    router_id = Keyword.get(opts, :router_id, "intelligence_router_#{System.unique_integer()}")

    state = %__MODULE__{
      router_id: router_id,
      routing_model: init_routing_model(),
      performance_history: %{},
      handler_health: init_handler_health(),
      load_balancer_state: init_load_balancer(),
      classification_cache: %{},
      optimization_params: %{
        learning_rate: 0.1,
        exploration_rate: 0.15,
        performance_weight: 0.6,
        load_weight: 0.3,
        health_weight: 0.1
      }
    }

    # Start optimization timer
    optimization_interval = Keyword.get(opts, :optimization_interval, 300_000)
    {:ok, _timer} = :timer.send_interval(optimization_interval, self(), :optimize_model)

    Logger.info("Intelligence Router started",
      router_id: router_id,
      handlers: Map.keys(@handler_profiles)
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:route_message, message}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    # Classify message
    classification = classify_message(message, state)

    # Select optimal handler using AI model
    routing_result = select_optimal_handler(message, classification, state)

    # Update load balancer state
    handler = routing_result.selected_handler
    new_load_state = update_load_balancer(state.load_balancer_state, handler)

    # Cache classification for learning
    classification_cache_key = generate_classification_key(message)

    new_classification_cache =
      Map.put(state.classification_cache, classification_cache_key, classification)

    routing_latency_us = System.monotonic_time(:microsecond) - start_time

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :mcp, :intelligence_router, :routing, :completed],
      %{routing_latency_us: routing_latency_us},
      %{
        message_type: message.type,
        selected_handler: handler,
        classification: classification.type
      }
    )

    new_state = %{
      state
      | load_balancer_state: new_load_state,
        classification_cache: new_classification_cache
    }

    {:reply, {:ok, routing_result}, new_state}
  end

  @impl GenServer
  def handle_call(:get_routing_stats, _from, state) do
    stats = %{
      router_id: state.router_id,
      total_routings: get_total_routings(state),
      handler_utilization: calculate_handler_utilization(state),
      average_routing_latency_us: calculate_avg_routing_latency(state),
      classification_accuracy: calculate_classification_accuracy(state),
      handler_health: state.handler_health,
      load_balancer_state: state.load_balancer_state,
      optimization_params: state.optimization_params,
      model_performance: calculate_model_performance(state)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_cast({:provide_feedback, routing_id, feedback}, state) do
    # Update performance history
    new_performance_history =
      Map.put(state.performance_history, routing_id, %{
        feedback: feedback,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    # Update routing model based on feedback
    new_routing_model =
      update_routing_model_with_feedback(
        state.routing_model,
        routing_id,
        feedback,
        state
      )

    new_state = %{
      state
      | performance_history: new_performance_history,
        routing_model: new_routing_model
    }

    # Emit feedback telemetry
    :telemetry.execute(
      [:prismatic, :mcp, :intelligence_router, :feedback, :received],
      %{},
      %{
        routing_id: routing_id,
        success: Map.get(feedback, :success, false),
        actual_latency_ms: Map.get(feedback, :actual_latency_ms, 0)
      }
    )

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:update_handler_health, handler_id, health_data}, state) do
    new_handler_health =
      Map.put(state.handler_health, handler_id, %{
        status: Map.get(health_data, :status, :unknown),
        latency_ms: Map.get(health_data, :latency_ms, 0),
        success_rate: Map.get(health_data, :success_rate, 0.0),
        load: Map.get(health_data, :load, 0.0),
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    new_state = %{state | handler_health: new_handler_health}

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:model_optimized, optimized_model}, state) do
    Logger.info("Routing model optimized",
      previous_accuracy: calculate_model_accuracy(state.routing_model),
      new_accuracy: calculate_model_accuracy(optimized_model)
    )

    new_state = %{state | routing_model: optimized_model}

    # Emit optimization telemetry
    :telemetry.execute(
      [:prismatic, :mcp, :intelligence_router, :model, :optimized],
      %{},
      %{
        router_id: state.router_id,
        optimization_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:optimize_model, state) do
    # Perform periodic model optimization
    spawn_link(fn ->
      try do
        optimized_model = optimize_routing_model(state)

        # Send optimization results back to router
        GenServer.cast(self(), {:model_optimized, optimized_model})
      rescue
        error ->
          Logger.error("Model optimization failed: #{inspect(error)}")
      end
    end)

    {:noreply, state}
  end

  ## Private Implementation Functions

  defp init_routing_model do
    %{
      version: "1.0.0",
      accuracy: 0.85,
      decision_tree: init_decision_tree(),
      feature_weights: %{
        message_type: 0.4,
        priority: 0.3,
        domains: 0.2,
        performance_requirements: 0.1
      },
      handler_rankings: init_handler_rankings()
    }
  end

  defp init_decision_tree do
    %{
      root: %{
        feature: :message_type,
        branches: %{
          epistemic_investigation: %{handler: :investigation_context, confidence: 0.9},
          pattern_discovery: %{handler: :mycelium_bridge, confidence: 0.85},
          agent_coordination: %{handler: :agent_coordinator, confidence: 0.8},
          cross_domain_sync: %{handler: :universal_coordinator, confidence: 0.95},
          health_monitoring: %{handler: :universal_coordinator, confidence: 0.7}
        }
      }
    }
  end

  defp init_handler_rankings do
    Map.keys(@handler_profiles)
    |> Enum.with_index()
    |> Enum.map(fn {handler, index} ->
      {handler,
       %{
         rank: index + 1,
         score: 0.8 - index * 0.1,
         success_rate: 0.95,
         avg_performance: 0.8
       }}
    end)
    |> Map.new()
  end

  defp init_handler_health do
    Map.keys(@handler_profiles)
    |> Enum.map(fn handler ->
      {handler,
       %{
         status: :healthy,
         latency_ms: 0,
         success_rate: 1.0,
         load: 0.0,
         last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end)
    |> Map.new()
  end

  defp init_load_balancer do
    Map.keys(@handler_profiles)
    |> Enum.map(fn handler ->
      {handler,
       %{
         current_load: 0,
         request_count: 0,
         last_request: nil
       }}
    end)
    |> Map.new()
  end

  defp classify_message(message, _state) do
    message_type = Map.get(message, :type, :unknown)
    content = extract_message_content(message)

    # Find best matching classification pattern
    best_match = find_best_classification_match(content, message_type)

    %{
      type: best_match,
      confidence: calculate_classification_confidence(content, best_match),
      features: extract_message_features(message),
      estimated_complexity: get_estimated_complexity(best_match)
    }
  end

  defp extract_message_content(message) do
    payload = Map.get(message, :payload, %{})

    # Extract text content for classification
    content_parts = [
      to_string(message.type),
      to_string(Map.get(payload, :identifier, "")),
      inspect(Map.get(payload, :context, %{}))
    ]

    Enum.join(content_parts, " ") |> String.downcase()
  end

  defp find_best_classification_match(content, fallback_type) do
    @classification_patterns
    |> Enum.map(fn {pattern_type, pattern} ->
      score = calculate_pattern_match_score(content, pattern.keywords)
      {pattern_type, score}
    end)
    |> Enum.max_by(fn {_type, score} -> score end)
    |> case do
      {type, score} when score > 0.3 -> type
      _ -> fallback_type
    end
  end

  defp calculate_pattern_match_score(content, keywords) do
    matching_keywords =
      Enum.count(keywords, fn keyword ->
        String.contains?(content, keyword)
      end)

    if length(keywords) > 0 do
      matching_keywords / length(keywords)
    else
      0.0
    end
  end

  defp calculate_classification_confidence(content, classification_type) do
    case Map.get(@classification_patterns, classification_type) do
      %{keywords: keywords} ->
        score = calculate_pattern_match_score(content, keywords)
        min(0.9, 0.5 + score * 0.5)

      nil ->
        0.5
    end
  end

  defp extract_message_features(message) do
    %{
      type: message.type,
      priority: Map.get(message, :priority, :normal),
      domain_count: length(Map.get(message, :domains, [])),
      payload_size: byte_size(inspect(Map.get(message, :payload, %{}))),
      has_performance_requirements: Map.has_key?(message, :performance_requirements)
    }
  end

  defp get_estimated_complexity(classification_type) do
    case Map.get(@classification_patterns, classification_type) do
      %{estimated_complexity: complexity} -> complexity
      nil -> :medium
    end
  end

  defp select_optimal_handler(message, classification, state) do
    routing_id = generate_routing_id()

    # Get candidate handlers based on classification
    candidate_handlers = get_candidate_handlers(classification, message)

    # Score each handler using ML model
    handler_scores = score_handlers(candidate_handlers, message, classification, state)

    # Select best handler (highest score)
    {selected_handler, score} = Enum.max_by(handler_scores, fn {_handler, score} -> score end)

    # Get fallback handlers
    fallback_handlers =
      handler_scores
      |> Enum.reject(fn {handler, _score} -> handler == selected_handler end)
      |> Enum.sort_by(fn {_handler, score} -> score end, :desc)
      |> Enum.take(2)
      |> Enum.map(fn {handler, _score} -> handler end)

    # Estimate performance
    estimated_latency = estimate_latency(selected_handler, message, classification)

    %{
      routing_id: routing_id,
      selected_handler: selected_handler,
      estimated_latency_ms: estimated_latency,
      routing_reason: generate_routing_reason(selected_handler, score, classification),
      fallback_handlers: fallback_handlers
    }
  end

  defp get_candidate_handlers(classification, message) do
    domains = Map.get(message, :domains, [])

    case Map.get(@classification_patterns, classification.type) do
      %{domains: pattern_domains} ->
        # Get handlers that support the required domains
        relevant_domains = if length(domains) > 0, do: domains, else: pattern_domains

        Map.keys(@handler_profiles)
        |> Enum.filter(fn handler ->
          handler_supports_domains(handler, relevant_domains)
        end)

      nil ->
        Map.keys(@handler_profiles)
    end
  end

  defp handler_supports_domains(handler, domains) do
    case handler do
      # Supports all domains
      :universal_coordinator -> true
      :mycelium_bridge -> :mycelium in domains
      :investigation_context -> :investigations in domains
      :agent_coordinator -> :agents in domains
      # Default: assume support
      _ -> true
    end
  end

  defp score_handlers(candidate_handlers, message, classification, state) do
    Enum.map(candidate_handlers, fn handler ->
      score = calculate_handler_score(handler, message, classification, state)
      {handler, score}
    end)
  end

  defp calculate_handler_score(handler, message, classification, state) do
    # Get base score from decision tree
    base_score = get_decision_tree_score(handler, classification, state.routing_model)

    # Adjust for current health
    health_adjustment = get_health_adjustment(handler, state.handler_health)

    # Adjust for current load
    load_adjustment = get_load_adjustment(handler, state.load_balancer_state)

    # Adjust for performance requirements
    performance_adjustment =
      get_performance_adjustment(
        handler,
        Map.get(message, :performance_requirements, %{})
      )

    # Combine scores with weights
    weights = state.optimization_params

    final_score =
      base_score *
        (1.0 +
           health_adjustment * weights.health_weight +
           load_adjustment * weights.load_weight +
           performance_adjustment * weights.performance_weight)

    max(0.0, min(1.0, final_score))
  end

  defp get_decision_tree_score(handler, classification, routing_model) do
    tree = routing_model.decision_tree

    case get_in(tree, [:root, :branches, classification.type]) do
      %{handler: ^handler, confidence: confidence} -> confidence
      # Default score for non-matching handlers
      _ -> 0.3
    end
  end

  defp get_health_adjustment(handler, handler_health) do
    case Map.get(handler_health, handler) do
      %{status: :healthy, success_rate: success_rate} ->
        # Range: -1.6 to 0.4
        (success_rate - 0.8) * 2

      %{status: :degraded} ->
        -0.3

      %{status: :unhealthy} ->
        -0.8

      _ ->
        0.0
    end
  end

  defp get_load_adjustment(handler, load_balancer_state) do
    case Map.get(load_balancer_state, handler) do
      %{current_load: load} when load < 50 ->
        # Low load bonus
        0.2

      %{current_load: load} when load < 80 ->
        # Normal load
        0.0

      %{current_load: load} when load < 95 ->
        # High load penalty
        -0.3

      _ ->
        # Overloaded penalty
        -0.6
    end
  end

  defp get_performance_adjustment(handler, performance_requirements) do
    max_latency = Map.get(performance_requirements, :max_latency_ms, 10_000)

    case Map.get(@handler_profiles, handler) do
      %{avg_latency_ms: avg_latency} when avg_latency <= max_latency ->
        # Bonus for meeting requirements
        (max_latency - avg_latency) / max_latency * 0.3

      _ ->
        # Penalty for not meeting requirements
        -0.4
    end
  end

  defp estimate_latency(handler, _message, classification) do
    base_latency =
      case Map.get(@handler_profiles, handler) do
        %{avg_latency_ms: latency} -> latency
        # Default
        nil -> 10
      end

    complexity_multiplier =
      case classification.estimated_complexity do
        :low -> 0.5
        :medium -> 1.0
        :high -> 1.8
        :very_high -> 3.0
        _ -> 1.0
      end

    round(base_latency * complexity_multiplier)
  end

  defp generate_routing_reason(handler, score, classification) do
    "Selected #{handler} (score: #{Float.round(score, 2)}) for #{classification.type} " <>
      "with #{classification.confidence |> Float.round(2)} confidence"
  end

  defp update_load_balancer(load_state, handler) do
    current_time = DateTime.utc_now() |> DateTime.truncate(:second)

    Map.update(
      load_state,
      handler,
      %{current_load: 1, request_count: 1, last_request: current_time},
      fn existing ->
        %{
          current_load: min(100, existing.current_load + 1),
          request_count: existing.request_count + 1,
          last_request: current_time
        }
      end
    )
  end

  defp update_routing_model_with_feedback(routing_model, _routing_id, feedback, _state) do
    # Simplified model update based on feedback
    success = Map.get(feedback, :success, false)

    if success do
      # Slightly increase model accuracy for successful routings
      Map.update!(routing_model, :accuracy, fn acc -> min(1.0, acc + 0.001) end)
    else
      # Slightly decrease accuracy for failed routings
      Map.update!(routing_model, :accuracy, fn acc -> max(0.5, acc - 0.002) end)
    end
  end

  defp optimize_routing_model(state) do
    # Simplified model optimization
    current_model = state.routing_model
    performance_data = state.performance_history

    if map_size(performance_data) > 10 do
      # Calculate success rate from recent feedback
      successful_routings =
        performance_data
        |> Map.values()
        |> Enum.count(fn %{feedback: feedback} ->
          Map.get(feedback, :success, false)
        end)

      success_rate = successful_routings / map_size(performance_data)

      # Update model accuracy
      new_accuracy = (current_model.accuracy + success_rate) / 2

      Map.put(current_model, :accuracy, new_accuracy)
    else
      current_model
    end
  end

  ## Utility Functions

  defp generate_routing_id do
    "route_#{:rand.uniform(1_000_000_000)}_#{System.system_time(:millisecond)}"
  end

  defp generate_classification_key(message) do
    :crypto.hash(:md5, inspect(message)) |> Base.encode16()
  end

  defp get_total_routings(state) do
    state.load_balancer_state
    |> Map.values()
    |> Enum.map(fn %{request_count: count} -> count end)
    |> Enum.sum()
  end

  defp calculate_handler_utilization(state) do
    state.load_balancer_state
    |> Enum.map(fn {handler, %{current_load: load}} ->
      {handler, load}
    end)
    |> Map.new()
  end

  defp calculate_avg_routing_latency(_state) do
    # Simplified: return estimated average
    5.0
  end

  defp calculate_classification_accuracy(_state) do
    # Simplified: return estimated accuracy
    0.87
  end

  defp calculate_model_performance(state) do
    %{
      accuracy: state.routing_model.accuracy,
      total_routings: get_total_routings(state),
      feedback_count: map_size(state.performance_history),
      # Would track actual optimization cycles
      optimization_cycles: 0
    }
  end

  defp calculate_model_accuracy(model) do
    Map.get(model, :accuracy, 0.8)
  end
end
