defmodule Prismatic.Mycelium.RealSources do
  @moduledoc """
  Real, non-fabricated data sources for the mycelium subsystem.

  Every function here returns data derived from an actual running backend, or an
  honest `{:error, :unavailable}` when that backend is not running. Nothing is
  invented with `:rand` — a caller that gets `{:error, :unavailable}` must report
  zeros/absence, never a fabricated success value.

  ## Backends (loose-coupled at runtime)

  Some backends live in sibling umbrella apps that cannot be a compile-time
  dependency of `:prismatic` without creating a dependency cycle
  (`prismatic_meta_registry` → `prismatic_academy` → `prismatic`). Because the
  whole umbrella shares one BEAM at runtime, those are reached via a guarded
  `apply/3` after a `Process.whereis/1` liveness check — the same pattern the
  Commander already uses to guard the Coordinator.

  | Signal | Backend | Coupling |
  |--------|---------|----------|
  | patterns / entities | `PrismaticMetaRegistry` (700+ real entities) | runtime |
  | live activity | `PrismaticTelemetry.EventAggregator` | runtime |
  | observation store | `PrismaticBlackboard.Memory` (ETS) | runtime |
  | intelligence quality | `Prismatic.Intelligence.Evaluation.Pipeline` | compile |
  | deterministic fitness | `PVM.CostModel` / `PVM.Compiler` (ir_pvm) | compile |
  """

  require Logger

  @default_meta_registry PrismaticMetaRegistry.MetaRegistry
  @default_meta_registry_api PrismaticMetaRegistry
  @event_aggregator PrismaticTelemetry.EventAggregator
  @blackboard_memory :prismatic_blackboard_memory

  # The meta-registry is deliberately NOT a dependency of :prismatic — declaring it
  # would close a prismatic_meta_registry -> prismatic_academy -> prismatic cycle —
  # so it is reached reflectively at runtime. That also means Process.whereis/1
  # returns nil whenever this app's suite runs in isolation, which would leave the
  # real-data branch of patterns/1 with no executed coverage at all: every test
  # would silently take the {:error, :unavailable} path and still pass.
  #
  # Resolving the registry through application config keeps production behaviour
  # identical while letting a test point both names at a stub, so the measured
  # branch is exercised for real rather than assumed.
  @spec meta_registry() :: atom()
  defp meta_registry do
    Application.get_env(:prismatic, :mycelium_meta_registry, @default_meta_registry)
  end

  @spec meta_registry_api() :: module()
  defp meta_registry_api do
    Application.get_env(:prismatic, :mycelium_meta_registry_api, @default_meta_registry_api)
  end

  @type pattern :: %{
          type: atom(),
          confidence: float(),
          participants: non_neg_integer(),
          capabilities: [atom()],
          entity_slug: String.t(),
          detected_at: DateTime.t(),
          source: :meta_registry
        }

  @type unavailable :: {:error, :unavailable}

  # ============================================================================
  # Patterns — from the real meta-registry (no RNG)
  # ============================================================================

  @doc """
  Returns real patterns derived from the platform meta-registry entities.

  Confidence is a real popularity signal: each entity's capabilities are scored
  by how frequently that capability appears across the whole registry
  (`get_statistics/0.by_capability`), normalised to `[0.0, 1.0]`. No randomness.

  Returns `{:error, :unavailable}` when the meta-registry is not running.
  """
  @spec patterns(keyword()) :: {:ok, [pattern()]} | unavailable()
  def patterns(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    api = meta_registry_api()

    with pid when is_pid(pid) <- Process.whereis(meta_registry()),
         {:ok, entities} when is_list(entities) <-
           safe_apply(api, :get_all_entities, [[]]),
         {:ok, stats} when is_map(stats) <-
           safe_apply(api, :get_statistics, []) do
      freq = Map.get(stats, :by_capability, %{})
      max_freq = freq |> Map.values() |> Enum.max(fn -> 1 end) |> max(1)

      patterns =
        entities
        |> Enum.map(&entity_to_pattern(&1, freq, max_freq))
        |> Enum.sort_by(& &1.confidence, :desc)
        |> Enum.take(limit)

      {:ok, patterns}
    else
      _ -> {:error, :unavailable}
    end
  end

  @spec entity_to_pattern(map(), map(), pos_integer()) :: pattern()
  defp entity_to_pattern(entity, freq, max_freq) do
    capabilities = Map.get(entity, :capabilities, [])

    confidence =
      case capabilities do
        [] ->
          0.0

        caps ->
          caps
          |> Enum.map(fn cap -> Map.get(freq, cap, 0) / max_freq end)
          |> mean()
          |> Float.round(4)
      end

    %{
      type: Map.get(entity, :type, :unknown),
      confidence: confidence,
      participants: length(capabilities),
      capabilities: capabilities,
      entity_slug: Map.get(entity, :slug, ""),
      detected_at: now(),
      source: :meta_registry
    }
  end

  # ============================================================================
  # Live activity — from the real telemetry aggregator (no RNG)
  # ============================================================================

  @doc """
  Returns real platform activity from the telemetry event aggregator: total
  events observed, distinct event types, and per-event rates. Deltas in these
  are a genuine "emergence/activity" signal.

  Returns `{:error, :unavailable}` when the aggregator is not running.
  """
  @spec activity() :: {:ok, map()} | unavailable()
  def activity do
    with pid when is_pid(pid) <- Process.whereis(@event_aggregator),
         stats when is_map(stats) <-
           safe_apply(PrismaticTelemetry.EventAggregator, :get_stats, []) do
      {:ok,
       %{
         total_events: Map.get(stats, :total_events, 0),
         unique_event_types: Map.get(stats, :unique_event_types, 0),
         event_rates: Map.get(stats, :event_rates, %{}),
         top_events: Map.get(stats, :top_events, [])
       }}
    else
      _ -> {:error, :unavailable}
    end
  end

  # ============================================================================
  # Intelligence quality — outcome-grounded (no RNG)
  # ============================================================================

  @doc """
  Returns real intelligence-quality statistics from the evaluation pipeline:
  outcome-grounded pass-rate and average deviation between decisions and actual
  outcomes. This is the genuine source for an `intelligence_gain` signal.

  Returns `{:error, :unavailable}` when the pipeline is not running.
  """
  @spec intelligence_stats() :: {:ok, map()} | unavailable()
  def intelligence_stats do
    mod = PrismaticIntelligence.Evaluation.Pipeline

    with true <- Code.ensure_loaded?(mod),
         true <- function_exported?(mod, :statistics, 0),
         pid when is_pid(pid) <- Process.whereis(mod),
         stats when is_map(stats) <- mod.statistics() do
      {:ok,
       %{
         total: Map.get(stats, :total, 0),
         pass_rate: Map.get(stats, :pass_rate, 0.0),
         avg_deviation: Map.get(stats, :avg_deviation, 0.0)
       }}
    else
      _ -> {:error, :unavailable}
    end
  end

  # ============================================================================
  # Observation store — real ETS blackboard (no RNG)
  # ============================================================================

  @doc """
  Persists a real observation frame into the always-on blackboard memory so it
  can be queried later. Returns `{:error, :unavailable}` if the blackboard is not
  running.
  """
  @spec store_observation(map()) :: :ok | unavailable()
  def store_observation(frame) when is_map(frame) do
    with pid when is_pid(pid) <- Process.whereis(@blackboard_memory),
         :ok <- safe_apply(PrismaticBlackboard.Memory, :put, [@blackboard_memory, frame]) do
      :ok
    else
      _ -> {:error, :unavailable}
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  @spec mean([number()]) :: float()
  defp mean([]), do: 0.0
  defp mean(nums), do: Enum.sum(nums) / length(nums)

  @spec now() :: DateTime.t()
  defp now, do: DateTime.utc_now() |> DateTime.truncate(:second)

  # Guarded apply into a sibling umbrella app that is loaded at runtime but not a
  # compile-time dependency. Returns the callee's value, or {:error, :unavailable}
  # if the module/function is not available.
  @spec safe_apply(module(), atom(), [term()]) :: term() | unavailable()
  defp safe_apply(mod, fun, args) do
    if Code.ensure_loaded?(mod) and function_exported?(mod, fun, length(args)) do
      apply(mod, fun, args)
    else
      {:error, :unavailable}
    end
  end
end
