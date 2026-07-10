# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure value object
defmodule Prismatic.PrismaticUI.MetricSnapshot do
  @moduledoc """
  Point-in-time numeric metric with full provenance.

  Used by `metric_chip/1` and panel headers throughout the Prismatic
  runtime UI. UI formatting is a UI concern — this struct holds the raw
  values plus the optional `formatter` symbol that the component layer
  may interpret.
  """

  alias Prismatic.PrismaticUI.Provenance

  @enforce_keys [:key, :label, :value]
  defstruct [
    :key,
    :label,
    :value,
    :unit,
    :previous_value,
    :delta,
    :trend,
    :captured_at,
    :provenance,
    :formatter,
    confidence: 0.0,
    tone: :neutral
  ]

  @type trend :: :up | :down | :flat | nil
  @type tone :: Prismatic.PrismaticUI.tone()
  @type formatter :: :number | :percent | :duration_ms | :bytes | :count | :ratio | nil

  @type t :: %__MODULE__{
          key: atom() | String.t(),
          label: String.t(),
          value: number() | String.t(),
          unit: String.t() | nil,
          previous_value: number() | nil,
          delta: number() | nil,
          trend: trend(),
          tone: tone(),
          confidence: float(),
          captured_at: DateTime.t() | nil,
          provenance: Provenance.t() | nil,
          formatter: formatter()
        }

  @doc "Builds a metric snapshot from a map or keyword list."
  @spec new(map() | keyword()) :: t()
  def new(attrs) when is_list(attrs), do: new(Map.new(attrs))

  def new(%{} = attrs) do
    value = Map.fetch!(attrs, :value)
    previous = Map.get(attrs, :previous_value)

    %__MODULE__{
      key: Map.fetch!(attrs, :key),
      label: Map.fetch!(attrs, :label),
      value: value,
      unit: Map.get(attrs, :unit),
      previous_value: previous,
      delta: Map.get(attrs, :delta, compute_delta(value, previous)),
      trend: Map.get(attrs, :trend, infer_trend(value, previous)),
      tone: Map.get(attrs, :tone, :neutral),
      confidence: Map.get(attrs, :confidence, 0.0),
      captured_at: Map.get(attrs, :captured_at, DateTime.utc_now()),
      provenance: Map.get(attrs, :provenance),
      formatter: Map.get(attrs, :formatter)
    }
    |> validate!()
  end

  defp compute_delta(value, previous) when is_number(value) and is_number(previous),
    do: value - previous

  defp compute_delta(_, _), do: nil

  defp infer_trend(value, previous) when is_number(value) and is_number(previous) do
    cond do
      value > previous -> :up
      value < previous -> :down
      true -> :flat
    end
  end

  defp infer_trend(_, _), do: nil

  defp validate!(%__MODULE__{tone: tone} = snapshot) do
    if tone in Prismatic.PrismaticUI.tones() do
      snapshot
    else
      raise ArgumentError,
            "invalid tone #{inspect(tone)} for MetricSnapshot; expected one of #{inspect(Prismatic.PrismaticUI.tones())}"
    end
  end
end
