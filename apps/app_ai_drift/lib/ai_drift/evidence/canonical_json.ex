defmodule AppAiDrift.Evidence.CanonicalJson do
  @moduledoc """
  Canonical JSON encoding and cryptographic hashing for evidence integrity.

  Provides deterministic JSON serialization (sorted keys) and SHA-256 hashing
  to ensure consistent evidence fingerprinting across pipeline runs.
  """

  @spec canonical_json(term()) :: String.t()
  def canonical_json(data) do
    data
    |> sort_keys()
    |> Jason.encode!()
  end

  @spec sha256_hex(term()) :: String.t()
  def sha256_hex(data) do
    json = if is_binary(data), do: data, else: canonical_json(data)

    hash =
      :crypto.hash(:sha256, json)
      |> Base.encode16(case: :lower)

    "sha256:#{hash}"
  end

  defp sort_keys(data) when is_map(data) do
    data
    |> Enum.sort_by(fn {k, _v} -> to_string(k) end)
    |> Enum.map(fn {k, v} -> {k, sort_keys(v)} end)
    |> Map.new()
  end

  defp sort_keys(data) when is_list(data), do: Enum.map(data, &sort_keys/1)
  defp sort_keys(data), do: data

  @doc """
  Round float to 9 decimal places for deterministic output.
  """
  @spec round_to_9dp(float()) :: float()
  def round_to_9dp(float) when is_float(float), do: Float.round(float, 9)
  def round_to_9dp(0), do: 0.0
  def round_to_9dp(n) when is_integer(n), do: round_to_9dp(n * 1.0)

  @doc """
  Version string for canonical JSON encoding format.
  Used for deterministic run ID derivation.
  """
  @spec canonical_json_version() :: String.t()
  def canonical_json_version, do: "1.0.0"
end
