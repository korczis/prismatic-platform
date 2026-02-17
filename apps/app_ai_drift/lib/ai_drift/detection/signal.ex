defmodule AppAiDrift.Detection.Signal do
  @moduledoc """
  Signal extraction from AI drift events.

  Provides functions to extract numeric values from event payloads
  for statistical analysis and drift detection.
  """

  @doc """
  Extract a numeric value from an event's payload.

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
end
