# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure value object
defmodule Prismatic.PrismaticUI.WidgetContract do
  @moduledoc """
  Self-describing contract for a single Prismatic runtime widget.

  Every widget the dashboard renders is normalised into this struct.
  Carries identity, family taxonomy, runtime params, last-known snapshot,
  refresh policy, provenance, capabilities, and lifecycle markers
  (`demo?`, `stale?`, `errors`).

  Family taxonomy:

    * `:topology`      — graph / relationship / signal propagation
    * `:runtime`       — BEAM / processes / health
    * `:orchestration` — coordination / agents / workflows
    * `:evidence`      — audit / provenance / chains
    * `:simulation`    — Monte Carlo / bifurcation / scenarios
    * `:quality`       — gates / tests / credo / dialyzer
    * `:agent`         — individual agent introspection
    * `:mcp`           — MCP servers / tools / schemas
    * `:storage`       — DB / ETS / cache health
    * `:security`      — SEAL / threat / posture
    * `:doctrine`      — pillar compliance
  """

  alias Prismatic.PrismaticUI.Provenance

  @enforce_keys [:id, :key, :title, :type, :family]
  defstruct [
    :id,
    :key,
    :title,
    :subtitle,
    :type,
    :family,
    :variant,
    :status,
    :data_source,
    :provenance,
    :payload,
    :last_updated_at,
    :error,
    capabilities: [],
    params: %{},
    refresh_interval_ms: 5_000,
    confidence: 0.0,
    demo?: true,
    stale?: false,
    errors: []
  ]

  @type family ::
          :topology
          | :runtime
          | :orchestration
          | :evidence
          | :simulation
          | :quality
          | :agent
          | :mcp
          | :storage
          | :security
          | :doctrine

  @type widget_type ::
          :metric_panel
          | :graph_panel
          | :temporal_panel
          | :simulation_panel
          | :command_panel
          | :inspector_panel
          | :composite_panel

  @type capability ::
          :refresh
          | :inspect
          | :pin
          | :expand
          | :select
          | :filter
          | :drilldown
          | :simulate
          | :time_range

  @type status :: :ok | :loading | :stale | :error | :empty | :unknown

  @type t :: %__MODULE__{
          id: atom() | String.t(),
          key: String.t(),
          title: String.t(),
          subtitle: String.t() | nil,
          type: widget_type(),
          family: family(),
          variant: atom() | nil,
          status: status(),
          capabilities: [capability()],
          params: map(),
          refresh_interval_ms: non_neg_integer(),
          last_updated_at: DateTime.t() | nil,
          data_source: map() | nil,
          provenance: Provenance.t() | nil,
          confidence: float(),
          payload: any(),
          demo?: boolean(),
          stale?: boolean(),
          error: term() | nil,
          errors: [term()]
        }

  @families [
    :topology,
    :runtime,
    :orchestration,
    :evidence,
    :simulation,
    :quality,
    :agent,
    :mcp,
    :storage,
    :security,
    :doctrine
  ]

  @widget_types [
    :metric_panel,
    :graph_panel,
    :temporal_panel,
    :simulation_panel,
    :command_panel,
    :inspector_panel,
    :composite_panel
  ]

  @capabilities [
    :refresh,
    :inspect,
    :pin,
    :expand,
    :select,
    :filter,
    :drilldown,
    :simulate,
    :time_range
  ]

  @statuses [:ok, :loading, :stale, :error, :empty, :unknown]

  @doc "Returns the canonical list of valid families."
  @spec families() :: [family()]
  def families, do: @families

  @doc "Returns the canonical list of valid widget types."
  @spec widget_types() :: [widget_type()]
  def widget_types, do: @widget_types

  @doc "Returns the canonical list of capabilities a widget may declare."
  @spec capabilities() :: [capability()]
  def capabilities, do: @capabilities

  @doc "Builds a widget contract from a map or keyword list."
  @spec new(map() | keyword()) :: t()
  def new(attrs) when is_list(attrs), do: new(Map.new(attrs))

  def new(%{} = attrs) do
    provenance = Map.get(attrs, :provenance)
    demo? = Map.get(attrs, :demo?, provenance && provenance.demo?) || false

    %__MODULE__{
      id: Map.fetch!(attrs, :id),
      key: Map.fetch!(attrs, :key),
      title: Map.fetch!(attrs, :title),
      subtitle: Map.get(attrs, :subtitle),
      type: Map.fetch!(attrs, :type),
      family: Map.fetch!(attrs, :family),
      variant: Map.get(attrs, :variant),
      status: Map.get(attrs, :status, :ok),
      capabilities: Map.get(attrs, :capabilities, []),
      params: Map.get(attrs, :params, %{}),
      refresh_interval_ms: Map.get(attrs, :refresh_interval_ms, 5_000),
      last_updated_at: Map.get(attrs, :last_updated_at, DateTime.utc_now()),
      data_source: Map.get(attrs, :data_source),
      provenance: provenance,
      confidence: Map.get(attrs, :confidence, provenance && provenance.confidence) || 0.0,
      payload: Map.get(attrs, :payload),
      demo?: demo?,
      stale?: Map.get(attrs, :stale?, false),
      error: Map.get(attrs, :error),
      errors: Map.get(attrs, :errors, [])
    }
    |> validate!()
  end

  @doc "Marks a contract as stale (e.g. last refresh exceeded interval)."
  @spec mark_stale(t()) :: t()
  def mark_stale(%__MODULE__{} = contract), do: %{contract | stale?: true, status: :stale}

  @doc "Marks a contract as in error state, storing the reason."
  @spec mark_error(t(), term()) :: t()
  def mark_error(%__MODULE__{} = contract, reason) do
    %{contract | status: :error, error: reason, errors: [reason | contract.errors]}
  end

  @doc "Returns true if the widget declares the given capability."
  @spec capable?(t(), capability()) :: boolean()
  def capable?(%__MODULE__{capabilities: caps}, cap), do: cap in caps

  defp validate!(%__MODULE__{family: family, type: type, status: status, capabilities: caps} = c) do
    cond do
      family not in @families ->
        raise ArgumentError,
              "invalid family #{inspect(family)}; expected one of #{inspect(@families)}"

      type not in @widget_types ->
        raise ArgumentError,
              "invalid widget type #{inspect(type)}; expected one of #{inspect(@widget_types)}"

      status not in @statuses ->
        raise ArgumentError,
              "invalid status #{inspect(status)}; expected one of #{inspect(@statuses)}"

      Enum.any?(caps, fn cap -> cap not in @capabilities end) ->
        raise ArgumentError,
              "invalid capability in #{inspect(caps)}; allowed #{inspect(@capabilities)}"

      true ->
        c
    end
  end
end
