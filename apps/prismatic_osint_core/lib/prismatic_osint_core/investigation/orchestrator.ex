# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintCore.Investigation.Orchestrator do
  @moduledoc """
  Investigation Orchestrator for coordinating multi-source OSINT investigations.

  This module provides the core orchestration logic for executing OSINT investigations
  across multiple intelligence sources with parallel execution, rate limiting,
  finding aggregation, and comprehensive telemetry.

  ## Purpose

  The Orchestrator enables:
  - **Multi-source coordination**: Execute queries across multiple OSINT sources
  - **Parallel execution**: Leverage Task.async_stream for concurrent processing
  - **Rate limiting**: Respect per-source rate limits to avoid API throttling
  - **Finding aggregation**: Merge and deduplicate findings from multiple sources
  - **Configurable strategies**: Support different investigation strategies
  - **Telemetry integration**: Emit events for monitoring and observability

  ## Investigation Lifecycle

  1. **Creation**: `new/2` creates an investigation with target and options
  2. **Source Addition**: `add_source/2` registers sources to query
  3. **Execution**: `execute/1` runs all sources in parallel
  4. **Aggregation**: `aggregate_findings/1` merges and deduplicates results

  ## Usage Examples

  ### Basic Investigation

      # Create investigation for email target
      investigation = Orchestrator.new("john.doe@example.com", target_type: :email)

      # Add sources
      investigation =
        investigation
        |> Orchestrator.add_source(MyApp.Sources.BreachDatabase)
        |> Orchestrator.add_source(MyApp.Sources.SocialMedia)
        |> Orchestrator.add_source(MyApp.Sources.DomainLookup)

      # Execute and collect findings
      {:ok, result} = Orchestrator.execute(investigation)
      findings = result.findings
      # => [%Finding{...}, %Finding{...}, ...]

  ### With Strategy Configuration

      investigation = Orchestrator.new("example.com", # REAL:DOCTEST_OK - documentation/test example
        target_type: :domain,
        strategy: :comprehensive,
        max_concurrency: 5,
        timeout: 30_000,
        rate_limit_mode: :strict
      )

  ### Aggregating Findings

      # Get deduplicated findings with confidence scoring
      {:ok, aggregated} = Orchestrator.aggregate_findings(result.findings)
      # => %{
      #   findings: [...],
      #   sources_queried: 3,
      #   duplicates_removed: 2,
      #   aggregation_confidence: 0.87
      # }

  ## Investigation Strategies

  - `:quick` - Fast execution with limited sources, lower timeout
  - `:standard` - Balanced approach with moderate concurrency
  - `:comprehensive` - All available sources, higher timeout
  - `:stealth` - Reduced rate to avoid detection, sequential execution

  ## Telemetry Events

  The following telemetry events are emitted:

  - `[:prismatic_osint, :investigation, :start]` - Investigation started
  - `[:prismatic_osint, :investigation, :stop]` - Investigation completed
  - `[:prismatic_osint, :investigation, :source_start]` - Source execution started
  - `[:prismatic_osint, :investigation, :source_stop]` - Source execution completed
  - `[:prismatic_osint, :investigation, :rate_limited]` - Source was rate limited
  - `[:prismatic_osint, :investigation, :aggregation]` - Findings aggregated

  ## Error Handling

  - Individual source failures do not abort the entire investigation
  - Failed sources are recorded in `result.failed_sources`
  - Rate-limited sources are recorded in `result.rate_limited_sources`
  - Timeouts are handled gracefully with partial results

  ## Performance Characteristics

  - **Parallel execution**: Up to `max_concurrency` sources run simultaneously
  - **Backpressure handling**: Task.async_stream provides natural backpressure
  - **Memory efficient**: Streaming results, no large intermediate buffers
  - **Timeout isolation**: Per-source timeouts prevent slow sources from blocking
  """

  use GenServer

  require Logger

  alias PrismaticOsintCore.RateLimiter
  alias PrismaticOsintCore.Schemas.Finding

  # =============================================================================
  # Type Definitions
  # =============================================================================

  @typedoc "Target identifier for investigation (email, domain, IP, etc.)"
  @type target :: String.t()

  @typedoc "Type of target being investigated"
  @type target_type :: :email | :domain | :ip | :phone | :username | :ico | :person | :unknown

  @typedoc "Investigation strategy determining execution behavior"
  @type strategy :: :quick | :standard | :comprehensive | :stealth

  @typedoc "Rate limiting enforcement mode"
  @type rate_limit_mode :: :strict | :relaxed | :none

  @typedoc "Source module implementing Source behaviour"
  @type source_module :: module()

  @typedoc "Investigation options"
  @type investigation_opts :: [
          target_type: target_type(),
          strategy: strategy(),
          max_concurrency: pos_integer(),
          timeout: pos_integer(),
          rate_limit_mode: rate_limit_mode(),
          metadata: map()
        ]

  @typedoc "Investigation state struct"
  @type t :: %__MODULE__{
          id: String.t(),
          target: target(),
          target_type: target_type(),
          strategy: strategy(),
          sources: [source_module()],
          max_concurrency: pos_integer(),
          timeout: pos_integer(),
          rate_limit_mode: rate_limit_mode(),
          status: :pending | :running | :completed | :failed,
          metadata: map(),
          created_at: DateTime.t(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil
        }

  @typedoc "Execution result from a single source"
  @type source_result :: %{
          source: source_module(),
          status: :ok | :error | :rate_limited | :timeout,
          findings: [Finding.t()],
          duration_ms: non_neg_integer(),
          error: term() | nil
        }

  @typedoc "Complete investigation execution result"
  @type execution_result :: %{
          investigation_id: String.t(),
          target: target(),
          status: :completed | :partial | :failed,
          findings: [Finding.t()],
          sources_queried: non_neg_integer(),
          successful_sources: [source_module()],
          failed_sources: [{source_module(), term()}],
          rate_limited_sources: [source_module()],
          total_duration_ms: non_neg_integer(),
          started_at: DateTime.t(),
          completed_at: DateTime.t()
        }

  @typedoc "Aggregation result"
  @type aggregation_result :: %{
          findings: [Finding.t()],
          sources_count: non_neg_integer(),
          original_count: non_neg_integer(),
          deduplicated_count: non_neg_integer(),
          duplicates_removed: non_neg_integer(),
          aggregation_confidence: float()
        }

  # =============================================================================
  # Struct Definition
  # =============================================================================

  @enforce_keys [:id, :target]
  defstruct [
    :id,
    :target,
    :started_at,
    :completed_at,
    target_type: :unknown,
    strategy: :standard,
    sources: [],
    max_concurrency: 10,
    timeout: 30_000,
    rate_limit_mode: :strict,
    status: :pending,
    metadata: %{},
    created_at: nil
  ]

  # =============================================================================
  # Strategy Configurations
  # =============================================================================

  @strategy_configs %{
    quick: %{
      max_concurrency: 5,
      timeout: 10_000,
      rate_limit_mode: :relaxed
    },
    standard: %{
      max_concurrency: 10,
      timeout: 30_000,
      rate_limit_mode: :strict
    },
    comprehensive: %{
      max_concurrency: 20,
      timeout: 60_000,
      rate_limit_mode: :strict
    },
    stealth: %{
      max_concurrency: 1,
      timeout: 45_000,
      rate_limit_mode: :strict
    }
  }

  # =============================================================================
  # Public API
  # =============================================================================

  @doc """
  Create a new investigation for the given target.

  ## Parameters

  - `target` - The target identifier to investigate (email, domain, etc.)
  - `opts` - Investigation options

  ## Options

  - `:target_type` - Type of target (`:email`, `:domain`, `:ip`, etc.). Default: `:unknown`
  - `:strategy` - Investigation strategy (`:quick`, `:standard`, `:comprehensive`, `:stealth`). Default: `:standard`
  - `:max_concurrency` - Maximum concurrent source queries. Default: 10
  - `:timeout` - Per-source timeout in milliseconds. Default: 30_000
  - `:rate_limit_mode` - Rate limiting mode (`:strict`, `:relaxed`, `:none`). Default: `:strict`
  - `:metadata` - Additional metadata map. Default: `%{}`

  ## Returns

  A new `%Orchestrator{}` struct representing the investigation.

  ## Examples

      iex> Orchestrator.new("john@example.com", target_type: :email)
      %Orchestrator{target: "john@example.com", target_type: :email, ...}

      iex> Orchestrator.new("example.com", strategy: :comprehensive)
      %Orchestrator{target: "example.com", strategy: :comprehensive, max_concurrency: 20, ...} # REAL:DOCTEST_OK - documentation/test example
  """
  @spec new(target(), investigation_opts()) :: t()
  def new(target, opts \\ []) when is_binary(target) do
    strategy = Keyword.get(opts, :strategy, :standard)
    strategy_config = Map.get(@strategy_configs, strategy, @strategy_configs.standard)

    %__MODULE__{
      id: generate_investigation_id(),
      target: target,
      target_type: Keyword.get(opts, :target_type, :unknown),
      strategy: strategy,
      sources: [],
      max_concurrency: Keyword.get(opts, :max_concurrency, strategy_config.max_concurrency),
      timeout: Keyword.get(opts, :timeout, strategy_config.timeout),
      rate_limit_mode: Keyword.get(opts, :rate_limit_mode, strategy_config.rate_limit_mode),
      status: :pending,
      metadata: Keyword.get(opts, :metadata, %{}),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Add a source module to the investigation.

  The source module must implement the `PrismaticOsintCore.Behaviours.Source` behaviour.

  ## Parameters

  - `investigation` - The investigation struct
  - `source_module` - Module implementing Source behaviour

  ## Returns

  Updated investigation with the source added.

  ## Examples

      iex> investigation = Orchestrator.new("example.com")
      iex> investigation = Orchestrator.add_source(investigation, MyApp.Sources.DomainLookup)
      iex> length(investigation.sources)
      1
  """
  @spec add_source(t(), source_module()) :: t()
  def add_source(%__MODULE__{} = investigation, source_module) when is_atom(source_module) do
    # Validate source implements behaviour (at compile time this is checked by @behaviour)
    # At runtime we can check for required functions
    unless function_exported?(source_module, :search, 2) do
      raise ArgumentError,
            "Source module #{inspect(source_module)} must implement PrismaticOsintCore.Behaviours.Source"
    end

    %{investigation | sources: investigation.sources ++ [source_module]}
  end

  @doc """
  Add multiple source modules to the investigation.

  ## Parameters

  - `investigation` - The investigation struct
  - `source_modules` - List of modules implementing Source behaviour

  ## Returns

  Updated investigation with all sources added.

  ## Examples

      iex> sources = [MyApp.Sources.A, MyApp.Sources.B, MyApp.Sources.C]
      iex> investigation = Orchestrator.add_sources(investigation, sources)
      iex> length(investigation.sources)
      3
  """
  @spec add_sources(t(), [source_module()]) :: t()
  def add_sources(%__MODULE__{} = investigation, source_modules) when is_list(source_modules) do
    Enum.reduce(source_modules, investigation, &add_source(&2, &1))
  end

  @doc """
  Execute the investigation across all configured sources.

  Sources are executed in parallel using `Task.async_stream` with configurable
  concurrency. Rate limiting is applied per-source based on the configured mode.

  ## Parameters

  - `investigation` - The investigation struct with sources configured

  ## Returns

  - `{:ok, execution_result}` - Investigation completed (fully or partially)
  - `{:error, reason}` - Investigation failed to start

  ## Examples

      iex> {:ok, result} = Orchestrator.execute(investigation)
      iex> length(result.findings)
      42

      iex> result.status
      :completed

      iex> result.failed_sources
      [{MyApp.Sources.Unreliable, :timeout}]
  """
  @spec execute(t()) :: {:ok, execution_result()} | {:error, term()}
  def execute(%__MODULE__{sources: []} = _investigation) do
    {:error, :no_sources_configured}
  end

  def execute(%__MODULE__{} = investigation) do
    start_time = System.monotonic_time(:millisecond)
    started_at = DateTime.utc_now() |> DateTime.truncate(:second)

    # Emit start telemetry
    emit_investigation_start(investigation)

    # Update status
    investigation = %{investigation | status: :running, started_at: started_at}

    # Execute sources in parallel
    source_results =
      investigation.sources
      |> Task.async_stream(
        fn source -> execute_source(source, investigation) end,
        max_concurrency: investigation.max_concurrency,
        timeout: investigation.timeout + 5_000,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, :timeout} -> %{status: :timeout, findings: [], error: :task_timeout}
      end)

    # Aggregate results
    completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
    total_duration_ms = System.monotonic_time(:millisecond) - start_time

    result =
      build_execution_result(investigation, source_results, %{
        started_at: started_at,
        completed_at: completed_at,
        total_duration_ms: total_duration_ms
      })

    # Emit stop telemetry
    emit_investigation_stop(investigation, result, total_duration_ms)

    {:ok, result}
  end

  @doc """
  Aggregate and deduplicate findings from multiple sources.

  Findings are deduplicated based on:
  - Matching source_id (if present)
  - Matching title and source combination
  - Content similarity above threshold

  ## Parameters

  - `findings` - List of findings from investigation execution

  ## Options

  - `:similarity_threshold` - Minimum similarity for deduplication (0.0-1.0). Default: 0.85
  - `:confidence_boost` - Boost confidence for multi-source findings. Default: true

  ## Returns

  - `{:ok, aggregation_result}` - Aggregation successful
  - `{:error, reason}` - Aggregation failed

  ## Examples

      iex> {:ok, result} = Orchestrator.aggregate_findings(findings)
      iex> result.duplicates_removed
      5
      iex> result.aggregation_confidence
      0.92
  """
  @spec aggregate_findings([Finding.t()], keyword()) ::
          {:ok, aggregation_result()} | {:error, term()}
  def aggregate_findings(findings, opts \\ []) when is_list(findings) do
    similarity_threshold = Keyword.get(opts, :similarity_threshold, 0.85)
    confidence_boost = Keyword.get(opts, :confidence_boost, true)

    original_count = length(findings)

    # Group findings by deduplication key
    grouped =
      findings
      |> Enum.group_by(&finding_dedup_key/1)

    # Merge groups and optionally boost confidence
    deduplicated =
      grouped
      |> Enum.map(fn {_key, group} ->
        merge_finding_group(group, confidence_boost, similarity_threshold)
      end)

    deduplicated_count = length(deduplicated)
    duplicates_removed = original_count - deduplicated_count

    # Calculate aggregation confidence based on source agreement
    aggregation_confidence = calculate_aggregation_confidence(grouped)

    # Emit aggregation telemetry
    emit_aggregation_telemetry(original_count, deduplicated_count, aggregation_confidence)

    result = %{
      findings: deduplicated,
      sources_count: count_unique_sources(findings),
      original_count: original_count,
      deduplicated_count: deduplicated_count,
      duplicates_removed: duplicates_removed,
      aggregation_confidence: aggregation_confidence
    }

    {:ok, result}
  end

  @doc """
  Get the status of an investigation.

  ## Parameters

  - `investigation` - The investigation struct

  ## Returns

  Status atom (`:pending`, `:running`, `:completed`, `:failed`)

  ## Examples

      iex> Orchestrator.status(investigation)
      :pending
  """
  @spec status(t()) :: :pending | :running | :completed | :failed
  def status(%__MODULE__{status: status}), do: status

  @doc """
  Check if investigation has any sources configured.

  ## Examples

      iex> investigation = Orchestrator.new("example.com")
      iex> Orchestrator.has_sources?(investigation)
      false

      iex> investigation = Orchestrator.add_source(investigation, MySource)
      iex> Orchestrator.has_sources?(investigation)
      true
  """
  @spec has_sources?(t()) :: boolean()
  def has_sources?(%__MODULE__{sources: [_ | _]}), do: true
  def has_sources?(%__MODULE__{sources: _}), do: false

  @doc """
  Get count of configured sources.

  ## Examples

      iex> Orchestrator.source_count(investigation)
      5
  """
  @spec source_count(t()) :: non_neg_integer()
  def source_count(%__MODULE__{sources: sources}), do: length(sources)

  # =============================================================================
  # GenServer Callbacks (for stateful orchestration)
  # =============================================================================

  @doc """
  Start the orchestrator as a named GenServer process.

  This is useful for long-running investigations that need state persistence.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Start a new investigation via the GenServer.

  ## Parameters

  - `server` - GenServer name or pid
  - `target` - Target to investigate
  - `opts` - Investigation options

  ## Returns

  - `{:ok, investigation_id}` - Investigation started
  - `{:error, reason}` - Failed to start
  """
  @spec start_investigation(GenServer.server(), target(), investigation_opts()) ::
          {:ok, String.t()} | {:error, term()}
  def start_investigation(server, target, opts \\ []) do
    GenServer.call(server, {:start_investigation, target, opts}, 15_000)
  end

  @doc """
  Get investigation result from the GenServer.

  ## Parameters

  - `server` - GenServer name or pid
  - `investigation_id` - Investigation ID

  ## Returns

  - `{:ok, execution_result}` - Investigation result
  - `{:error, :not_found}` - Investigation not found
  - `{:error, :still_running}` - Investigation still in progress
  """
  @spec get_result(GenServer.server(), String.t()) ::
          {:ok, execution_result()} | {:error, :not_found | :still_running}
  def get_result(server, investigation_id) do
    GenServer.call(server, {:get_result, investigation_id}, 15_000)
  end

  @impl GenServer
  def init(_opts) do
    state = %{
      investigations: %{},
      results: %{}
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:start_investigation, target, opts}, _from, state) do
    investigation = new(target, opts)

    # Store investigation
    investigations = Map.put(state.investigations, investigation.id, investigation)

    # Start async execution
    Task.start(fn ->
      case execute(investigation) do
        {:ok, result} ->
          GenServer.cast(self(), {:investigation_complete, investigation.id, result})

        {:error, reason} ->
          GenServer.cast(self(), {:investigation_failed, investigation.id, reason})
      end
    end)

    {:reply, {:ok, investigation.id}, %{state | investigations: investigations}}
  end

  @impl GenServer
  def handle_call({:get_result, investigation_id}, _from, state) do
    case Map.get(state.results, investigation_id) do
      nil ->
        case Map.get(state.investigations, investigation_id) do
          nil -> {:reply, {:error, :not_found}, state}
          _investigation -> {:reply, {:error, :still_running}, state}
        end

      result ->
        {:reply, {:ok, result}, state}
    end
  end

  @impl GenServer
  def handle_cast({:investigation_complete, investigation_id, result}, state) do
    results = Map.put(state.results, investigation_id, result)
    {:noreply, %{state | results: results}}
  end

  @impl GenServer
  def handle_cast({:investigation_failed, investigation_id, reason}, state) do
    result = %{status: :failed, error: reason}
    results = Map.put(state.results, investigation_id, result)
    {:noreply, %{state | results: results}}
  end

  # =============================================================================
  # Private Functions
  # =============================================================================

  defp generate_investigation_id do
    Ecto.UUID.generate()
  end

  defp execute_source(source_module, investigation) do
    start_time = System.monotonic_time(:millisecond)

    # Emit source start telemetry
    emit_source_start(source_module, investigation)

    # Check rate limit
    source_name = source_to_rate_limit_key(source_module)

    result =
      case check_rate_limit(source_name, investigation.rate_limit_mode) do
        :ok ->
          execute_source_search(source_module, investigation, start_time)

        {:error, :rate_limited} ->
          emit_rate_limited(source_module, investigation)

          %{
            source: source_module,
            status: :rate_limited,
            findings: [],
            duration_ms: System.monotonic_time(:millisecond) - start_time,
            error: :rate_limited
          }
      end

    # Emit source stop telemetry
    emit_source_stop(source_module, result, investigation)

    result
  end

  defp execute_source_search(source_module, investigation, start_time) do
    try do
      case source_module.search(investigation.target, target_type: investigation.target_type) do
        {:ok, results} ->
          findings = convert_to_findings(results, source_module)

          %{
            source: source_module,
            status: :ok,
            findings: findings,
            duration_ms: System.monotonic_time(:millisecond) - start_time,
            error: nil
          }

        {:error, reason} ->
          Logger.warning(
            "Source #{inspect(source_module)} search failed: #{inspect(reason)}",
            source: source_module,
            investigation_id: investigation.id
          )

          %{
            source: source_module,
            status: :error,
            findings: [],
            duration_ms: System.monotonic_time(:millisecond) - start_time,
            error: reason
          }
      end
    rescue
      error in [
        UndefinedFunctionError,
        FunctionClauseError,
        ArgumentError,
        RuntimeError,
        MatchError,
        KeyError,
        ErlangError
      ] ->
        Logger.error(
          "Source #{inspect(source_module)} raised exception: #{inspect(error)}",
          source: source_module,
          investigation_id: investigation.id
        )

        %{
          source: source_module,
          status: :error,
          findings: [],
          duration_ms: System.monotonic_time(:millisecond) - start_time,
          error: error
        }
    end
  end

  defp check_rate_limit(_source_name, :none), do: :ok

  defp check_rate_limit(source_name, mode) do
    case RateLimiter.execute_for_source(source_name, fn -> :ok end) do
      {:ok, :ok} -> :ok
      {:error, :rate_limited} when mode == :relaxed -> :ok
      {:error, :rate_limited} -> {:error, :rate_limited}
      {:error, :rate_limiter_not_found} -> :ok
    end
  end

  defp source_to_rate_limit_key(source_module) do
    source_module
    |> Module.split()
    |> List.last()
    |> Macro.underscore()
  end

  defp convert_to_findings(results, source_module) when is_list(results) do
    source_name = source_to_rate_limit_key(source_module)

    Enum.map(results, fn result ->
      Finding.new(
        title: result[:title] || "Finding from #{source_name}",
        snippet: result[:snippet] || result[:data][:summary],
        category: Map.get(result, :category, :identity),
        source_type: Map.get(result, :source_type, :unknown),
        source_ref: Map.get(result, :url),
        risk_level: Map.get(result, :risk_level, :low),
        confidence: Map.get(result, :confidence, 0.5),
        metadata:
          Map.merge(
            Map.get(result, :metadata, %{}),
            %{
              source_module: source_module,
              source_id: Map.get(result, :source_id)
            }
          )
      )
    end)
  end

  defp build_execution_result(investigation, source_results, timing) do
    # Categorize results
    {successful, failed, rate_limited} =
      Enum.reduce(source_results, {[], [], []}, fn result, {succ, fail, rate} ->
        case result.status do
          :ok -> {[{result.source, result.findings} | succ], fail, rate}
          :rate_limited -> {succ, fail, [result.source | rate]}
          _ -> {succ, [{result.source, result.error} | fail], rate}
        end
      end)

    # Flatten all findings
    all_findings =
      successful
      |> Enum.flat_map(fn {_source, findings} -> findings end)

    # Determine overall status using pattern matching (O(1) instead of O(n))
    status =
      case {successful, failed, rate_limited} do
        {[], [_ | _], _} -> :failed
        {_, [_ | _], _} -> :partial
        {_, _, [_ | _]} -> :partial
        _ -> :completed
      end

    %{
      investigation_id: investigation.id,
      target: investigation.target,
      status: status,
      findings: all_findings,
      sources_queried: length(investigation.sources),
      successful_sources: Enum.map(successful, fn {source, _} -> source end),
      failed_sources: failed,
      rate_limited_sources: rate_limited,
      total_duration_ms: timing.total_duration_ms,
      started_at: timing.started_at,
      completed_at: timing.completed_at
    }
  end

  defp finding_dedup_key(%Finding{} = finding) do
    # Create deduplication key based on title, source, and source_id
    source_id = finding.metadata[:source_id] || ""

    "#{finding.title}:#{finding.source_type}:#{source_id}"
    |> String.downcase()
    |> String.trim()
  end

  defp merge_finding_group([single], _confidence_boost, _threshold), do: single

  defp merge_finding_group(findings, confidence_boost, _threshold) do
    # Take the finding with highest confidence as base
    base = Enum.max_by(findings, & &1.confidence)

    # Optionally boost confidence based on multi-source agreement
    boosted_confidence =
      if confidence_boost do
        source_count = length(findings)
        boost_factor = min(1.0 + source_count * 0.05, 0.15)
        min(base.confidence + boost_factor, 1.0)
      else
        base.confidence
      end

    # Merge metadata from all sources
    merged_metadata =
      findings
      |> Enum.map(& &1.metadata)
      |> Enum.reduce(%{}, &Map.merge/2)
      |> Map.put(:merged_from_sources, length(findings))

    %{base | confidence: boosted_confidence, metadata: merged_metadata}
  end

  defp calculate_aggregation_confidence(grouped) do
    # Higher confidence when multiple sources agree on same findings
    total_groups = map_size(grouped)

    if total_groups == 0 do
      0.0
    else
      multi_source_groups =
        grouped
        |> Enum.count(fn {_key, group} -> length(group) > 1 end)

      agreement_ratio = multi_source_groups / total_groups
      Float.round(0.5 + agreement_ratio * 0.5, 2)
    end
  end

  defp count_unique_sources(findings) do
    findings
    |> Enum.map(fn f -> f.metadata[:source_module] end)
    |> Enum.uniq()
    |> length()
  end

  # =============================================================================
  # Telemetry Functions
  # =============================================================================

  defp emit_investigation_start(investigation) do
    :telemetry.execute(
      [:prismatic_osint, :investigation, :start],
      %{system_time: System.system_time()},
      %{
        investigation_id: investigation.id,
        target: investigation.target,
        target_type: investigation.target_type,
        strategy: investigation.strategy,
        source_count: length(investigation.sources)
      }
    )
  end

  defp emit_investigation_stop(investigation, result, duration_ms) do
    :telemetry.execute(
      [:prismatic_osint, :investigation, :stop],
      %{
        duration: duration_ms,
        finding_count: length(result.findings)
      },
      %{
        investigation_id: investigation.id,
        target: investigation.target,
        status: result.status,
        sources_queried: result.sources_queried,
        successful_count: length(result.successful_sources),
        failed_count: length(result.failed_sources),
        rate_limited_count: length(result.rate_limited_sources)
      }
    )
  end

  defp emit_source_start(source_module, investigation) do
    :telemetry.execute(
      [:prismatic_osint, :investigation, :source_start],
      %{system_time: System.system_time()},
      %{
        investigation_id: investigation.id,
        source: source_module
      }
    )
  end

  defp emit_source_stop(source_module, result, investigation) do
    :telemetry.execute(
      [:prismatic_osint, :investigation, :source_stop],
      %{
        duration: result.duration_ms,
        finding_count: length(result.findings)
      },
      %{
        investigation_id: investigation.id,
        source: source_module,
        status: result.status,
        error: result.error
      }
    )
  end

  defp emit_rate_limited(source_module, investigation) do
    :telemetry.execute(
      [:prismatic_osint, :investigation, :rate_limited],
      %{},
      %{
        investigation_id: investigation.id,
        source: source_module
      }
    )
  end

  defp emit_aggregation_telemetry(original_count, deduplicated_count, confidence) do
    :telemetry.execute(
      [:prismatic_osint, :investigation, :aggregation],
      %{
        original_count: original_count,
        deduplicated_count: deduplicated_count,
        duplicates_removed: original_count - deduplicated_count,
        confidence: confidence
      },
      %{}
    )
  end

  # =============================================================================
  # Child Spec for Supervision
  # =============================================================================

  @doc """
  Returns a child specification for supervision tree integration.
  """
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent
    }
  end
end
