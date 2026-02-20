defmodule AppAiDrift.Detection.Signal do
  @moduledoc """
  Signal extraction from AI drift events.

  Provides functions to extract numeric values and multi-dimensional
  feature vectors from event payloads for statistical drift detection.
  """

  @doc """
  Extract a single numeric value from an event's payload.

  Extraction priority:
  1. `payload.features.value` (string or atom keys)
  2. `confidence` field on the event
  3. `payload.confidence` (string keys)

  Raises `ArgumentError` if no numeric value can be extracted.
  """
  @spec extract_value!(map()) :: number()
  def extract_value!(%{payload: %{"features" => %{"value" => value}}}) when is_number(value) do
    value
  end

  def extract_value!(%{payload: %{features: %{value: value}}}) when is_number(value) do
    value
  end

  def extract_value!(%{confidence: value}) when is_number(value) do
    value
  end

  def extract_value!(%{payload: %{"confidence" => value}}) when is_number(value) do
    value
  end

  def extract_value!(event) do
    raise ArgumentError, "Cannot extract numeric value from event: #{inspect(event)}"
  end

  @doc """
  Extract all numeric features from a single event as a named map.

  Scans payload.features, confidence, payload.prediction, payload.score,
  and payload.value fields. Returns only features with numeric values.

  ## Examples

      iex> Signal.extract_features(%{confidence: 0.9, payload: %{"features" => %{"value" => 0.5}}})
      %{confidence: 0.9, value: 0.5}
  """
  @spec extract_features(map()) :: %{atom() => number()}
  def extract_features(event) when is_map(event) do
    %{}
    |> extract_payload_features(event)
    |> extract_confidence(event)
    |> extract_payload_numerics(event)
  end

  @doc """
  Extract per-feature sorted value vectors from a list of events.

  Transposes a list of events into a map of `feature_name => sorted_values`.
  Only includes features present in more than 50% of events to avoid
  sparse-feature noise.

  ## Examples

      iex> events = [%{confidence: 0.9, payload: %{"features" => %{"value" => 1.0}}},
      ...>           %{confidence: 0.8, payload: %{"features" => %{"value" => 2.0}}}]
      iex> Signal.extract_feature_vectors(events)
      %{confidence: [0.8, 0.9], value: [1.0, 2.0]}
  """
  @spec extract_feature_vectors(list(map())) :: %{atom() => list(number())}
  def extract_feature_vectors([]), do: %{}

  def extract_feature_vectors(events) when is_list(events) do
    # Handle raw numeric lists (legacy compute_baseline calls with [1.0, 2.0, ...])
    if Enum.all?(events, &is_number/1) do
      %{value: Enum.sort(events)}
    else
      extract_feature_vectors_from_maps(events)
    end
  end

  defp extract_feature_vectors_from_maps(events) do
    n = length(events)
    min_presence = div(n, 2) + 1

    # Extract features from each event
    all_features = Enum.map(events, &extract_features/1)

    # Collect all feature names
    all_keys =
      all_features
      |> Enum.flat_map(&Map.keys/1)
      |> Enum.frequencies()

    # Keep only features present in >50% of events
    valid_keys =
      all_keys
      |> Enum.filter(fn {_key, count} -> count >= min_presence end)
      |> Enum.map(fn {key, _count} -> key end)

    # Build sorted value vectors per feature
    Map.new(valid_keys, fn key ->
      values =
        all_features
        |> Enum.flat_map(fn features ->
          case Map.get(features, key) do
            v when is_number(v) -> [v]
            _ -> []
          end
        end)
        |> Enum.sort()

      {key, values}
    end)
  end

  # Private helpers

  defp extract_payload_features(acc, %{payload: %{"features" => features}}) when is_map(features) do
    features
    |> Enum.reduce(acc, fn
      {key, value}, m when is_number(value) -> Map.put(m, safe_atom(key), value)
      _, m -> m
    end)
  end

  defp extract_payload_features(acc, %{payload: %{features: features}}) when is_map(features) do
    features
    |> Enum.reduce(acc, fn
      {key, value}, m when is_number(value) and is_atom(key) -> Map.put(m, key, value)
      {key, value}, m when is_number(value) -> Map.put(m, safe_atom(key), value)
      _, m -> m
    end)
  end

  defp extract_payload_features(acc, _event), do: acc

  defp extract_confidence(acc, %{confidence: value}) when is_number(value) do
    Map.put(acc, :confidence, value)
  end

  defp extract_confidence(acc, %{payload: %{"confidence" => value}}) when is_number(value) do
    Map.put(acc, :confidence, value)
  end

  defp extract_confidence(acc, _event), do: acc

  defp extract_payload_numerics(acc, %{payload: payload}) when is_map(payload) do
    numeric_keys = ["prediction", "score", "value"]

    Enum.reduce(numeric_keys, acc, fn key, m ->
      case Map.get(payload, key) do
        value when is_number(value) ->
          atom_key = safe_atom(key)
          # Don't overwrite if already extracted from features
          Map.put_new(m, atom_key, value)

        _ ->
          m
      end
    end)
  end

  defp extract_payload_numerics(acc, _event), do: acc

  @known_feature_atoms ~w(value confidence prediction score mean std skew kurtosis entropy complexity rate)a

  defp safe_atom(key) when is_atom(key), do: key

  defp safe_atom(key) when is_binary(key) do
    matching = Enum.find(@known_feature_atoms, fn a -> Atom.to_string(a) == key end)
    matching || String.to_atom(key)
  end
end
