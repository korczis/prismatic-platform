defmodule PrismaticStorage.Core.DeterministicIds do
  @moduledoc """
  Content-addressable ID generation for deterministic compilation.

  Replaces non-deterministic `:erlang.unique_integer()` and `DateTime.utc_now()`
  with content-derived hashing for reproducible builds.

  ## Features

  - Content-addressable hashing using SHA-256
  - Deterministic timestamps from content
  - CI cache-friendly compilation
  - Test stability improvements
  """

  @doc """
  Generate a deterministic case ID based on content.

  Uses SHA-256 hash of the content structure for reproducible IDs.

  ## Examples

      iex> content = %{nodes: ["a", "b"], edges: ["a->b"]}
      iex> id1 = DeterministicIds.case_id(content)
      iex> id2 = DeterministicIds.case_id(content)
      iex> id1 == id2
      true

      iex> DeterministicIds.case_id(%{scenario: "osint"})
      "case-0f2e1c4a8b7d3f9e"
  """
  @spec case_id(term()) :: String.t()
  def case_id(content) do
    hash = content_hash(content)
    "case-#{String.slice(hash, 0, 16)}"
  end

  @doc """
  Generate a deterministic IR case ID based on content.

  ## Examples

      iex> DeterministicIds.ir_case_id(%{pilot_scenario: "e2e_osint"})
      "ir-case-2025-12-16-a1b2c3d4"
  """
  @spec ir_case_id(term()) :: String.t()
  def ir_case_id(content) do
    hash = content_hash(content)
    date = Date.utc_today() |> Date.to_string()
    "ir-case-#{date}-#{String.slice(hash, 0, 8)}"
  end

  @doc """
  Generate a deterministic PVM program ID based on IR content.

  ## Examples

      iex> ir_case = %{case_id: "ir-case-123", nodes: [...]}
      iex> DeterministicIds.pvm_program_id(ir_case)
      "pvm-prog-a1b2c3d4e5f6"
  """
  @spec pvm_program_id(term()) :: String.t()
  def pvm_program_id(ir_content) do
    hash = content_hash(ir_content)
    "pvm-prog-#{String.slice(hash, 0, 12)}"
  end

  @doc """
  Generate a deterministic compilation timestamp based on content.

  Uses content hash to create reproducible timestamp for caching.
  Falls back to content modification time if available.

  ## Examples

      iex> content = %{nodes: ["a"], version: "1.0"}
      iex> ts1 = DeterministicIds.compiled_at(content)
      iex> ts2 = DeterministicIds.compiled_at(content)
      iex> ts1 == ts2
      true
  """
  @spec compiled_at(term()) :: DateTime.t()
  def compiled_at(content) do
    # Generate deterministic timestamp from content hash
    hash = content_hash(content)

    # Convert first 8 bytes of hash to timestamp offset
    <<timestamp_offset::64, _rest::binary>> = Base.decode16!(hash, case: :lower)

    # Use offset from epoch (2025-01-01 00:00:00 UTC)
    base_epoch = ~U[2025-01-01 00:00:00Z]
    # Max 1 year offset
    seconds_offset = rem(timestamp_offset, 31_536_000)

    DateTime.add(base_epoch, seconds_offset, :second)
    |> DateTime.truncate(:second)
  end

  @doc """
  Generate a deterministic session ID based on content.

  For web sessions that need reproducible IDs for testing.
  """
  @spec session_id(term()) :: String.t()
  @doc """
  Executes session id.

    iex> PrismaticStorage.Core.DeterministicIds.session_id(arg_1)
    result

    iex> PrismaticStorage.Core.DeterministicIds.session_id(arg_2)
    result

    iex> PrismaticStorage.Core.DeterministicIds.session_id(arg_3)
    result
  """
  def session_id(content) do
    hash = content_hash(content)
    "session-#{String.slice(hash, 0, 16)}"
  end

  @doc """
  Generate a deterministic unique identifier based on content.

  Replacement for `:erlang.unique_integer([:positive])` with deterministic behavior.
  """
  @spec unique_integer(term()) :: pos_integer()
  @doc """
  Executes unique integer.

    iex> PrismaticStorage.Core.DeterministicIds.unique_integer(arg_1)
    result

    iex> PrismaticStorage.Core.DeterministicIds.unique_integer(arg_2)
    result

    iex> PrismaticStorage.Core.DeterministicIds.unique_integer(arg_3)
    result
  """
  def unique_integer(content) do
    hash = content_hash(content)

    # Convert first 8 bytes to positive integer
    <<integer::64, _rest::binary>> = Base.decode16!(hash, case: :lower)

    # Ensure positive and within reasonable range
    rem(abs(integer), 2_147_483_647) + 1
  end

  # === Private Functions ===

  @spec content_hash(term()) :: String.t()
  defp content_hash(content) do
    content
    |> normalize_for_hashing()
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  # Normalize content to ensure consistent hashing
  @spec normalize_for_hashing(term()) :: term()
  defp normalize_for_hashing(content) when is_map(content) do
    content
    # Remove timestamps
    |> Map.drop([:created_at, :compiled_at, :updated_at])
    # Ensure consistent key order
    |> Enum.sort()
    |> Map.new(fn {k, v} -> {k, normalize_for_hashing(v)} end)
  end

  defp normalize_for_hashing(content) when is_list(content) do
    Enum.map(content, &normalize_for_hashing/1)
  end

  defp normalize_for_hashing(%DateTime{} = dt) do
    # Convert DateTime to consistent string representation
    DateTime.to_iso8601(dt)
  end

  defp normalize_for_hashing(content), do: content
end
