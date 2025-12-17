defmodule PrismaticNabla.Types.Signal do
  @moduledoc """
  Signal type for raw perception data.

  Represents a single signal extracted from raw sensory input,
  carrying modality information, content, and confidence metrics.
  """

  alias PrismaticNabla.Types.Modality

  @type t :: %__MODULE__{
          modality: Modality.t(),
          content: term(),
          confidence: float(),
          source: atom(),
          timestamp: DateTime.t(),
          metadata: map()
        }

  @enforce_keys [:modality, :content, :confidence, :source, :timestamp]
  defstruct [
    :modality,
    :content,
    :confidence,
    :source,
    :timestamp,
    metadata: %{}
  ]

  @doc """
  Creates a new Signal struct.

  ## Options
  - `:modality` - The modality type (required)
  - `:content` - The signal content (required)
  - `:confidence` - Confidence score 0.0-1.0 (required)
  - `:source` - Source identifier atom (required)
  - `:timestamp` - DateTime of signal creation (required)
  - `:metadata` - Optional metadata map (default: %{})

  ## Examples

      iex> Signal.new(modality: :text, content: "hello", confidence: 0.9, source: :raw_perception, timestamp: DateTime.utc_now())
      %Signal{modality: :text, content: "hello", confidence: 0.9, ...}
  """
  @spec new(keyword()) :: t()
  def new(opts) when is_list(opts) do
    %__MODULE__{
      modality: Keyword.fetch!(opts, :modality),
      content: Keyword.fetch!(opts, :content),
      confidence: Keyword.fetch!(opts, :confidence),
      source: Keyword.fetch!(opts, :source),
      timestamp: Keyword.fetch!(opts, :timestamp),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Returns the current confidence value of a signal.
  """
  @spec current_confidence(t()) :: float()
  def current_confidence(%__MODULE__{confidence: confidence}), do: confidence
end
