defmodule AppAiDrift.SEADF.HashChain do
  @moduledoc """
  Hash chain verification for SEADF audit trail integrity.

  Maintains a tamper-evident chain of evidence hashes linking
  consecutive drift detection runs.
  """

  alias AppAiDrift.Evidence.CanonicalJson

  @genesis_hash "GENESIS"

  @spec genesis_hash() :: String.t()
  def genesis_hash, do: @genesis_hash

  @spec verify_chain(String.t()) :: {:ok, :valid} | {:error, term()}
  def verify_chain(history_root) do
    case load_chain(history_root) do
      {:ok, []} ->
        {:ok, :valid}

      {:ok, entries} ->
        if chain_valid?(entries), do: {:ok, :valid}, else: {:error, :chain_broken}

      error ->
        error
    end
  end

  @spec load_chain(String.t()) :: {:ok, [map()]} | {:error, term()}
  def load_chain(history_root) do
    chain_path = Path.join(history_root, "chain.json")

    case File.read(chain_path) do
      {:ok, content} ->
        entries =
          content
          |> Jason.decode!()
          |> Enum.map(fn entry ->
            Map.new(entry, fn {k, v} -> {String.to_existing_atom(k), v} end)
          end)

        {:ok, entries}

      {:error, :enoent} ->
        {:ok, []}

      {:error, reason} ->
        {:error, {:read_error, reason}}
    end
  rescue
    e -> {:error, {:parse_error, Exception.message(e)}}
  end

  @spec compute_entry_hash(map()) :: String.t()
  def compute_entry_hash(entry) do
    CanonicalJson.sha256_hex(entry)
  end

  defp chain_valid?([_single]), do: true

  defp chain_valid?([first, second | rest]) do
    expected_hash = compute_entry_hash(first)

    if Map.get(second, :prev_hash) == expected_hash do
      chain_valid?([second | rest])
    else
      false
    end
  end

  defp chain_valid?([]), do: true
end
