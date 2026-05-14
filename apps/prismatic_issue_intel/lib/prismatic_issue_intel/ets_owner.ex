defmodule PrismaticIssueIntel.EtsOwner do
  @moduledoc """
  Stable owner process for IINTEL Phase-5 ETS tables.

  ## 🇨🇿 Shrnutí

  Vlastník ETS tabulek `:iintel_feedback` a `:iintel_pattern_history`.
  Bez tohoto procesu by tabulky patřily ad-hoc volajícímu (testovacímu
  procesu nebo crash-loopujícímu jobu) a zanikly by spolu s ním —
  reviewer feedback a pattern history by se ztrácely tiše.

  ## English (technical body)

  GenServer that creates and owns the two Phase-5 ETS tables on app boot
  and keeps them alive for the lifetime of the BEAM node. Both
  `Feedback` and `PatternEvolution` modules still call their local
  `ensure_table/0` as a defensive fallback, but in production the tables
  already exist before the first caller arrives.

  Tables are `:public + :named_table`, so any process can read/write
  once the owner has created them. The owner itself does no work beyond
  table creation — it exists solely to provide a stable owner pid.

  Restart semantics: `:permanent` under the IINTEL supervision tree.
  If the owner ever crashes, the supervisor restarts it; the new owner
  re-creates any tables that died with the previous incarnation.
  """

  use GenServer

  @feedback_table :iintel_feedback
  @pattern_history_table :iintel_pattern_history

  @typedoc "Tables owned by this process — exposed for tests + introspection."
  @type owned_table :: :iintel_feedback | :iintel_pattern_history

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Returns the list of tables this owner manages."
  @spec owned_tables() :: [owned_table()]
  def owned_tables, do: [@feedback_table, @pattern_history_table]

  @doc """
  Synchronously verify both tables exist; create any that are missing.

  Useful in tests after `:ets.delete/1` was called by a `reset_all/0`
  helper — the next call to this function recreates the tables under
  the same stable owner.
  """
  @spec ensure_tables() :: :ok
  def ensure_tables do
    case Process.whereis(__MODULE__) do
      nil -> :ok
      pid -> GenServer.call(pid, :ensure_tables)
    end
  end

  @impl true
  def init(_opts) do
    create_table(@feedback_table, [:bag, :public, :named_table, read_concurrency: true])

    create_table(
      @pattern_history_table,
      [:ordered_set, :public, :named_table, read_concurrency: true]
    )

    {:ok, %{}}
  end

  @impl true
  def handle_call(:ensure_tables, _from, state) do
    create_table(@feedback_table, [:bag, :public, :named_table, read_concurrency: true])

    create_table(
      @pattern_history_table,
      [:ordered_set, :public, :named_table, read_concurrency: true]
    )

    {:reply, :ok, state}
  end

  @spec create_table(atom(), [atom() | {atom(), term()}]) :: :ok
  defp create_table(name, opts) do
    case :ets.whereis(name) do
      :undefined ->
        :ets.new(name, opts)
        :ok

      _ref ->
        :ok
    end
  end
end
