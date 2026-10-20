defmodule PrismaticCore.Utils.EtsInfo do
  @moduledoc """
  Reads `:ets.info/2` without mistaking a missing table for a value.

  `:ets.info(table, item)` returns the atom `:undefined` when `table` does not
  exist. That atom is truthy and, in Erlang term order, greater than every
  number, so the idioms this module replaces were all silently wrong:

    * `:ets.info(t, :size) || 0` never falls back: it returns `:undefined`,
      which then leaks into metrics maps and JSON as if it were a count;
    * `:ets.info(t, :size) >= 0` and `> limit` are `true` for a missing table,
      so health checks report healthy and eviction paths take the "full" branch;
    * `:ets.info(t, :size) == 0` is `false`, so "empty" checks skip their work.

  Every reader here makes the missing table explicit:

    * `size/1`, `memory/1` and `fetch/2` return `{:ok, value}` or
      `{:error, :no_table}`;
    * `size!/1` and `memory!/1` raise `PrismaticCore.Utils.EtsInfo.NoTableError`
      — use them where the caller owns the table and its absence is a broken
      invariant (a GenServer reading its own table from its own callbacks);
    * `size_or/2` and `memory_or/2` return a fallback the caller names at the
      call site — `nil` for a metric that cannot be measured, or a value the
      missing table genuinely implies (for example "nothing to evict").

  A malformed table reference (not an atom or a table identifier) is a
  programming error; `:ets.info/2` raises `ArgumentError` for it and so do
  these functions — it is not reported as `{:error, :no_table}`.

  `memory` is reported in machine words, exactly as `:ets.info/2` reports it.
  """

  @typedoc "An ETS table name or table identifier."
  @type table :: :ets.table()

  defmodule NoTableError do
    @moduledoc """
    Raised by `PrismaticCore.Utils.EtsInfo.size!/1` and `memory!/1` when the
    table does not exist.
    """

    defexception [:table, :item]

    @type t :: %__MODULE__{table: :ets.table(), item: atom()}

    @impl true
    def message(%__MODULE__{table: table, item: item}) do
      "cannot read #{inspect(item)} of ETS table #{inspect(table)}: the table does not exist"
    end
  end

  @doc """
  Returns `{:ok, value}` for `:ets.info(table, item)`, or `{:error, :no_table}`
  when the table does not exist.

  Only use it for items whose value is never the atom `:undefined` (every
  documented `:ets.info/2` item except a user-defined one qualifies).

  ## Examples

      iex> PrismaticCore.Utils.EtsInfo.fetch(:prismatic_core_ets_info_doc_absent, :size)
      {:error, :no_table}
  """
  @spec fetch(table(), atom()) :: {:ok, term()} | {:error, :no_table}
  def fetch(table, item) when is_atom(item) do
    case :ets.info(table, item) do
      :undefined -> {:error, :no_table}
      value -> {:ok, value}
    end
  end

  @doc """
  Returns `{:ok, object_count}` or `{:error, :no_table}`.

  ## Examples

      iex> PrismaticCore.Utils.EtsInfo.size(:prismatic_core_ets_info_doc_absent)
      {:error, :no_table}
  """
  @spec size(table()) :: {:ok, non_neg_integer()} | {:error, :no_table}
  def size(table), do: fetch(table, :size)

  @doc """
  Returns `{:ok, words}` (memory in machine words) or `{:error, :no_table}`.
  """
  @spec memory(table()) :: {:ok, non_neg_integer()} | {:error, :no_table}
  def memory(table), do: fetch(table, :memory)

  @doc """
  Returns the object count, raising `NoTableError` when the table is missing.
  """
  @spec size!(table()) :: non_neg_integer()
  def size!(table), do: fetch!(table, :size)

  @doc """
  Returns the memory in words, raising `NoTableError` when the table is missing.
  """
  @spec memory!(table()) :: non_neg_integer()
  def memory!(table), do: fetch!(table, :memory)

  @doc """
  Returns the object count, or `fallback` when the table does not exist.

  ## Examples

      iex> PrismaticCore.Utils.EtsInfo.size_or(:prismatic_core_ets_info_doc_absent, nil)
      nil
  """
  @spec size_or(table(), fallback) :: non_neg_integer() | fallback when fallback: term()
  def size_or(table, fallback), do: value_or(size(table), fallback)

  @doc """
  Returns the memory in words, or `fallback` when the table does not exist.
  """
  @spec memory_or(table(), fallback) :: non_neg_integer() | fallback when fallback: term()
  def memory_or(table, fallback), do: value_or(memory(table), fallback)

  @spec fetch!(table(), atom()) :: term()
  defp fetch!(table, item) do
    case fetch(table, item) do
      {:ok, value} -> value
      {:error, :no_table} -> raise NoTableError, table: table, item: item
    end
  end

  @spec value_or({:ok, term()} | {:error, :no_table}, term()) :: term()
  defp value_or({:ok, value}, _fallback), do: value
  defp value_or({:error, :no_table}, fallback), do: fallback
end
