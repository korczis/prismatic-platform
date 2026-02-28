defmodule PrismaticHydra.Change.Fingerprint do
  @moduledoc """
  Content-addressable hashing for adapter results.

  Generates deterministic fingerprints from adapter output data, enabling
  efficient change detection by comparing fingerprints across polling cycles.

  ## Hashing Strategy

  Uses SHA-256 for collision resistance. Input data is canonicalized by
  sorting map keys and normalizing values before hashing, ensuring that
  semantically identical data always produces the same fingerprint regardless
  of key ordering or whitespace differences.

  ## Usage

      data = %{name: "ACME Corp", ico: "12345678", status: "active"}
      fingerprint = Fingerprint.generate(data)
      # => "a1b2c3d4..."

      # Same data, different key order => same fingerprint
      data2 = %{status: "active", ico: "12345678", name: "ACME Corp"}
      fingerprint2 = Fingerprint.generate(data2)
      assert fingerprint == fingerprint2
  """

  @type fingerprint :: String.t()

  @doc """
  Generates a SHA-256 fingerprint from the given data.

  Data is canonicalized before hashing to ensure deterministic output
  regardless of map key ordering.
  """
  @spec generate(term()) :: fingerprint()
  def generate(data) do
    data
    |> canonicalize()
    |> Jason.encode!()
    |> hash_sha256()
  end

  @doc """
  Compares two fingerprints for equality.
  """
  @spec equal?(fingerprint(), fingerprint()) :: boolean()
  def equal?(fp1, fp2) when is_binary(fp1) and is_binary(fp2) do
    fp1 == fp2
  end

  @doc """
  Generates a fingerprint and returns it alongside the original data.
  """
  @spec with_fingerprint(term()) :: {term(), fingerprint()}
  def with_fingerprint(data) do
    {data, generate(data)}
  end

  @doc """
  Generates fingerprints for a list of data items.
  """
  @spec generate_batch([term()]) :: [{term(), fingerprint()}]
  def generate_batch(items) when is_list(items) do
    Enum.map(items, &with_fingerprint/1)
  end

  # -- Private Functions --

  @spec canonicalize(term()) :: term()
  defp canonicalize(data) when is_map(data) do
    values =
      data
      |> Map.to_list()
      |> Enum.sort_by(fn {key, _val} -> to_string(key) end)
      |> Enum.map(fn {key, val} -> {to_string(key), canonicalize(val)} end)

    Jason.OrderedObject.new(values)
  end

  defp canonicalize(data) when is_list(data) do
    Enum.map(data, &canonicalize/1)
  end

  defp canonicalize(data) when is_atom(data) and not is_nil(data) and not is_boolean(data) do
    Atom.to_string(data)
  end

  defp canonicalize(data), do: data

  @spec hash_sha256(binary()) :: fingerprint()
  defp hash_sha256(binary) do
    :crypto.hash(:sha256, binary)
    |> Base.encode16(case: :lower)
  end
end
