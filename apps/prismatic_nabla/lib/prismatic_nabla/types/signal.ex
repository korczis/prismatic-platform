defmodule PrismaticNabla.Types.Signal do
  @moduledoc """
  Signal type for raw perception data.

  Represents a single signal extracted from raw sensory input,
  carrying modality information, content, and confidence metrics.
  """

  alias PrismaticNabla.Types.Modality

  @type t :: %__MODULE__{
          id: String.t(),
          modality: Modality.t(),
          content: term(),
          confidence: float(),
          source: atom(),
          timestamp: DateTime.t(),
          metadata: map()
        }

  @enforce_keys [:modality, :content, :confidence, :source, :timestamp]
  defstruct [
    :id,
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
      id: Keyword.get_lazy(opts, :id, fn -> generate_id() end),
      modality: Keyword.fetch!(opts, :modality),
      content: Keyword.fetch!(opts, :content),
      confidence: Keyword.fetch!(opts, :confidence),
      source: Keyword.fetch!(opts, :source),
      timestamp: Keyword.fetch!(opts, :timestamp),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Generates a unique signal ID.
  """
  @spec generate_id() :: String.t()
  def generate_id do
    "sig_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  @doc """
  Returns the current confidence value of a signal.

  Handles both Signal structs and plain maps for compatibility.
  """
  @spec current_confidence(t() | map()) :: float()
  def current_confidence(%__MODULE__{confidence: confidence}), do: confidence
  def current_confidence(%{confidence: confidence}) when is_number(confidence), do: confidence
  def current_confidence(_), do: 0.5

  @doc """
  Normalizes input to a Signal struct.

  Converts raw maps to Signal structs, passes through existing structs unchanged.
  Auto-generates ID if not provided in raw maps.
  """
  @spec normalize(t() | map()) :: t()
  def normalize(%__MODULE__{} = signal), do: signal

  def normalize(map) when is_map(map) do
    %__MODULE__{
      id: Map.get_lazy(map, :id, fn -> generate_id() end),
      modality: Map.fetch!(map, :modality),
      content: Map.fetch!(map, :content),
      confidence: Map.fetch!(map, :confidence),
      source: Map.fetch!(map, :source),
      timestamp: Map.fetch!(map, :timestamp),
      metadata: Map.get(map, :metadata, %{})
    }
  end

  @doc """
  Extracts the ID from a signal (struct or raw map).

  Auto-generates ID for raw maps that lack one.
  """
  @spec get_id(t() | map()) :: String.t()
  def get_id(%__MODULE__{id: id}), do: id
  def get_id(%{id: id}) when is_binary(id), do: id
  def get_id(%{} = _map), do: generate_id()
end
