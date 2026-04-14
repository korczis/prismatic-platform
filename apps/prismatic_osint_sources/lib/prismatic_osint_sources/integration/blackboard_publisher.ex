# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintSources.Integration.BlackboardPublisher do
  @moduledoc """
  OSINT to Blackboard Integration Publisher.

  Bridges OSINT adapter results to PrismaticBlackboard memory frames,
  enabling real-time knowledge sharing across the platform.

  ## Architecture

  ```
  OSINT Adapter → BlackboardPublisher → Blackboard Memory
       ↓                                      ↓
    Results → Memory Frames (hot) → PubSub Events
       ↓
  Trinity Gate Evaluation (optional)
  ```

  ## Usage

      alias PrismaticOsintSources.Integration.BlackboardPublisher

      # Publish search results
      {:ok, frame_id} = BlackboardPublisher.publish_search_result(
        "investigation-123",
        :ares,
        %{company_name: "Test", ico: "12345678"},
        pubsub: MyPubSub
      )

      # Publish investigation start
      :ok = BlackboardPublisher.publish_investigation_started(
        "investigation-123",
        [:ares, :isir, :court_cases],
        ico: "12345678"
      )

  ## Memory Frame Types

  - `:osint_search_result` - Individual search results
  - `:osint_investigation_started` - Investigation lifecycle events
  - `:osint_investigation_completed` - Aggregated investigation results
  - `:osint_hypothesis_evaluation` - Trinity Gate evaluations
  """

  require Logger

  alias PrismaticBlackboard
  alias PrismaticBlackboard.Memory

  @type investigation_id :: String.t()
  @type source :: atom()
  @type publish_opts :: [
          blackboard: GenServer.server(),
          pubsub: atom(),
          topic: String.t(),
          hypothesis_id: String.t() | nil,
          tenant_id: String.t() | nil,
          case_id: String.t() | nil
        ]

  @default_pubsub Prismatic.PubSub

  @doc """
  Publish an OSINT search result to the blackboard.

  Converts search result to a memory frame and stores in hot tier.
  Optionally broadcasts to PubSub subscribers.

  ## Options

  - `:blackboard` - Blackboard server (default: PrismaticBlackboard.Memory)
  - `:pubsub` - PubSub module for broadcasting (optional)
  - `:topic` - Custom topic (default: "osint:results:{investigation_id}")
  - `:hypothesis_id` - Link to hypothesis for Trinity Gate evaluation
  - `:tenant_id` - Multi-tenant isolation
  - `:case_id` - Case reference

  ## Examples

      {:ok, frame_id} = BlackboardPublisher.publish_search_result(
        "inv-123",
        :ares,
        %{company_name: "Test Co", ico: "12345678"},
        pubsub: Prismatic.PubSub
      )
  """
  @spec publish_search_result(investigation_id(), source(), map(), publish_opts()) ::
          {:ok, String.t()} | {:error, term()}
  def publish_search_result(investigation_id, source, result, opts \\ []) do
    frame_id = generate_frame_id("osint_result")

    frame = %{
      id: frame_id,
      type: :osint_search_result,
      data: %{
        investigation_id: investigation_id,
        source: source,
        result: result,
        result_count: count_results(result)
      },
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: build_metadata(opts)
    }

    with :ok <- store_frame(frame, opts),
         :ok <- broadcast_event(frame, opts) do
      Logger.debug("Published OSINT result to blackboard",
        frame_id: frame_id,
        source: source,
        investigation_id: investigation_id
      )

      {:ok, frame_id}
    end
  end

  @doc """
  Publish investigation started event.

  ## Examples

      :ok = BlackboardPublisher.publish_investigation_started(
        "inv-123",
        [:ares, :isir, :court_cases],
        ico: "12345678",
        company_name: "Test Co"
      )
  """
  @spec publish_investigation_started(investigation_id(), [source()], keyword()) ::
          :ok | {:error, term()}
  def publish_investigation_started(investigation_id, sources, query_params, opts \\ []) do
    frame_id = generate_frame_id("investigation_started")

    frame = %{
      id: frame_id,
      type: :osint_investigation_started,
      data: %{
        investigation_id: investigation_id,
        sources: sources,
        query_params: Enum.into(query_params, %{}),
        source_count: length(sources)
      },
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: build_metadata(opts)
    }

    with :ok <- store_frame(frame, opts),
         :ok <- broadcast_event(frame, opts) do
      Logger.info("Investigation started",
        investigation_id: investigation_id,
        sources: sources
      )

      :ok
    end
  end

  @doc """
  Publish investigation completed event with aggregated results.

  ## Examples

      :ok = BlackboardPublisher.publish_investigation_completed(
        "inv-123",
        %{
          ares: {:ok, [%{...}]},
          isir: {:ok, []},
          court_cases: {:error, :rate_limited}
        },
        duration_ms: 5432
      )
  """
  @spec publish_investigation_completed(investigation_id(), map(), keyword()) ::
          :ok | {:error, term()}
  def publish_investigation_completed(investigation_id, results, stats \\ [], opts \\ []) do
    frame_id = generate_frame_id("investigation_completed")

    {success_count, error_count} = count_success_errors(results)

    frame = %{
      id: frame_id,
      type: :osint_investigation_completed,
      data: %{
        investigation_id: investigation_id,
        results: results,
        success_count: success_count,
        error_count: error_count,
        total_sources: map_size(results),
        duration_ms: Keyword.get(stats, :duration_ms)
      },
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: build_metadata(opts)
    }

    with :ok <- store_frame(frame, opts),
         :ok <- broadcast_event(frame, opts) do
      Logger.info("Investigation completed",
        investigation_id: investigation_id,
        success: success_count,
        errors: error_count
      )

      :ok
    end
  end

  @doc """
  Publish hypothesis evaluation result from Trinity Gate.

  ## Examples

      :ok = BlackboardPublisher.publish_hypothesis_evaluation(
        "hyp-123",
        %{
          kuzu: %{decision: :hold, reason: "..."},
          prolog: %{decision: :hold, reason: "..."},
          lean: %{decision: :hold, reason: "..."},
          aggregate: :hold
        }
      )
  """
  @spec publish_hypothesis_evaluation(String.t(), map(), publish_opts()) ::
          :ok | {:error, term()}
  def publish_hypothesis_evaluation(hypothesis_id, evaluation_result, opts \\ []) do
    frame_id = generate_frame_id("hypothesis_eval")

    # Extract decisions from GateResult structs using struct field access
    kuzu_decision = extract_decision(Map.get(evaluation_result, :kuzu))
    prolog_decision = extract_decision(Map.get(evaluation_result, :prolog))
    lean_decision = extract_decision(Map.get(evaluation_result, :lean))
    aggregate_decision = Map.get(evaluation_result, :aggregate)

    frame = %{
      id: frame_id,
      type: :osint_hypothesis_evaluation,
      data: %{
        hypothesis_id: hypothesis_id,
        kuzu_decision: kuzu_decision,
        prolog_decision: prolog_decision,
        lean_decision: lean_decision,
        aggregate_decision: aggregate_decision,
        full_result: serialize_gate_result(evaluation_result)
      },
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: build_metadata(opts)
    }

    with :ok <- store_frame(frame, opts),
         :ok <- broadcast_event(frame, opts) do
      Logger.debug("Published hypothesis evaluation",
        hypothesis_id: hypothesis_id,
        decision: aggregate_decision
      )

      :ok
    end
  end

  @doc """
  Query blackboard for OSINT frames by investigation ID.

  ## Examples

      {:ok, frames} = BlackboardPublisher.get_investigation_frames(
        blackboard,
        "inv-123"
      )
  """
  @spec get_investigation_frames(GenServer.server(), investigation_id()) ::
          {:ok, [map()]} | {:error, term()}
  def get_investigation_frames(_blackboard, investigation_id) do
    # Query all tiers for frames with matching investigation_id
    # Note: This is a simplified implementation - production would use indexed queries
    try do
      frames =
        [:blackboard_hot, :blackboard_warm, :blackboard_cold]
        |> Enum.flat_map(fn table ->
          if :ets.whereis(table) != :undefined do
            :ets.tab2list(table)
            |> Enum.filter(fn {_id, frame} ->
              get_in(frame, [:data, :investigation_id]) == investigation_id
            end)
            |> Enum.map(fn {_id, frame} -> frame end)
          else
            []
          end
        end)
        |> Enum.sort_by(& &1.created_at, {:desc, DateTime})

      {:ok, frames}
    rescue
      e in [ArgumentError, RuntimeError, ErlangError, KeyError, MatchError] -> {:error, e}
    end
  end

  @doc """
  Start a full investigation pipeline with blackboard integration.

  Executes OSINT searches across multiple adapters and publishes
  all results to the blackboard.

  ## Options

  - `:adapters` - List of adapter modules to use
  - `:blackboard` - Blackboard server
  - `:pubsub` - PubSub for events
  - `:parallel` - Run adapters in parallel (default: true)
  - `:timeout` - Per-adapter timeout in ms (default: 30_000)

  ## Examples

      {:ok, results} = BlackboardPublisher.run_investigation(
        "12345678",
        investigation_id: "inv-123",
        adapters: [Ares, ISIR, CourtCases]
      )
  """
  @spec run_investigation(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def run_investigation(query, opts \\ []) do
    investigation_id = Keyword.get(opts, :investigation_id, generate_investigation_id())
    adapters = Keyword.get(opts, :adapters, default_adapters())
    timeout = Keyword.get(opts, :timeout, 30_000)
    parallel = Keyword.get(opts, :parallel, true)

    # Publish investigation started
    adapter_names = Enum.map(adapters, &adapter_name/1)
    publish_investigation_started(investigation_id, adapter_names, [query: query], opts)

    start_time = System.monotonic_time(:millisecond)

    # Execute searches
    results =
      if parallel do
        run_parallel_searches(adapters, query, timeout, investigation_id, opts)
      else
        run_sequential_searches(adapters, query, investigation_id, opts)
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    # Publish investigation completed
    publish_investigation_completed(investigation_id, results, [duration_ms: duration_ms], opts)

    {:ok, %{investigation_id: investigation_id, results: results, duration_ms: duration_ms}}
  end

  # Private Functions

  defp store_frame(frame, opts) do
    blackboard = Keyword.get(opts, :blackboard)

    if blackboard do
      Memory.put(blackboard, frame)
    else
      # No blackboard configured - log only
      Logger.debug("No blackboard configured, frame not stored", frame_id: frame.id)
      :ok
    end
  end

  defp broadcast_event(frame, opts) do
    pubsub = Keyword.get(opts, :pubsub, @default_pubsub)
    investigation_id = get_in(frame, [:data, :investigation_id]) || "global"
    custom_topic = Keyword.get(opts, :topic)

    topic = custom_topic || "osint:events:#{investigation_id}"

    if pubsub && Code.ensure_loaded?(Phoenix.PubSub) do
      try do
        Phoenix.PubSub.broadcast(pubsub, topic, {:blackboard_frame, frame})
      rescue
        _ in [ArgumentError, RuntimeError] -> :ok
      end
    end

    :ok
  end

  defp build_metadata(opts) do
    %{
      hypothesis_id: Keyword.get(opts, :hypothesis_id),
      tenant_id: Keyword.get(opts, :tenant_id),
      case_id: Keyword.get(opts, :case_id),
      published_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp generate_frame_id(prefix) do
    "#{prefix}_#{:erlang.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"
  end

  defp generate_investigation_id do
    "inv_#{:erlang.system_time(:millisecond)}_#{:rand.uniform(9999)}"
  end

  defp count_results(result) when is_list(result), do: length(result)
  defp count_results(result) when is_map(result), do: 1
  defp count_results(_), do: 0

  defp count_success_errors(results) do
    Enum.reduce(results, {0, 0}, fn {_source, result}, {success, errors} ->
      case result do
        {:ok, _} -> {success + 1, errors}
        {:error, _} -> {success, errors + 1}
        _ -> {success, errors}
      end
    end)
  end

  defp default_adapters do
    [
      PrismaticOsintSources.Adapters.Czech.Ares,
      PrismaticOsintSources.Adapters.Czech.ISIR,
      PrismaticOsintSources.Adapters.Czech.CommercialRegister,
      PrismaticOsintSources.Adapters.Czech.CourtCases,
      PrismaticOsintSources.Adapters.Czech.Executors
    ]
  end

  defp adapter_name(adapter) when is_atom(adapter) do
    name_string =
      adapter
      |> Module.split()
      |> List.last()
      |> Macro.underscore()

    # Memory Safety: Use bounded allowlist instead of unbounded String.to_atom/1
    # Falls back to the string representation to prevent atom table exhaustion
    PrismaticSafety.AtomSafety.safe_to_atom!(name_string, :osint_adapter_names, :unknown_adapter)
  end

  defp run_parallel_searches(adapters, query, timeout, investigation_id, opts) do
    adapters
    |> Task.async_stream(
      fn adapter ->
        result = execute_adapter_search(adapter, query)
        name = adapter_name(adapter)

        # Publish individual result
        case result do
          {:ok, data} ->
            publish_search_result(investigation_id, name, data, opts)

          {:error, _} ->
            :ok
        end

        {name, result}
      end,
      max_concurrency: length(adapters),
      timeout: timeout,
      on_timeout: :kill_task
    )
    |> Enum.reduce(%{}, fn
      {:ok, {name, result}}, acc -> Map.put(acc, name, result)
      {:exit, _reason}, acc -> acc
    end)
  end

  defp run_sequential_searches(adapters, query, investigation_id, opts) do
    Enum.reduce(adapters, %{}, fn adapter, acc ->
      name = adapter_name(adapter)
      result = execute_adapter_search(adapter, query)

      case result do
        {:ok, data} ->
          publish_search_result(investigation_id, name, data, opts)

        {:error, _} ->
          :ok
      end

      Map.put(acc, name, result)
    end)
  end

  defp execute_adapter_search(adapter, query) do
    if function_exported?(adapter, :search, 2) do
      try do
        adapter.search(query, limit: 10)
      rescue
        e in [
          UndefinedFunctionError,
          FunctionClauseError,
          ArgumentError,
          RuntimeError,
          MatchError,
          KeyError,
          ErlangError
        ] ->
          {:error, Exception.message(e)}
      end
    else
      {:error, :search_not_implemented}
    end
  end

  # Extract decision from GateResult struct or map
  defp extract_decision(nil), do: nil

  defp extract_decision(%{decision: decision}), do: decision

  defp extract_decision(gate_result) when is_struct(gate_result) do
    Map.get(gate_result, :decision)
  end

  defp extract_decision(_), do: nil

  # Serialize GateResult for storage (convert structs to maps)
  defp serialize_gate_result(evaluation_result) do
    %{
      kuzu: serialize_gate_layer(Map.get(evaluation_result, :kuzu)),
      prolog: serialize_gate_layer(Map.get(evaluation_result, :prolog)),
      lean: serialize_gate_layer(Map.get(evaluation_result, :lean)),
      aggregate: Map.get(evaluation_result, :aggregate)
    }
  end

  defp serialize_gate_layer(nil), do: nil

  defp serialize_gate_layer(gate_result) when is_struct(gate_result) do
    Map.from_struct(gate_result)
  end

  defp serialize_gate_layer(gate_result) when is_map(gate_result), do: gate_result
  defp serialize_gate_layer(_), do: nil
end
