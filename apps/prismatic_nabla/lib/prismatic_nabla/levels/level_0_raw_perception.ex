defmodule PrismaticNabla.Levels.RawPerception do
  @moduledoc """
  # Level 0 - Raw Perception

  Subsymbolic input processing - the foundational layer that processes
  sensory data before semantic encoding. This is the entry point for
  all external stimuli into the NABLA-Infinity framework.

  ## Overview

  Raw Perception is the first processing level in the NABLA hierarchy. It receives
  unstructured input (binary data, text, structures) and converts it into normalized
  signals that higher levels can process. No interpretation happens here - only
  extraction and normalization.

  ## CRITICAL DESIGN PRINCIPLE

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │  Level 0 does NOT interpret. Level 0 EXTRACTS.                  │
  │                                                                 │
  │  Input: Raw binary, text, or structured data                    │
  │  Output: Normalized signals with modality tags                  │
  │                                                                 │
  │  No beliefs formed here. No conclusions drawn.                  │
  │  Just clean signal extraction with timestamps.                  │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Responsibilities

  | Function | Description | Axiom Enforced |
  |----------|-------------|----------------|
  | **Modality Detection** | Classify input type | None (pre-axiom) |
  | **Normalization** | Convert to standard format | None |
  | **Signal Extraction** | Extract atomic signals | Axiom 4 (timestamps) |
  | **Encoding** | Package for Level 1 | None |

  ## Modalities Supported

  | Modality | Detection Method | Examples |
  |----------|------------------|----------|
  | `:visual` | Magic bytes (JPEG, PNG, GIF) | Images, video frames |
  | `:textual` | UTF-8 string detection | Raw text, tokens |
  | `:auditory` | Magic bytes (WAV, MP3) | Audio features |
  | `:structured` | Map/list type check | JSON, XML, data structures |
  | `:temporal` | Timestamp field presence | Time-series, sequences |
  | `:unknown` | Fallback | Unrecognized formats |

  ## Processing Pipeline

  ```
  Input → Detect Modality → Normalize → Extract Signals → Encode → Output

  1. detect_modality/2  - Classify the input type
  2. normalize_input/2  - Convert to standard format
  3. extract_signals/2  - Extract atomic signal units
  4. encode_perception/2 - Package with metadata
  ```

  ## Usage Example

      # Process textual input
      iex> {:ok, result} = RawPerception.process("Hello world", %{})
      iex> result.modalities_detected
      [:textual]
      iex> length(result.signals) > 0
      true

      # Process structured input
      iex> {:ok, result} = RawPerception.process(%{key: "value"}, %{})
      iex> result.modalities_detected
      [:structured]

      # Detect modality directly
      iex> RawPerception.detect_modality("some text")
      {:ok, :textual}

  ## Cross-References

  - `PrismaticNabla.Types.Signal` - Signal struct definition
  - `PrismaticNabla.Types.Modality` - Modality type definitions
  - `PrismaticNabla.Levels.BeliefFormation` - Level 1, receives our output
  - `PrismaticNabla.Levels.LevelBehaviour` - Behaviour we implement
  - `PrismaticNabla.Axioms` - Axiom 4 (time decay) requires timestamps

  ## Output Schema

  The `process/2` function returns:

  ```elixir
  {:ok, %{
    signals: [%Signal{...}, ...],      # Extracted signals
    modalities_detected: [:textual],    # What modalities found
    encoding: %{...},                   # Encoding metadata
    confidence: 0.85,                   # Average signal confidence
    timestamp: ~U[2024-01-01 00:00:00Z] # Processing timestamp
  }}
  ```

  See: NABLA-Infinity Architecture Specification, Section 1.0 (Raw Perception)
  """

  @behaviour PrismaticNabla.Levels.LevelBehaviour

  alias PrismaticNabla.Types.{Signal, Modality}

  @type raw_input :: binary() | String.t() | map() | list()
  @type perception_result :: %{
          signals: [Signal.t()],
          modalities_detected: [Modality.t()],
          confidence: float(),
          timestamp: DateTime.t()
        }

  @modalities [:visual, :textual, :auditory, :structured, :temporal, :unknown]

  defstruct [
    :input_data,
    :detected_modality,
    :extracted_signals,
    :encoding,
    :metadata,
    :processed_at
  ]

  @type t :: %__MODULE__{
          input_data: raw_input(),
          detected_modality: Modality.t(),
          extracted_signals: [Signal.t()],
          encoding: map(),
          metadata: map(),
          processed_at: DateTime.t()
        }

  @impl PrismaticNabla.Levels.LevelBehaviour
  @doc """
  Process raw input and extract signals.
  """
  @spec process(raw_input(), map() | keyword()) :: {:ok, perception_result()} | {:error, term()}
  def process(input, _context \\ %{})

  def process(input, context) when is_map(context) do
    opts = Map.get(context, :opts, [])
    do_process(input, opts)
  end

  def process(input, opts) when is_list(opts), do: do_process(input, opts)

  defp do_process(input, opts) do
    with {:ok, modality} <- detect_modality(input, opts),
         {:ok, normalized} <- normalize_input(input, modality),
         {:ok, signals} <- extract_signals(normalized, modality),
         {:ok, encoded} <- encode_perception(signals, modality) do
      {:ok,
       %{
         signals: signals,
         modalities_detected: [modality],
         encoding: encoded,
         confidence: calculate_perception_confidence(signals),
         timestamp: DateTime.utc_now()
       }}
    end
  end

  @doc """
  Detect the modality of the input.
  """
  @spec detect_modality(raw_input(), keyword()) :: {:ok, Modality.t()} | {:error, term()}
  def detect_modality(input, opts \\ [])

  def detect_modality(input, _opts) when is_binary(input) do
    cond do
      image_binary?(input) -> {:ok, :visual}
      audio_binary?(input) -> {:ok, :auditory}
      true -> {:ok, :textual}
    end
  end

  def detect_modality(input, _opts) when is_map(input) do
    {:ok, :structured}
  end

  def detect_modality(input, _opts) when is_list(input) do
    if temporal_sequence?(input) do
      {:ok, :temporal}
    else
      {:ok, :structured}
    end
  end

  def detect_modality(_input, _opts), do: {:ok, :unknown}

  @doc """
  Normalize input to a standard internal format.
  """
  @spec normalize_input(raw_input(), Modality.t()) :: {:ok, map()} | {:error, term()}
  def normalize_input(input, modality) do
    case modality do
      :textual -> normalize_textual(input)
      :structured -> normalize_structured(input)
      :visual -> normalize_visual(input)
      :auditory -> normalize_auditory(input)
      :temporal -> normalize_temporal(input)
      :unknown -> {:ok, %{raw: input, type: :unknown}}
    end
  end

  @doc """
  Extract signals from normalized input.
  """
  @spec extract_signals(map(), Modality.t()) :: {:ok, [Signal.t()]} | {:error, term()}
  def extract_signals(normalized, modality) do
    signals =
      normalized
      |> extract_features(modality)
      |> Enum.map(fn feature ->
        Signal.new(
          modality: modality,
          content: feature.content,
          confidence: feature.confidence,
          source: :raw_perception,
          timestamp: DateTime.utc_now()
        )
      end)

    {:ok, signals}
  end

  @doc """
  Returns all supported modalities.
  """
  @spec modalities() :: [Modality.t()]
  def modalities, do: @modalities

  # Behaviour callbacks

  @impl PrismaticNabla.Levels.LevelBehaviour
  @doc """
  Returns the level number (0 for raw perception).
  """
  @spec level() :: non_neg_integer()
  def level, do: 0

  @impl PrismaticNabla.Levels.LevelBehaviour
  @doc """
  Returns the human-readable name for this level.
  """
  @spec name() :: String.t()
  def name, do: "Raw Perception"

  @impl PrismaticNabla.Levels.LevelBehaviour
  @doc """
  Returns a description of what this level does.
  """
  @spec description() :: String.t()
  def description,
    do:
      "Subsymbolic input processing - the foundational layer that processes sensory data before semantic encoding"

  @impl PrismaticNabla.Levels.LevelBehaviour
  @doc """
  Validates input before processing.
  """
  @spec validate_input(raw_input()) :: :ok | {:error, term()}
  def validate_input(input) when is_binary(input), do: :ok
  def validate_input(input) when is_map(input), do: :ok
  def validate_input(input) when is_list(input), do: :ok
  def validate_input(_input), do: {:error, :unsupported_input_type}

  # Private functions

  defp image_binary?(data) when is_binary(data) do
    # Check for common image magic bytes
    case data do
      # JPEG
      <<0xFF, 0xD8, 0xFF, _rest::binary>> -> true
      # PNG
      <<0x89, 0x50, 0x4E, 0x47, _rest::binary>> -> true
      # GIF
      <<0x47, 0x49, 0x46, _rest::binary>> -> true
      _ -> false
    end
  end

  defp audio_binary?(data) when is_binary(data) do
    # Check for common audio magic bytes
    case data do
      # WAV
      <<"RIFF", _rest::binary>> -> true
      # MP3
      <<0xFF, 0xFB, _rest::binary>> -> true
      # MP3 with ID3
      <<"ID3", _rest::binary>> -> true
      _ -> false
    end
  end

  defp temporal_sequence?(list) when is_list(list) do
    Enum.all?(list, fn item ->
      is_map(item) and (Map.has_key?(item, :timestamp) or Map.has_key?(item, :t))
    end)
  end

  defp normalize_textual(input) when is_binary(input) do
    {:ok,
     %{
       text: input,
       tokens: tokenize(input),
       length: String.length(input),
       encoding: detect_encoding(input)
     }}
  end

  defp normalize_structured(input) when is_map(input) do
    {:ok,
     %{
       data: input,
       keys: Map.keys(input),
       depth: calculate_depth(input),
       type: :map
     }}
  end

  defp normalize_structured(input) when is_list(input) do
    {:ok,
     %{
       data: input,
       length: length(input),
       type: :list
     }}
  end

  defp normalize_visual(input) do
    {:ok,
     %{
       data: input,
       size: byte_size(input),
       type: :binary_image
     }}
  end

  defp normalize_auditory(input) do
    {:ok,
     %{
       data: input,
       size: byte_size(input),
       type: :binary_audio
     }}
  end

  defp normalize_temporal(input) when is_list(input) do
    {:ok,
     %{
       data: input,
       length: length(input),
       time_range: extract_time_range(input),
       type: :temporal_sequence
     }}
  end

  defp extract_features(normalized, :textual) do
    tokens = Map.get(normalized, :tokens, [])

    tokens
    |> Enum.chunk_every(5, 1, :discard)
    |> Enum.map(fn chunk ->
      %{
        content: Enum.join(chunk, " "),
        confidence: 0.9,
        type: :text_chunk
      }
    end)
  end

  defp extract_features(normalized, :structured) do
    data = Map.get(normalized, :data, %{})

    data
    |> flatten_map()
    |> Enum.map(fn {key, value} ->
      %{
        content: %{key: key, value: value},
        confidence: 1.0,
        type: :structured_field
      }
    end)
  end

  defp extract_features(normalized, _modality) do
    [%{content: normalized, confidence: 0.8, type: :raw_data}]
  end

  defp encode_perception(signals, modality) do
    {:ok,
     %{
       signal_count: length(signals),
       modality: modality,
       encoding_version: "1.0.0",
       encoded_at: DateTime.utc_now()
     }}
  end

  defp calculate_perception_confidence(signals) do
    if Enum.empty?(signals) do
      0.0
    else
      signals
      |> Enum.map(&Map.get(&1, :confidence, 0.5))
      |> Enum.sum()
      |> Kernel./(length(signals))
      |> Float.round(3)
    end
  end

  defp tokenize(text) when is_binary(text) do
    text
    |> String.downcase()
    |> String.split(~r/\s+/, trim: true)
  end

  defp detect_encoding(text) when is_binary(text) do
    if String.valid?(text), do: :utf8, else: :binary
  end

  defp calculate_depth(map, depth \\ 0)

  defp calculate_depth(map, depth) when is_map(map) and map == %{}, do: depth

  defp calculate_depth(map, depth) when is_map(map) do
    map
    |> Map.values()
    |> Enum.map(&calculate_depth(&1, depth + 1))
    |> Enum.max()
  end

  defp calculate_depth(_, depth), do: depth

  defp extract_time_range([]), do: {nil, nil}

  defp extract_time_range(list) do
    timestamps =
      list
      |> Enum.map(&(Map.get(&1, :timestamp) || Map.get(&1, :t)))
      |> Enum.reject(&is_nil/1)

    case timestamps do
      [] -> {nil, nil}
      ts -> {Enum.min(ts), Enum.max(ts)}
    end
  end

  defp flatten_map(map, prefix \\ "")

  defp flatten_map(list, _prefix) when is_list(list) do
    # Handle list input - convert to indexed map structure
    list
    |> Enum.with_index()
    |> Enum.flat_map(fn {item, idx} ->
      case item do
        item when is_map(item) ->
          flatten_map(item, "item_#{idx}")

        _ ->
          [{"item_#{idx}", item}]
      end
    end)
  end

  defp flatten_map(map, prefix) when is_map(map) do
    Enum.flat_map(map, fn {k, v} ->
      key = if prefix == "", do: to_string(k), else: "#{prefix}.#{k}"

      case v do
        v when is_map(v) -> flatten_map(v, key)
        _ -> [{key, v}]
      end
    end)
  end
end
