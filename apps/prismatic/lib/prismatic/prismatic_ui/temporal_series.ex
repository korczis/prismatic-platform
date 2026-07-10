# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure value object
defmodule Prismatic.PrismaticUI.TemporalSeries do
  @moduledoc """
  Time-indexed value series for Chart.js widgets, sparklines, and
  temporal panels.

  Points are kept as plain maps so they serialise into chart-hook JSON
  payloads without extra encoding work.
  """

  alias Prismatic.PrismaticUI.Provenance

  @enforce_keys [:key, :label, :points]
  defstruct [
    :key,
    :label,
    :points,
    :unit,
    :provenance,
    interval: :minute,
    confidence: 0.0
  ]

  @type point :: %{
          required(:timestamp) => DateTime.t() | non_neg_integer(),
          required(:value) => number(),
          optional(:confidence) => float(),
          optional(:metadata) => map()
        }

  @type interval :: :second | :minute | :five_minutes | :hour | :day | atom()

  @type t :: %__MODULE__{
          key: atom() | String.t(),
          label: String.t(),
          points: [point()],
          interval: interval(),
          unit: String.t() | nil,
          confidence: float(),
          provenance: Provenance.t() | nil
        }

  @doc "Builds a temporal series."
  @spec new(map() | keyword()) :: t()
  def new(attrs) when is_list(attrs), do: new(Map.new(attrs))

  def new(%{} = attrs) do
    %__MODULE__{
      key: Map.fetch!(attrs, :key),
      label: Map.fetch!(attrs, :label),
      points: Map.get(attrs, :points, []),
      interval: Map.get(attrs, :interval, :minute),
      unit: Map.get(attrs, :unit),
      confidence: Map.get(attrs, :confidence, 0.0),
      provenance: Map.get(attrs, :provenance)
    }
  end

  @doc """
  Returns the most recent point value, or nil for an empty series.

  Defensively handles malformed points (non-map elements or maps missing
  the `:value` key) by returning nil instead of raising — adapters can
  produce heterogeneous point shapes during transitional periods and the
  caller (WidgetRegistry.safe_snapshot) does not re-wrap post-construction
  errors.
  """
  @spec last_value(t()) :: number() | nil
  def last_value(%__MODULE__{points: []}), do: nil

  def last_value(%__MODULE__{points: points}) do
    case List.last(points) do
      %{value: value} -> value
      _ -> nil
    end
  end
end
