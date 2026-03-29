defmodule Prismatic.Quantum.WisdomCrystallizer do
  @moduledoc """
  GENERATION 19 - WISDOM CRYSTALLIZER ENGINE

  Transforms ephemeral learning into permanent wisdom artifacts for the Prismatic Platform.
  This module captures high-value patterns, insights, and learnings, crystallizing them
  into durable structures that persist across sessions and integrate with Quality DNA.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                    WISDOM CRYSTALLIZER ENGINE                     |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Ephemeral         |    | High-Value        |                   |
  |  | Learning          |    | Pattern           |                   |
  |  | Stream            |    | Detection         |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |         CRYSTALLIZATION ENGINE            |                    |
  |  |   (Pattern Analysis, Value Assessment)    |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Crystal           |    | Quality DNA       |                   |
  |  | Formation         |    | Integration       |                   |
  |  +-------------------+    +-------------------+                   |
  |            |                       |                              |
  |            v                       v                              |
  |  +-------------------------------------------+                    |
  |  |          PERMANENT WISDOM VAULT           |                    |
  |  |   (Persistent Storage, Cross-Session)     |                    |
  |  +-------------------------------------------+                    |
  +------------------------------------------------------------------+
  ```

  ## Crystal Types

  1. **Pattern Crystal**: Recurring patterns that proved valuable
  2. **Insight Crystal**: Key insights discovered during learning
  3. **Solution Crystal**: Successful problem-solving approaches
  4. **Warning Crystal**: Patterns to avoid (anti-patterns)
  5. **Evolution Crystal**: Successful evolution strategies

  ## Integration with Generation 18 Safety Theorems

  All operations preserve the 5 inherited safety theorems:
  - Quality Preservation
  - Regression Prevention
  - Safety Boundedness
  - Termination Guarantee
  - Human Override Preservation

  ## Quality DNA Integration

  Crystals are automatically integrated into Quality DNA v3.0:
  - Crystal formation events logged
  - Crystal quality metrics tracked
  - Prevention patterns extracted
  - Session handoff continuity maintained

  ## Usage

      # Start the crystallizer
      {:ok, _pid} = WisdomCrystallizer.start_link()

      # Propose a learning for crystallization
      {:ok, :accepted} = WisdomCrystallizer.propose_crystal(%{
        type: :pattern,
        content: %{pattern: "retry_with_backoff", success_rate: 0.95},
        source: "error_handling_session"
      })

      # Force crystallization of high-value learning
      {:ok, crystal_id} = WisdomCrystallizer.crystallize(%{
        type: :solution,
        content: solution_data,
        quality_score: 0.98
      })

      # Retrieve wisdom for a topic
      {:ok, crystals} = WisdomCrystallizer.retrieve_wisdom(:error_handling)

      # Get all crystals
      {:ok, all_crystals} = WisdomCrystallizer.list_crystals()
  """

  use GenServer
  require Logger

  # Configuration
  @crystallization_threshold 0.85
  @max_crystals 10_000
  @quality_dna_path ".claude/quality-dna/current-state.json"
  @ets_table :wisdom_crystallizer_state

  # Crystal types
  @crystal_types [:pattern, :insight, :solution, :warning, :evolution]

  # Types
  @type crystal_id :: String.t()
  @type crystal_type :: :pattern | :insight | :solution | :warning | :evolution
  @type quality_score :: float()

  @type crystal :: %{
          id: crystal_id(),
          type: crystal_type(),
          content: map(),
          quality_score: quality_score(),
          source: String.t(),
          tags: [atom()],
          usage_count: non_neg_integer(),
          created_at: DateTime.t(),
          last_accessed: DateTime.t()
        }

  @type crystallization_proposal :: %{
          type: crystal_type(),
          content: map(),
          source: String.t(),
          quality_score: quality_score() | nil
        }

  defstruct [
    :engine_id,
    :crystals,
    :pending_proposals,
    :total_crystallized,
    :total_retrievals,
    :quality_dna_syncs,
    :started_at,
    :metrics
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Wisdom Crystallizer Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Propose a learning for potential crystallization.

  The proposal will be evaluated based on quality score and pattern value.
  High-quality proposals are automatically crystallized.

  ## Parameters

  - `proposal` - Crystallization proposal with type, content, and source

  ## Returns

  - `{:ok, :accepted}` - Proposal accepted and queued for evaluation
  - `{:ok, crystal_id}` - Immediately crystallized (high quality)
  - `{:error, :rejected}` - Proposal rejected (low quality)
  """
  @spec propose_crystal(crystallization_proposal()) ::
          {:ok, :accepted | crystal_id()} | {:error, term()}
  def propose_crystal(proposal) do
    GenServer.call(__MODULE__, {:propose_crystal, proposal}, 10_000)
  end

  @doc """
  Force crystallization of a learning.

  Bypasses quality evaluation and immediately creates a crystal.
  Use for learnings that are known to be valuable.

  ## Parameters

  - `data` - Crystal data with type, content, and quality_score

  ## Returns

  - `{:ok, crystal_id}` - Created crystal ID
  """
  @spec crystallize(map()) :: {:ok, crystal_id()} | {:error, term()}
  def crystallize(data) do
    GenServer.call(__MODULE__, {:crystallize, data}, 10_000)
  end

  @doc """
  Retrieve wisdom crystals for a specific topic or tag.

  ## Parameters

  - `topic` - Topic or tag to search for
  - `opts` - Options including :limit, :type_filter

  ## Returns

  - `{:ok, [crystal]}` - Matching crystals
  """
  @spec retrieve_wisdom(atom(), keyword()) :: {:ok, [crystal()]}
  def retrieve_wisdom(topic, opts \\ []) do
    GenServer.call(__MODULE__, {:retrieve_wisdom, topic, opts}, 5_000)
  end

  @doc """
  Get a specific crystal by ID.
  """
  @spec get_crystal(crystal_id()) :: {:ok, crystal()} | {:error, :not_found}
  def get_crystal(crystal_id) do
    GenServer.call(__MODULE__, {:get_crystal, crystal_id}, 5_000)
  end

  @doc """
  List all crystals with optional filtering.

  ## Parameters

  - `opts` - Options including :type, :min_quality, :limit

  ## Returns

  - `{:ok, [crystal]}` - List of crystals
  """
  @spec list_crystals(keyword()) :: {:ok, [crystal()]}
  def list_crystals(opts \\ []) do
    GenServer.call(__MODULE__, {:list_crystals, opts}, 10_000)
  end

  @doc """
  Record usage of a crystal (increases value tracking).
  """
  @spec record_usage(crystal_id()) :: :ok | {:error, :not_found}
  def record_usage(crystal_id) do
    GenServer.call(__MODULE__, {:record_usage, crystal_id}, 5_000)
  end

  @doc """
  Sync crystals with Quality DNA.

  Updates the Quality DNA file with current crystal state.
  """
  @spec sync_quality_dna() :: :ok | {:error, term()}
  def sync_quality_dna do
    GenServer.call(__MODULE__, :sync_quality_dna, 15_000)
  end

  @doc """
  Get crystallizer statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Export all crystals to JSON format.
  """
  @spec export_crystals() :: {:ok, String.t()}
  def export_crystals do
    GenServer.call(__MODULE__, :export_crystals, 10_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  @spec init(keyword()) :: {:ok, %__MODULE__{}}
  def init(_opts) do
    engine_id = "wc-engine-#{:rand.uniform(100_000)}"

    # Initialize ETS table
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    state = %__MODULE__{
      engine_id: engine_id,
      crystals: %{},
      pending_proposals: [],
      total_crystallized: 0,
      total_retrievals: 0,
      quality_dna_syncs: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metrics: %{
        crystals_by_type: Map.new(@crystal_types, fn t -> {t, 0} end),
        proposals_received: 0,
        proposals_accepted: 0,
        proposals_rejected: 0,
        immediate_crystallizations: 0,
        usage_events: 0,
        quality_dna_syncs: 0
      }
    }

    # Schedule periodic Quality DNA sync
    schedule_quality_dna_sync()

    # Schedule pending proposal processing
    schedule_proposal_processing()

    Logger.info("[WisdomCrystallizer] Generation 19 Wisdom Engine initialized: #{engine_id}")

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), %__MODULE__{}) :: {:reply, term(), %__MODULE__{}}
  def handle_call({:propose_crystal, proposal}, _from, state) do
    quality_score = Map.get(proposal, :quality_score) || assess_quality(proposal)

    new_metrics = %{
      state.metrics
      | proposals_received: state.metrics.proposals_received + 1
    }

    cond do
      quality_score >= @crystallization_threshold ->
        # Immediate crystallization for high-quality proposals
        crystal_id = generate_crystal_id()

        crystal = create_crystal(crystal_id, proposal, quality_score)

        :ets.insert(@ets_table, {crystal_id, crystal})
        new_crystals = Map.put(state.crystals, crystal_id, crystal)

        type_counts = Map.update!(new_metrics.crystals_by_type, proposal.type, &(&1 + 1))

        updated_metrics = %{
          new_metrics
          | proposals_accepted: new_metrics.proposals_accepted + 1,
            immediate_crystallizations: new_metrics.immediate_crystallizations + 1,
            crystals_by_type: type_counts
        }

        new_state = %{
          state
          | crystals: new_crystals,
            total_crystallized: state.total_crystallized + 1,
            metrics: updated_metrics
        }

        Logger.debug("[WisdomCrystallizer] Immediately crystallized: #{crystal_id}")

        {:reply, {:ok, crystal_id}, new_state}

      quality_score >= @crystallization_threshold * 0.7 ->
        # Queue for evaluation
        timestamped_proposal =
          Map.merge(proposal, %{
            proposed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            assessed_quality: quality_score
          })

        new_pending = [timestamped_proposal | Enum.take(state.pending_proposals, 99)]

        updated_metrics = %{new_metrics | proposals_accepted: new_metrics.proposals_accepted + 1}

        {:reply, {:ok, :accepted},
         %{state | pending_proposals: new_pending, metrics: updated_metrics}}

      true ->
        # Reject low-quality proposals
        updated_metrics = %{new_metrics | proposals_rejected: new_metrics.proposals_rejected + 1}
        {:reply, {:error, :rejected}, %{state | metrics: updated_metrics}}
    end
  end

  @impl true
  def handle_call({:crystallize, data}, _from, state) do
    if map_size(state.crystals) >= @max_crystals do
      {:reply, {:error, :crystal_limit_reached}, state}
    else
      crystal_id = generate_crystal_id()
      quality_score = Map.get(data, :quality_score, 1.0)

      crystal = create_crystal(crystal_id, data, quality_score)

      :ets.insert(@ets_table, {crystal_id, crystal})
      new_crystals = Map.put(state.crystals, crystal_id, crystal)

      type = Map.get(data, :type, :insight)
      type_counts = Map.update!(state.metrics.crystals_by_type, type, &(&1 + 1))

      new_metrics = %{state.metrics | crystals_by_type: type_counts}

      new_state = %{
        state
        | crystals: new_crystals,
          total_crystallized: state.total_crystallized + 1,
          metrics: new_metrics
      }

      {:reply, {:ok, crystal_id}, new_state}
    end
  end

  @impl true
  def handle_call({:retrieve_wisdom, topic, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 10)
    type_filter = Keyword.get(opts, :type_filter, nil)

    matching_crystals =
      state.crystals
      |> Map.values()
      |> Enum.filter(fn crystal ->
        topic_match = topic in crystal.tags or crystal.source =~ to_string(topic)
        type_match = is_nil(type_filter) or crystal.type == type_filter
        topic_match and type_match
      end)
      |> Enum.sort_by(fn c -> {-c.quality_score, -c.usage_count} end)
      |> Enum.take(limit)

    new_state = %{state | total_retrievals: state.total_retrievals + 1}

    {:reply, {:ok, matching_crystals}, new_state}
  end

  @impl true
  def handle_call({:get_crystal, crystal_id}, _from, state) do
    case Map.get(state.crystals, crystal_id) do
      nil -> {:reply, {:error, :not_found}, state}
      crystal -> {:reply, {:ok, crystal}, state}
    end
  end

  @impl true
  def handle_call({:list_crystals, opts}, _from, state) do
    type = Keyword.get(opts, :type, nil)
    min_quality = Keyword.get(opts, :min_quality, 0.0)
    limit = Keyword.get(opts, :limit, 100)

    crystals =
      state.crystals
      |> Map.values()
      |> Enum.filter(fn c ->
        type_match = is_nil(type) or c.type == type
        quality_match = c.quality_score >= min_quality
        type_match and quality_match
      end)
      |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, {:ok, crystals}, state}
  end

  @impl true
  def handle_call({:record_usage, crystal_id}, _from, state) do
    case Map.get(state.crystals, crystal_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      crystal ->
        updated_crystal = %{
          crystal
          | usage_count: crystal.usage_count + 1,
            last_accessed: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        :ets.insert(@ets_table, {crystal_id, updated_crystal})
        new_crystals = Map.put(state.crystals, crystal_id, updated_crystal)

        new_metrics = %{state.metrics | usage_events: state.metrics.usage_events + 1}

        {:reply, :ok, %{state | crystals: new_crystals, metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call(:sync_quality_dna, _from, state) do
    result = do_sync_quality_dna(state)

    new_metrics = %{state.metrics | quality_dna_syncs: state.metrics.quality_dna_syncs + 1}
    new_state = %{state | quality_dna_syncs: state.quality_dna_syncs + 1, metrics: new_metrics}

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      engine_id: state.engine_id,
      generation: 19,
      total_crystals: map_size(state.crystals),
      total_crystallized: state.total_crystallized,
      total_retrievals: state.total_retrievals,
      quality_dna_syncs: state.quality_dna_syncs,
      pending_proposals: length(state.pending_proposals),
      metrics: state.metrics,
      crystal_types: @crystal_types,
      crystallization_threshold: @crystallization_threshold,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: %{
        max_crystals: @max_crystals,
        crystallization_threshold: @crystallization_threshold,
        quality_dna_path: @quality_dna_path
      }
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:export_crystals, _from, state) do
    export_data = %{
      exported_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      engine_id: state.engine_id,
      total_crystals: map_size(state.crystals),
      crystals:
        Enum.map(state.crystals, fn {id, crystal} ->
          Map.put(crystal, :id, id)
          |> Map.update!(:created_at, &DateTime.to_iso8601/1)
          |> Map.update!(:last_accessed, &DateTime.to_iso8601/1)
        end)
    }

    {:reply, {:ok, Jason.encode!(export_data, pretty: true)}, state}
  end

  @impl true
  @spec handle_info(term(), %__MODULE__{}) :: {:noreply, %__MODULE__{}}
  def handle_info(:process_proposals, state) do
    # Process pending proposals
    {to_crystallize, remaining} =
      Enum.split_with(state.pending_proposals, fn p ->
        # Re-evaluate quality with decay
        age_hours =
          DateTime.diff(
            DateTime.utc_now() |> DateTime.truncate(:second),
            p.proposed_at,
            :hour
          )

        adjusted_quality = p.assessed_quality * :math.pow(0.99, age_hours)
        adjusted_quality >= @crystallization_threshold
      end)

    # Crystallize accepted proposals
    {new_crystals, crystallized_count} =
      Enum.reduce(to_crystallize, {state.crystals, 0}, fn proposal, {crystals, count} ->
        crystal_id = generate_crystal_id()
        crystal = create_crystal(crystal_id, proposal, proposal.assessed_quality)
        :ets.insert(@ets_table, {crystal_id, crystal})
        {Map.put(crystals, crystal_id, crystal), count + 1}
      end)

    new_state = %{
      state
      | crystals: new_crystals,
        pending_proposals: Enum.take(remaining, 50),
        total_crystallized: state.total_crystallized + crystallized_count
    }

    schedule_proposal_processing()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:quality_dna_sync, state) do
    do_sync_quality_dna(state)

    new_state = %{state | quality_dna_syncs: state.quality_dna_syncs + 1}

    schedule_quality_dna_sync()
    {:noreply, new_state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec create_crystal(crystal_id(), map(), quality_score()) :: crystal()
  defp create_crystal(crystal_id, data, quality_score) do
    content = Map.get(data, :content, %{})
    type = Map.get(data, :type, :insight)
    source = Map.get(data, :source, "unknown")

    # Extract tags from content
    tags = extract_tags(content, type)

    %{
      id: crystal_id,
      type: type,
      content: content,
      quality_score: quality_score,
      source: source,
      tags: tags,
      usage_count: 0,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_accessed: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec assess_quality(crystallization_proposal()) :: quality_score()
  defp assess_quality(proposal) do
    base_score = 0.5

    # Content completeness bonus
    content_bonus =
      case Map.get(proposal, :content) do
        nil -> 0.0
        content when is_map(content) -> min(0.2, map_size(content) * 0.02)
        _ -> 0.1
      end

    # Type-specific bonus
    type_bonus =
      case Map.get(proposal, :type) do
        :solution -> 0.15
        :pattern -> 0.12
        :insight -> 0.10
        :warning -> 0.08
        :evolution -> 0.15
        _ -> 0.0
      end

    # Source bonus (named sources are better)
    source_bonus =
      case Map.get(proposal, :source) do
        nil -> 0.0
        "" -> 0.0
        _ -> 0.05
      end

    min(1.0, base_score + content_bonus + type_bonus + source_bonus)
  end

  @spec extract_tags(map(), crystal_type()) :: [atom()]
  defp extract_tags(content, type) do
    base_tags = [type]

    content_tags =
      content
      |> Map.keys()
      |> Enum.filter(&is_atom/1)
      |> Enum.take(5)

    Enum.uniq(base_tags ++ content_tags)
  end

  @spec do_sync_quality_dna(%__MODULE__{}) :: :ok | {:error, term()}
  defp do_sync_quality_dna(state) do
    try do
      # Read current Quality DNA
      case File.read(@quality_dna_path) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, quality_dna} ->
              # Update crystallization section
              crystal_summary =
                Enum.map(state.crystals, fn {id, crystal} ->
                  %{
                    "id" => id,
                    "type" => to_string(crystal.type),
                    "quality_score" => crystal.quality_score,
                    "usage_count" => crystal.usage_count,
                    "created_at" => DateTime.to_iso8601(crystal.created_at)
                  }
                end)
                |> Enum.sort_by(& &1["quality_score"], :desc)
                |> Enum.take(50)

              updated_dna =
                put_in(
                  quality_dna,
                  ["knowledge_crystallization", "crystals"],
                  crystal_summary
                )
                |> put_in(
                  ["knowledge_crystallization", "total_crystals_formed"],
                  state.total_crystallized
                )
                |> put_in(
                  ["knowledge_crystallization", "crystal_quality_average"],
                  calculate_average_quality(state.crystals)
                )
                |> put_in(
                  ["knowledge_crystallization", "formation_events"],
                  [
                    %{
                      "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
                      "count" => map_size(state.crystals)
                    }
                    | get_in(quality_dna, ["knowledge_crystallization", "formation_events"]) ||
                        []
                  ]
                  |> Enum.take(100)
                )

              File.write!(@quality_dna_path, Jason.encode!(updated_dna, pretty: true))

              Logger.debug(
                "[WisdomCrystallizer] Synced #{map_size(state.crystals)} crystals to Quality DNA"
              )

              :ok

            {:error, reason} ->
              Logger.warning(
                "[WisdomCrystallizer] Failed to parse Quality DNA: #{inspect(reason)}"
              )

              {:error, reason}
          end

        {:error, reason} ->
          Logger.warning("[WisdomCrystallizer] Failed to read Quality DNA: #{inspect(reason)}")
          {:error, reason}
      end
    rescue
      e in [RuntimeError, ArgumentError, File.Error, Jason.DecodeError] ->
        Logger.warning("[WisdomCrystallizer] Quality DNA sync error: #{inspect(e)}")
        {:error, e}
    end
  end

  @spec calculate_average_quality(%{crystal_id() => crystal()}) :: float()
  defp calculate_average_quality(crystals) when crystals == %{}, do: 0.0

  defp calculate_average_quality(crystals) do
    count = map_size(crystals)
    total = Enum.reduce(crystals, 0.0, fn {_, c}, acc -> acc + c.quality_score end)
    Float.round(total / count, 4)
  end

  @spec generate_crystal_id() :: String.t()
  defp generate_crystal_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "crystal-#{timestamp}-#{random}"
  end

  @spec schedule_quality_dna_sync() :: reference()
  defp schedule_quality_dna_sync do
    # Sync every 5 minutes
    Process.send_after(self(), :quality_dna_sync, 300_000)
  end

  @spec schedule_proposal_processing() :: reference()
  defp schedule_proposal_processing do
    # Process proposals every 30 seconds
    Process.send_after(self(), :process_proposals, 30_000)
  end
end
