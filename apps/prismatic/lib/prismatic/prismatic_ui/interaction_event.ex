# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure value object
defmodule Prismatic.PrismaticUI.InteractionEvent do
  @moduledoc """
  User-originated event flowing from the dashboard into Prismatic's
  widget runtime.

  Every interaction (clicking a widget, selecting a node, refreshing a
  panel) is materialised as an `InteractionEvent` so the runtime can
  audit, replay, and surface a coherent event log.
  """

  @enforce_keys [:widget_id, :event_type]
  defstruct [
    :id,
    :widget_id,
    :event_type,
    :timestamp,
    :correlation_id,
    payload: %{},
    user_context: %{}
  ]

  @type event_type ::
          :select
          | :refresh
          | :refresh_all
          | :inspect
          | :pin
          | :unpin
          | :expand
          | :collapse
          | :filter
          | :node_select
          | :edge_select
          | :metric_select
          | :simulation_run
          | :time_range_change
          | :pause_refresh
          | :resume_refresh

  @type t :: %__MODULE__{
          id: String.t() | nil,
          widget_id: atom() | String.t(),
          event_type: event_type(),
          payload: map(),
          user_context: map(),
          timestamp: DateTime.t() | nil,
          correlation_id: String.t() | nil
        }

  @valid_event_types [
    :select,
    :refresh,
    :refresh_all,
    :inspect,
    :pin,
    :unpin,
    :expand,
    :collapse,
    :filter,
    :node_select,
    :edge_select,
    :metric_select,
    :simulation_run,
    :time_range_change,
    :pause_refresh,
    :resume_refresh
  ]

  @doc "Builds an interaction event."
  @spec new(map() | keyword()) :: t()
  def new(attrs) when is_list(attrs), do: new(Map.new(attrs))

  def new(%{} = attrs) do
    %__MODULE__{
      id: Map.get(attrs, :id, generate_id()),
      widget_id: Map.fetch!(attrs, :widget_id),
      event_type: Map.fetch!(attrs, :event_type),
      payload: Map.get(attrs, :payload, %{}),
      user_context: Map.get(attrs, :user_context, %{}),
      timestamp: Map.get(attrs, :timestamp, DateTime.utc_now()),
      correlation_id: Map.get(attrs, :correlation_id)
    }
    |> validate!()
  end

  @doc "Returns the canonical list of valid event types."
  @spec event_types() :: [event_type()]
  def event_types, do: @valid_event_types

  defp validate!(%__MODULE__{event_type: event_type} = event) do
    if event_type in @valid_event_types do
      event
    else
      raise ArgumentError,
            "invalid event_type #{inspect(event_type)}; expected one of #{inspect(@valid_event_types)}"
    end
  end

  defp generate_id do
    "evt_" <> (:crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false))
  end
end
