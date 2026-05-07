defmodule Prismatic.Agents.Validation.BlackboardIntegration do
  @moduledoc """
  Blackboard Integration for Validation Pipeline Agent Coordination.

  This module provides comprehensive blackboard integration for validation agents,
  enabling shared reasoning, coordination, and knowledge exchange through the
  blackboard pattern for collective intelligence.

  ## Features

  - **Shared Reasoning Space**: Common workspace for validation agents to share insights
  - **Event Coordination**: Coordinate validation events and state changes
  - **Knowledge Sharing**: Share validation results and intermediate findings
  - **Progress Tracking**: Track validation progress across multiple agents
  - **Conflict Notification**: Notify agents of conflicts requiring resolution
  - **Meta-Reasoning**: Enable meta-level reasoning about validation processes
  - **Consciousness-Level Adaptation**: Adapt coordination complexity based on consciousness levels

  ## Usage

      # Initialize blackboard integration
      {:ok, integration} = BlackboardIntegration.start_link()

      # Register validation agent
      :ok = BlackboardIntegration.register_agent(agent_id, capabilities)

      # Post validation request
      :ok = BlackboardIntegration.post_validation_request(request_data)

      # Subscribe to validation events
      {:ok, ref} = BlackboardIntegration.subscribe_to_validation_events()

      # Share validation result
      :ok = BlackboardIntegration.share_validation_result(agent_id, result)
  """

  use GenServer
  require Logger

  alias Prismatic.Blackboard

  # Frame types for validation coordination
  @validation_frame_types [
    :validation_request,
    :validation_result,
    :validation_progress,
    :validation_conflict,
    :validation_completion,
    :agent_registration,
    :agent_health,
    :workflow_event,
    :orchestration_event,
    :evidence_correlation,
    :confidence_synthesis,
    :meta_analysis,
    :reasoning_chain
  ]

  defstruct [
    :registered_agents,
    :active_validations,
    :subscriptions,
    :coordination_stats,
    :consciousness_level,
    :knowledge_base,
    :reasoning_chains
  ]

  ## Client API

  @doc """
  Starts the blackboard integration process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers a validation agent with the blackboard.
  """
  @spec register_agent(String.t(), atom(), list(), atom()) :: :ok | {:error, term()}
  def register_agent(agent_id, agent_type, capabilities, consciousness_level) do
    GenServer.call(
      __MODULE__,
      {:register_agent, agent_id, agent_type, capabilities, consciousness_level},
      5_000
    )
  end

  @doc """
  Posts a validation request to the blackboard.
  """
  @spec post_validation_request(map()) :: :ok | {:error, term()}
  def post_validation_request(request_data) do
    GenServer.call(__MODULE__, {:post_validation_request, request_data}, 30_000)
  end

  @doc """
  Shares a validation result on the blackboard.
  """
  @spec share_validation_result(String.t(), map()) :: :ok | {:error, term()}
  def share_validation_result(agent_id, result_data) do
    GenServer.call(__MODULE__, {:share_validation_result, agent_id, result_data}, 30_000)
  end

  @doc """
  Posts a validation progress update to the blackboard.
  """
  @spec post_validation_progress(String.t(), map()) :: :ok | {:error, term()}
  def post_validation_progress(session_id, progress_data) do
    GenServer.call(__MODULE__, {:post_validation_progress, session_id, progress_data}, 30_000)
  end

  @doc """
  Posts a validation conflict to the blackboard for resolution.
  """
  @spec post_validation_conflict(map()) :: :ok | {:error, term()}
  def post_validation_conflict(conflict_data) do
    GenServer.call(__MODULE__, {:post_validation_conflict, conflict_data}, 30_000)
  end

  @doc """
  Subscribes to validation events on the blackboard.
  """
  @spec subscribe_to_validation_events(list()) :: {:ok, reference()} | {:error, term()}
  def subscribe_to_validation_events(event_types \\ @validation_frame_types) do
    GenServer.call(__MODULE__, {:subscribe_to_validation_events, event_types, self()}, 30_000)
  end

  @doc """
  Gets current validation coordination statistics.
  """
  @spec get_coordination_stats() :: {:ok, map()}
  def get_coordination_stats do
    GenServer.call(__MODULE__, :get_coordination_stats, 30_000)
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    consciousness_level = Keyword.get(opts, :consciousness_level, :l6_abstraction)

    state = %__MODULE__{
      registered_agents: %{},
      active_validations: %{},
      subscriptions: %{},
      coordination_stats: initialize_coordination_stats(),
      consciousness_level: consciousness_level,
      knowledge_base: %{},
      reasoning_chains: %{}
    }

    # Subscribe to blackboard events
    setup_blackboard_subscriptions()

    Logger.info("Blackboard integration started with consciousness level: #{consciousness_level}")
    {:ok, state}
  end

  @impl true
  def handle_call(
        {:register_agent, agent_id, agent_type, capabilities, consciousness_level},
        _from,
        state
      ) do
    agent_info = %{
      agent_id: agent_id,
      agent_type: agent_type,
      capabilities: capabilities,
      consciousness_level: consciousness_level,
      registered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_seen: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_agents = Map.put(state.registered_agents, agent_id, agent_info)

    case post_agent_registration_frame(agent_info) do
      :ok ->
        updated_stats = update_coordination_stats(state.coordination_stats, :agent_registered)

        updated_state = %{
          state
          | registered_agents: updated_agents,
            coordination_stats: updated_stats
        }

        Logger.info("Registered validation agent: #{agent_id} (#{agent_type})")
        {:reply, :ok, updated_state}

      {:error, reason} ->
        Logger.error("Failed to post agent registration to blackboard: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:post_validation_request, request_data}, _from, state) do
    request_id = Map.get(request_data, :request_id, generate_request_id())

    frame = %{
      id: "validation_request_#{request_id}",
      type: :validation_request,
      level: :task,
      content:
        Map.merge(request_data, %{
          request_id: request_id,
          posted_at: DateTime.utc_now() |> DateTime.truncate(:second),
          status: :pending
        }),
      metadata: %{
        source: "validation_orchestrator",
        frame_type: :validation_request
      }
    }

    case Blackboard.post_frame(frame) do
      :ok ->
        updated_validations =
          Map.put(state.active_validations, request_id, %{
            request_data: request_data,
            status: :pending,
            started_at: DateTime.utc_now() |> DateTime.truncate(:second)
          })

        updated_stats =
          update_coordination_stats(state.coordination_stats, :validation_request_posted)

        updated_state = %{
          state
          | active_validations: updated_validations,
            coordination_stats: updated_stats
        }

        Logger.debug("Posted validation request to blackboard: #{request_id}")
        {:reply, :ok, updated_state}

      {:error, reason} ->
        Logger.error("Failed to post validation request to blackboard: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:share_validation_result, agent_id, result_data}, _from, state) do
    result_id = generate_result_id()

    frame = %{
      id: "validation_result_#{result_id}",
      type: :validation_result,
      level: :analysis,
      content: %{
        agent_id: agent_id,
        result_id: result_id,
        result_data: result_data,
        shared_at: DateTime.utc_now() |> DateTime.truncate(:second)
      },
      metadata: %{
        source: agent_id,
        frame_type: :validation_result,
        agent_type: get_agent_type(state.registered_agents, agent_id)
      }
    }

    case Blackboard.post_frame(frame) do
      :ok ->
        updated_knowledge_base =
          update_knowledge_base(state.knowledge_base, agent_id, result_data)

        correlations = detect_evidence_correlations(updated_knowledge_base, result_data)

        if correlations != [] do
          post_evidence_correlations(correlations)
        end

        updated_stats =
          update_coordination_stats(state.coordination_stats, :validation_result_shared)

        updated_state = %{
          state
          | knowledge_base: updated_knowledge_base,
            coordination_stats: updated_stats
        }

        Logger.debug("Shared validation result on blackboard: #{agent_id}")
        {:reply, :ok, updated_state}

      {:error, reason} ->
        Logger.error("Failed to share validation result on blackboard: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_coordination_stats, _from, state) do
    stats = %{
      registered_agents: map_size(state.registered_agents),
      active_validations: map_size(state.active_validations),
      active_subscriptions: map_size(state.subscriptions),
      coordination_stats: state.coordination_stats,
      consciousness_level: state.consciousness_level,
      knowledge_base_size: map_size(state.knowledge_base),
      reasoning_chains: map_size(state.reasoning_chains)
    }

    {:reply, {:ok, stats}, state}
  end

  ## Private Helper Functions

  defp setup_blackboard_subscriptions do
    Enum.each(@validation_frame_types, fn frame_type ->
      case Blackboard.subscribe(frame_type) do
        {:ok, _ref} ->
          Logger.debug("Subscribed to blackboard frame type: #{frame_type}")
      end
    end)
  end

  defp post_agent_registration_frame(agent_info) do
    frame = %{
      id: "agent_registration_#{agent_info.agent_id}_#{System.unique_integer()}",
      type: :agent_registration,
      level: :meta,
      content: %{
        agent_id: agent_info.agent_id,
        agent_type: agent_info.agent_type,
        capabilities: agent_info.capabilities,
        consciousness_level: agent_info.consciousness_level,
        registered_at: agent_info.registered_at
      },
      metadata: %{
        source: "blackboard_integration",
        frame_type: :agent_registration
      }
    }

    Blackboard.post_frame(frame)
  end

  defp get_agent_type(registered_agents, agent_id) do
    case Map.get(registered_agents, agent_id) do
      nil -> :unknown
      agent_info -> agent_info.agent_type
    end
  end

  defp update_knowledge_base(knowledge_base, agent_id, result_data) do
    agent_knowledge = Map.get(knowledge_base, agent_id, [])

    updated_knowledge =
      [
        %{
          result: result_data,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
        | agent_knowledge
      ]
      |> Enum.take(10)

    Map.put(knowledge_base, agent_id, updated_knowledge)
  end

  defp detect_evidence_correlations(knowledge_base, new_result_data) do
    new_evidence = extract_evidence_from_result(new_result_data)

    Enum.flat_map(knowledge_base, fn {agent_id, agent_knowledge} ->
      Enum.flat_map(agent_knowledge, fn knowledge_entry ->
        existing_evidence = extract_evidence_from_result(knowledge_entry.result)
        overlapping_evidence = find_overlapping_evidence(new_evidence, existing_evidence)

        if overlapping_evidence != [] do
          [
            %{
              agent_id: agent_id,
              overlapping_evidence: overlapping_evidence,
              correlation_strength:
                calculate_correlation_strength(
                  overlapping_evidence,
                  new_evidence,
                  existing_evidence
                )
            }
          ]
        else
          []
        end
      end)
    end)
  end

  defp post_evidence_correlations(correlations) do
    correlation_id = generate_correlation_id()

    frame = %{
      id: "evidence_correlation_#{correlation_id}",
      type: :evidence_correlation,
      level: :analysis,
      content: %{
        correlation_id: correlation_id,
        correlations: correlations,
        detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
      },
      metadata: %{
        source: "blackboard_integration",
        frame_type: :evidence_correlation
      }
    }

    case Blackboard.post_frame(frame) do
      :ok ->
        Logger.debug(
          "Posted evidence correlations to blackboard: #{length(correlations)} correlations"
        )

      {:error, reason} ->
        Logger.warning("Failed to post evidence correlations: #{inspect(reason)}")
    end
  end

  defp initialize_coordination_stats do
    %{
      agents_registered: 0,
      validation_requests_posted: 0,
      validation_results_shared: 0,
      conflicts_posted: 0,
      progress_updates_posted: 0,
      subscriptions_created: 0,
      correlations_detected: 0,
      reasoning_chains_updated: 0
    }
  end

  defp update_coordination_stats(stats, event_type) do
    case event_type do
      :agent_registered ->
        %{stats | agents_registered: stats.agents_registered + 1}

      :validation_request_posted ->
        %{stats | validation_requests_posted: stats.validation_requests_posted + 1}

      :validation_result_shared ->
        %{stats | validation_results_shared: stats.validation_results_shared + 1}

      :conflict_posted ->
        %{stats | conflicts_posted: stats.conflicts_posted + 1}

      :progress_posted ->
        %{stats | progress_updates_posted: stats.progress_updates_posted + 1}

      :subscription_created ->
        %{stats | subscriptions_created: stats.subscriptions_created + 1}

      :correlation_detected ->
        %{stats | correlations_detected: stats.correlations_detected + 1}

      :reasoning_chain_updated ->
        %{stats | reasoning_chains_updated: stats.reasoning_chains_updated + 1}

      _ ->
        stats
    end
  end

  defp extract_evidence_from_result(result_data) do
    case result_data do
      %{evidence: evidence} when is_list(evidence) ->
        evidence

      %{findings: findings} when is_list(findings) ->
        Enum.flat_map(findings, fn finding -> Map.get(finding, :evidence, []) end)

      _ ->
        []
    end
  end

  defp find_overlapping_evidence(evidence1, evidence2) do
    evidence1_set = MapSet.new(evidence1)
    evidence2_set = MapSet.new(evidence2)

    MapSet.intersection(evidence1_set, evidence2_set)
    |> MapSet.to_list()
  end

  defp calculate_correlation_strength(overlapping_evidence, evidence1, evidence2) do
    overlap_count = length(overlapping_evidence)
    total_unique_evidence = length(Enum.uniq(evidence1 ++ evidence2))

    if total_unique_evidence > 0 do
      overlap_count / total_unique_evidence
    else
      0.0
    end
  end

  ## ID Generators

  defp generate_request_id do
    "req_#{System.unique_integer()}_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}"
  end

  defp generate_result_id do
    "res_#{System.unique_integer()}_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}"
  end

  defp generate_correlation_id do
    "corr_#{System.unique_integer()}_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}"
  end
end
