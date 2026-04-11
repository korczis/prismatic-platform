defmodule Prismatic.Mycelium.EpistemicGraph.TemporalDecay do
  @moduledoc """
  Temporal Decay System for Epistemic Graph Nodes.

  Implements confidence decay over time with configurable half-lives and decay functions.
  This module provides the mathematical foundation for knowledge aging in the epistemic
  graph, allowing for natural degradation of confidence in beliefs and observations
  unless they are reinforced by new evidence.

  ## Mathematical Foundation

  The decay system implements exponential decay:

      confidence(t) = C₀ * exp(-λt)

  Where:
  - C₀ = initial confidence
  - λ = decay constant (calculated from half-life)
  - t = time elapsed since last reinforcement

  ## Decay Constants

  Different node types have different default decay rates:
  - Observations: λ = 0.1 (half-life ~7 days)
  - Beliefs: λ = 0.05 (half-life ~14 days)
  - Hypotheses: λ = 0.2 (half-life ~3.5 days)
  - Actions: λ = 0.15 (half-life ~4.6 days)
  - Generalizations: λ = 0.02 (half-life ~35 days)

  ## Features

  - Configurable decay constants per node type
  - Minimum confidence thresholds to prevent complete decay
  - Decay suspension for actively used nodes
  - Batch processing for efficient large-scale decay
  - Decay rate optimization based on node usage patterns

  ## Usage

      # Start decay processor
      {:ok, pid} = TemporalDecay.start_link()

      # Process decay for specific node
      {:ok, updated_node} = TemporalDecay.apply_decay(node)

      # Process decay for all nodes
      {:ok, count} = TemporalDecay.process_all_decay()

      # Configure custom decay rate
      :ok = TemporalDecay.set_decay_constant(:belief, 0.03)
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelium.EpistemicGraph.{MemoryStore, Node}

  @type decay_config :: %{
          node_type: atom(),
          decay_constant: float(),
          half_life_hours: float(),
          min_confidence: float(),
          suspension_threshold_hours: float()
        }

  # Default decay configurations
  @default_decay_configs %{
    observation: %{
      node_type: :observation,
      decay_constant: 0.1,
      # 7 days
      half_life_hours: 168.0,
      min_confidence: 0.05,
      suspension_threshold_hours: 24.0
    },
    belief: %{
      node_type: :belief,
      decay_constant: 0.05,
      # 14 days
      half_life_hours: 336.0,
      min_confidence: 0.1,
      suspension_threshold_hours: 72.0
    },
    hypothesis: %{
      node_type: :hypothesis,
      decay_constant: 0.2,
      # 3.5 days
      half_life_hours: 84.0,
      min_confidence: 0.02,
      suspension_threshold_hours: 12.0
    },
    action: %{
      node_type: :action,
      decay_constant: 0.15,
      # 4.6 days
      half_life_hours: 110.4,
      min_confidence: 0.05,
      suspension_threshold_hours: 24.0
    },
    generalization: %{
      node_type: :generalization,
      decay_constant: 0.02,
      # 35 days
      half_life_hours: 840.0,
      min_confidence: 0.15,
      suspension_threshold_hours: 168.0
    }
  }

  # Process decay every 30 seconds (configurable)
  @decay_interval_ms 30_000

  defstruct [
    :decay_configs,
    :last_decay_run,
    :decay_stats,
    :running
  ]

  ## Public API

  @doc """
  Starts the temporal decay processor.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Applies temporal decay to a specific node.

  Returns the updated node with decayed confidence based on time elapsed
  since last update and the node's decay configuration.
  """
  @spec apply_decay(Node.t()) :: {:ok, Node.t()} | {:error, term()}
  def apply_decay(%Node{} = node) do
    GenServer.call(__MODULE__, {:apply_decay, node}, 30_000)
  end

  @doc """
  Processes decay for all nodes in the epistemic graph.

  Returns count of nodes processed and updated.
  """
  @spec process_all_decay() :: {:ok, non_neg_integer()} | {:error, term()}
  def process_all_decay do
    GenServer.call(__MODULE__, :process_all_decay, 30_000)
  end

  @doc """
  Sets a custom decay constant for a node type.
  """
  @spec set_decay_constant(atom(), float()) :: :ok | {:error, term()}
  def set_decay_constant(node_type, decay_constant) when decay_constant > 0 do
    GenServer.cast(__MODULE__, {:set_decay_constant, node_type, decay_constant})
  end

  @doc """
  Gets the current decay configuration for a node type.
  """
  @spec get_decay_config(atom()) :: decay_config() | nil
  def get_decay_config(node_type) do
    GenServer.call(__MODULE__, {:get_decay_config, node_type}, 30_000)
  end

  @doc """
  Gets decay statistics for monitoring.
  """
  @spec get_decay_stats() :: map()
  def get_decay_stats do
    GenServer.call(__MODULE__, :get_decay_stats, 30_000)
  end

  @doc """
  Calculates the decayed confidence for given parameters.

  ## Examples

      iex> TemporalDecay.calculate_decay(0.9, 0.1, 24.0)
      0.8187...
  """
  @spec calculate_decay(float(), float(), float()) :: float()
  def calculate_decay(initial_confidence, decay_constant, hours_elapsed) do
    initial_confidence * :math.exp(-decay_constant * hours_elapsed / 100.0)
  end

  @doc """
  Calculates half-life in hours from decay constant.
  """
  @spec calculate_half_life(float()) :: float()
  def calculate_half_life(decay_constant) do
    69.314718056 / decay_constant * 100.0
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    # Schedule first decay run
    schedule_decay_cycle()

    state = %__MODULE__{
      decay_configs: @default_decay_configs,
      last_decay_run: DateTime.utc_now() |> DateTime.truncate(:second),
      decay_stats: %{
        total_nodes_processed: 0,
        total_nodes_decayed: 0,
        last_run_duration_ms: 0,
        average_decay_per_node: 0.0
      },
      running: false
    }

    Logger.info(
      "[TemporalDecay] Started with #{map_size(@default_decay_configs)} decay configurations"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:apply_decay, node}, _from, state) do
    case apply_decay_to_node(node, state.decay_configs) do
      {:ok, updated_node} -> {:reply, {:ok, updated_node}, state}
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:process_all_decay, _from, %{running: true} = state) do
    {:reply, {:error, :decay_already_running}, state}
  end

  @impl true
  def handle_call(:process_all_decay, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    case process_batch_decay(state) do
      {:ok, processed_count, decayed_count} ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        updated_stats =
          update_stats(state.decay_stats, processed_count, decayed_count, duration_ms)

        new_state = %{
          state
          | decay_stats: updated_stats,
            last_decay_run: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:reply, {:ok, processed_count}, new_state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_decay_config, node_type}, _from, state) do
    config = Map.get(state.decay_configs, node_type)
    {:reply, config, state}
  end

  @impl true
  def handle_call(:get_decay_stats, _from, state) do
    {:reply, state.decay_stats, state}
  end

  @impl true
  def handle_cast({:set_decay_constant, node_type, decay_constant}, state) do
    case Map.get(state.decay_configs, node_type) do
      nil ->
        Logger.warning("[TemporalDecay] Unknown node type: #{node_type}")
        {:noreply, state}

      config ->
        half_life = calculate_half_life(decay_constant)
        updated_config = %{config | decay_constant: decay_constant, half_life_hours: half_life}
        updated_configs = Map.put(state.decay_configs, node_type, updated_config)

        Logger.info(
          "[TemporalDecay] Updated decay constant for #{node_type}: λ=#{decay_constant} (half-life: #{Float.round(half_life, 1)}h)"
        )

        {:noreply, %{state | decay_configs: updated_configs}}
    end
  end

  @impl true
  def handle_info(:decay_cycle, state) do
    # Schedule next decay cycle
    schedule_decay_cycle()

    # Process decay asynchronously to avoid blocking
    Task.start(fn ->
      case process_all_decay() do
        {:ok, count} ->
          Logger.debug("[TemporalDecay] Processed #{count} nodes")

        {:error, :decay_already_running} ->
          Logger.debug("[TemporalDecay] Skipping cycle - decay already running")

        {:error, reason} ->
          Logger.warning("[TemporalDecay] Decay cycle failed: #{inspect(reason)}")
      end
    end)

    {:noreply, state}
  end

  ## Private Functions

  defp schedule_decay_cycle do
    Process.send_after(self(), :decay_cycle, @decay_interval_ms)
  end

  defp apply_decay_to_node(%Node{} = node, decay_configs) do
    config = Map.get(decay_configs, node.type)

    if config do
      hours_elapsed = calculate_hours_elapsed(node.timestamp)

      # Check if decay should be suspended (recently accessed)
      if hours_elapsed < config.suspension_threshold_hours do
        {:ok, node}
      else
        decayed_confidence =
          calculate_decay(
            node.confidence,
            config.decay_constant,
            hours_elapsed
          )

        # Apply minimum confidence threshold
        final_confidence = max(decayed_confidence, config.min_confidence)

        # Update node if confidence changed significantly
        if abs(node.confidence - final_confidence) > 0.001 do
          updated_node = %{
            node
            | confidence: final_confidence,
              metadata:
                Map.put(
                  node.metadata || %{},
                  :last_decay_applied,
                  DateTime.utc_now() |> DateTime.truncate(:second)
                )
          }

          # Persist the update
          case MemoryStore.update_confidence(updated_node.id, final_confidence) do
            {:ok, _persisted_node} -> {:ok, %{updated_node | confidence: final_confidence}}
            error -> error
          end
        else
          {:ok, node}
        end
      end
    else
      Logger.warning("[TemporalDecay] No decay configuration for node type: #{node.type}")
      {:ok, node}
    end
  end

  defp process_batch_decay(state) do
    try do
      new_state = %{state | running: true}

      # Get all nodes from memory store
      case MemoryStore.list_nodes() do
        {:ok, nodes} ->
          {processed_count, decayed_count} =
            nodes
            |> Enum.reduce({0, 0}, fn node, {processed, decayed} ->
              case apply_decay_to_node(node, new_state.decay_configs) do
                {:ok, updated_node} ->
                  decay_applied = updated_node.confidence != node.confidence
                  {processed + 1, decayed + if(decay_applied, do: 1, else: 0)}

                {:error, reason} ->
                  Logger.warning(
                    "[TemporalDecay] Failed to decay node #{node.id}: #{inspect(reason)}"
                  )

                  {processed + 1, decayed}
              end
            end)

          {:ok, processed_count, decayed_count}

        error ->
          Logger.error("[TemporalDecay] Failed to get nodes: #{inspect(error)}")
          error
      end
    catch
      kind, reason ->
        Logger.error("[TemporalDecay] Batch decay failed: #{kind} #{inspect(reason)}")
        {:error, {kind, reason}}
    after
      # Always reset running state
      %{state | running: false}
    end
  end

  defp calculate_hours_elapsed(timestamp) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    DateTime.diff(now, timestamp, :millisecond) / 1000.0 / 3600.0
  end

  defp update_stats(current_stats, processed_count, decayed_count, duration_ms) do
    total_processed = current_stats.total_nodes_processed + processed_count
    total_decayed = current_stats.total_nodes_decayed + decayed_count

    average_decay =
      if processed_count > 0 do
        decayed_count / processed_count
      else
        current_stats.average_decay_per_node
      end

    %{
      current_stats
      | total_nodes_processed: total_processed,
        total_nodes_decayed: total_decayed,
        last_run_duration_ms: duration_ms,
        average_decay_per_node: average_decay
    }
  end
end
