# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Covered by registry tests
defmodule Prismatic.PrismaticUI.WidgetRegistry do
  require Logger

  @moduledoc """
  Central registry for Prismatic runtime widgets.

  The registry is intentionally **stateless** in this foundation pass:
  it materialises a deterministic mapping from widget id to adapter
  module, and computes snapshots on demand. LiveViews call `list_widgets/1`
  on mount and `refresh_widget/2` from `handle_info/2`; no GenServer is
  required for the substrate.

  ## Foundational widgets

  | id                       | adapter                            | family        |
  | ------------------------ | ---------------------------------- | ------------- |
  | `:runtime_overview`      | `RuntimeAdapter`                   | runtime       |
  | `:telemetry_surface`     | `TelemetryAdapter`                 | runtime       |
  | `:topology_overview`     | `GraphAdapter`                     | topology      |
  | `:agent_orchestration`   | `AgentAdapter`                     | orchestration |
  | `:mcp_surface`           | `MCPAdapter`                       | mcp           |
  | `:quality_gates`         | `QualityAdapter`                   | quality       |
  | `:evidence_chain`        | `EvidenceAdapter`                  | evidence      |
  | `:monte_carlo_surface`   | `SimulationAdapter` (Monte Carlo)  | simulation    |
  | `:bifurcation_surface`   | `SimulationAdapter` (bifurcation)  | simulation    |
  | `:demo_fallback`         | `DemoFallbackAdapter`              | runtime       |
  """

  alias Prismatic.PrismaticUI.Adapters

  alias Prismatic.PrismaticUI.{
    InteractionEvent,
    Provenance,
    WidgetContract
  }

  # ---------------------------------------------------------------------------
  # Static registry
  # ---------------------------------------------------------------------------

  @entries [
    {:runtime_overview, Adapters.RuntimeAdapter, %{}},
    {:telemetry_surface, Adapters.TelemetryAdapter, %{}},
    {:topology_overview, Adapters.GraphAdapter, %{}},
    {:agent_orchestration, Adapters.AgentAdapter, %{}},
    {:mcp_surface, Adapters.MCPAdapter, %{}},
    {:quality_gates, Adapters.QualityAdapter, %{}},
    {:evidence_chain, Adapters.EvidenceAdapter, %{}},
    {:monte_carlo_surface, Adapters.SimulationAdapter, %{variant: :monte_carlo}},
    {:bifurcation_surface, Adapters.SimulationAdapter, %{variant: :bifurcation}},
    {:demo_fallback, Adapters.DemoFallbackAdapter, %{}}
  ]

  @type filter_key :: :family | :status | :demo? | :source_type
  @type filters :: %{optional(filter_key()) => term()}

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc "Lists every registered widget as a fresh `WidgetContract`."
  @spec list_widgets() :: [WidgetContract.t()]
  def list_widgets, do: list_widgets(%{})

  @doc "Lists widgets matching the given filter map."
  @spec list_widgets(filters() | keyword()) :: [WidgetContract.t()]
  def list_widgets(filters) when is_list(filters), do: list_widgets(Map.new(filters))

  def list_widgets(%{} = filters) do
    @entries
    |> Enum.map(fn {id, adapter, _params} ->
      case get_widget(id) do
        {:ok, contract} -> contract
        {:error, reason} -> build_error_contract(id, adapter, reason)
      end
    end)
    |> apply_filters(filters)
  end

  @doc "Returns a snapshot for the given widget id."
  @spec get_widget(atom() | String.t()) ::
          {:ok, WidgetContract.t()} | {:error, :unknown_widget | term()}
  def get_widget(id) do
    case find_entry(id) do
      {:ok, {_id, adapter, params}} -> safe_snapshot(adapter, params)
      :error -> {:error, :unknown_widget}
    end
  end

  @doc "Refreshes a widget by id, optionally merging additional params."
  @spec refresh_widget(atom() | String.t(), map()) ::
          {:ok, WidgetContract.t()} | {:error, :unknown_widget | term()}
  def refresh_widget(id, extra_params \\ %{}) do
    case find_entry(id) do
      {:ok, {_id, adapter, base_params}} ->
        safe_snapshot(adapter, Map.merge(base_params, extra_params))

      :error ->
        {:error, :unknown_widget}
    end
  end

  @doc "Refreshes all widgets matching the given filter map."
  @spec refresh_all(filters()) :: [WidgetContract.t()]
  def refresh_all(filters \\ %{}), do: list_widgets(filters)

  @doc """
  Routes an interaction event to its widget adapter.

  Returns `{:ok, ack}` where `ack` carries any adapter-level reply, or
  `{:error, reason}`. The runtime LiveView records every event in its
  event log regardless of adapter response.
  """
  @spec handle_event(atom() | String.t(), atom(), map(), map()) ::
          {:ok, map()} | {:error, term()}
  def handle_event(widget_id, event_type, payload \\ %{}, user_context \\ %{}) do
    event =
      InteractionEvent.new(%{
        widget_id: widget_id,
        event_type: event_type,
        payload: payload,
        user_context: user_context
      })

    case find_entry(widget_id) do
      {:ok, {_id, adapter, _params}} ->
        if function_exported?(adapter, :handle_interaction, 2) do
          adapter.handle_interaction(event, %{})
        else
          {:ok, %{event: event, ack: :noop}}
        end

      :error ->
        {:error, :unknown_widget}
    end
  end

  @doc "Returns the canonical list of widget families."
  @spec widget_families() :: [WidgetContract.family()]
  def widget_families, do: WidgetContract.families()

  @doc "Returns the canonical list of widget capabilities."
  @spec widget_capabilities() :: [WidgetContract.capability()]
  def widget_capabilities, do: WidgetContract.capabilities()

  @doc "Returns the canonical list of registered widget ids."
  @spec widget_ids() :: [atom()]
  def widget_ids, do: Enum.map(@entries, fn {id, _, _} -> id end)

  @doc """
  Returns a per-source-type health summary based on the most recent
  snapshot. Used by the runtime LiveView's status strip.
  """
  @spec source_health() :: %{required(Provenance.source_type()) => map()}
  def source_health do
    list_widgets()
    |> Enum.group_by(fn %WidgetContract{provenance: prov} ->
      if is_nil(prov), do: :unknown, else: prov.source_type
    end)
    |> Enum.into(%{}, fn {source_type, contracts} ->
      total = length(contracts)
      demo = Enum.count(contracts, & &1.demo?)
      real = total - demo

      {source_type,
       %{
         total: total,
         real: real,
         demo: demo,
         confidence_avg: average_confidence(contracts)
       }}
    end)
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp find_entry(id) do
    case Enum.find(@entries, fn {entry_id, _, _} -> entry_id == id end) do
      nil -> :error
      entry -> {:ok, entry}
    end
  end

  defp safe_snapshot(adapter, params) do
    adapter.snapshot(params)
  rescue
    error in [
      UndefinedFunctionError,
      ArgumentError,
      KeyError,
      MatchError,
      FunctionClauseError,
      RuntimeError,
      ErlangError
    ] ->
      {:error, {:adapter_crash, adapter, error}}
  catch
    kind, reason -> {:error, {:adapter_throw, adapter, {kind, reason}}}
  end

  # Bounded representation of an error reason. Adapter crashes may carry
  # deeply nested exception structs; capping the inspected form prevents
  # unbounded log lines and over-sized WidgetContract payloads in
  # high-churn failure scenarios.
  @inspect_cap 240

  defp render_reason(reason) do
    reason
    |> inspect(limit: 12, printable_limit: 200)
    |> case do
      s when byte_size(s) <= @inspect_cap -> s
      s -> binary_part(s, 0, @inspect_cap - 1) <> "…"
    end
  end

  @doc false
  # Builds an observable error-state contract instead of silently dropping
  # the failed adapter. The UI renders these with status: :error so
  # operators have a visible signal that something is wrong rather than
  # a quietly shrinking widget list. The contract construction itself is
  # guarded — if WidgetContract.new/1 ever rejects the error shape we fall
  # back to a struct-literal so list_widgets/1 never crashes the caller.
  #
  # Public (with @doc false) for direct regression coverage from the
  # widget registry test — exercises both the happy path and the inner
  # rescue clause without requiring runtime adapter crash injection.
  def build_error_contract(id, adapter, reason) do
    rendered = render_reason(reason)

    Logger.warning(
      "[WidgetRegistry] adapter #{inspect(adapter)} for widget #{inspect(id)} failed: #{rendered}"
    )

    fallback_provenance = %Prismatic.PrismaticUI.Provenance{
      source_type: :runtime,
      source_module: nil,
      source_label: "WidgetRegistry · error contract",
      real_data?: false,
      demo?: true,
      confidence: 0.0,
      evidence_refs: [],
      generated_at: DateTime.utc_now(),
      warnings: ["adapter crashed: " <> rendered]
    }

    try do
      WidgetContract.new(%{
        id: id,
        key: id,
        title: "#{id} · adapter error",
        subtitle: "#{inspect(adapter)} failed",
        type: :metric_panel,
        family: :runtime,
        status: :error,
        error: rendered,
        errors: [rendered],
        payload: %{metrics: []},
        provenance: fallback_provenance
      })
    rescue
      _ in [ArgumentError, KeyError, MatchError, FunctionClauseError, RuntimeError] ->
        # Last-resort struct literal: bypasses WidgetContract.new/1
        # validation so list_widgets/1 still returns ONE contract per
        # registered entry even if the error path itself misbehaves.
        %WidgetContract{
          id: id,
          key: id,
          title: "#{id} · adapter error",
          subtitle: "#{inspect(adapter)} failed (contract validation also failed)",
          type: :metric_panel,
          family: :runtime,
          status: :error,
          capabilities: [],
          params: %{},
          refresh_interval_ms: 5_000,
          last_updated_at: DateTime.utc_now(),
          provenance: fallback_provenance,
          confidence: 0.0,
          payload: nil,
          demo?: true,
          stale?: false,
          error: rendered,
          errors: [rendered]
        }
    end
  end

  defp apply_filters(contracts, filters) when map_size(filters) == 0, do: contracts

  defp apply_filters(contracts, filters) do
    Enum.filter(contracts, &matches_filters?(&1, filters))
  end

  defp matches_filters?(%WidgetContract{} = c, filters) do
    Enum.all?(filters, fn
      {:family, family} -> c.family == family
      {:status, status} -> c.status == status
      {:demo?, demo?} -> c.demo? == demo?
      {:source_type, type} -> c.provenance && c.provenance.source_type == type
      _ -> true
    end)
  end

  defp average_confidence([]), do: 0.0

  defp average_confidence(contracts) do
    sum = Enum.reduce(contracts, 0.0, fn c, acc -> acc + (c.confidence || 0.0) end)
    Float.round(sum / length(contracts), 2)
  end
end
