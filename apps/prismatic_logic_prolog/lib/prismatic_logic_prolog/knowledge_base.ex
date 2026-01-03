defmodule PrismaticLogicProlog.KnowledgeBase do
  @moduledoc """
  GenServer managing facts and rules with ETS backing.

  Provides efficient storage and retrieval of Prolog clauses with
  first-argument indexing for performance.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.KnowledgeBase.start_link()
      iex> :ok = PrismaticLogicProlog.KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> clauses = PrismaticLogicProlog.KnowledgeBase.get_clauses(kb, :parent, 2)
      iex> length(clauses)
      1
  """

  use GenServer
  require Logger

  alias PrismaticLogicProlog.Term

  @type fact :: Term.t()
  @type rule :: {Term.t(), [Term.t()]}
  @type clause :: {:fact, fact()} | {:rule, Term.t(), [Term.t()]}

  # Client API

  @doc """
  Starts a new knowledge base.

  ## Options

  - `:name` - Optional name for the GenServer

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.KnowledgeBase.start_link()
      iex> is_pid(kb)
      true
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, opts)
  end

  @doc """
  Asserts a fact into the knowledge base.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.KnowledgeBase.start_link()
      iex> PrismaticLogicProlog.KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      :ok
  """
  @spec assert_fact(pid(), fact()) :: :ok
  def assert_fact(kb, fact) do
    GenServer.call(kb, {:assert_fact, fact})
  end

  @doc """
  Asserts a rule into the knowledge base.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.KnowledgeBase.start_link()
      iex> head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}
      iex> body = [
      ...>   {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
      ...>   {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ...> ]
      iex> PrismaticLogicProlog.KnowledgeBase.assert_rule(kb, head, body)
      :ok
  """
  @spec assert_rule(pid(), Term.t(), [Term.t()]) :: :ok
  def assert_rule(kb, head, body) when is_list(body) do
    GenServer.call(kb, {:assert_rule, head, body})
  end

  @doc """
  Gets all clauses for a given functor and arity.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.KnowledgeBase.start_link()
      iex> PrismaticLogicProlog.KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> clauses = PrismaticLogicProlog.KnowledgeBase.get_clauses(kb, :parent, 2)
      iex> length(clauses)
      1
  """
  @spec get_clauses(pid(), atom(), non_neg_integer()) :: [clause()]
  def get_clauses(kb, functor, arity) do
    GenServer.call(kb, {:get_clauses, functor, arity})
  end

  @doc """
  Retracts a clause from the knowledge base.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.KnowledgeBase.start_link()
      iex> fact = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      iex> PrismaticLogicProlog.KnowledgeBase.assert_fact(kb, fact)
      iex> PrismaticLogicProlog.KnowledgeBase.retract(kb, fact)
      :ok
  """
  @spec retract(pid(), Term.t()) :: :ok
  def retract(kb, term) do
    GenServer.call(kb, {:retract, term})
  end

  @doc """
  Clears all clauses from the knowledge base.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.KnowledgeBase.start_link()
      iex> PrismaticLogicProlog.KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> PrismaticLogicProlog.KnowledgeBase.clear(kb)
      :ok
  """
  @spec clear(pid()) :: :ok
  def clear(kb) do
    GenServer.call(kb, :clear)
  end

  @doc """
  Returns statistics about the knowledge base.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.KnowledgeBase.start_link()
      iex> stats = PrismaticLogicProlog.KnowledgeBase.stats(kb)
      iex> is_map(stats)
      true
  """
  @spec stats(pid()) :: map()
  def stats(kb) do
    GenServer.call(kb, :stats)
  end

  # Server Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticLogicProlog.KnowledgeBase.init([])
    result

    iex> PrismaticLogicProlog.KnowledgeBase.init([])
    result

    iex> PrismaticLogicProlog.KnowledgeBase.init([])
    result
  """
  def init(_opts) do
    # Create ETS table for clause storage
    table = :ets.new(:prolog_kb, [:bag, :private])

    state = %{
      table: table,
      clause_count: 0
    }

    Logger.debug("Knowledge base initialized")

    {:ok, state}
  end

  @impl true
  def handle_call({:assert_fact, fact}, _from, state) do
    normalized_fact = Term.normalize(fact)
    {functor, arity} = extract_functor_arity(normalized_fact)

    :ets.insert(state.table, {{functor, arity}, {:fact, normalized_fact}})

    new_state = %{state | clause_count: state.clause_count + 1}

    :telemetry.execute(
      [:prismatic_logic_prolog, :knowledge_base, :assert_fact],
      %{count: 1},
      %{functor: functor, arity: arity}
    )

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:assert_rule, head, body}, _from, state) do
    normalized_head = Term.normalize(head)
    normalized_body = Enum.map(body, &Term.normalize/1)
    {functor, arity} = extract_functor_arity(normalized_head)

    :ets.insert(state.table, {{functor, arity}, {:rule, normalized_head, normalized_body}})

    new_state = %{state | clause_count: state.clause_count + 1}

    :telemetry.execute(
      [:prismatic_logic_prolog, :knowledge_base, :assert_rule],
      %{count: 1},
      %{functor: functor, arity: arity}
    )

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:get_clauses, functor, arity}, _from, state) do
    clauses =
      case :ets.lookup(state.table, {functor, arity}) do
        [] ->
          []

        results ->
          Enum.map(results, fn {_key, clause} -> clause end)
      end

    :telemetry.execute(
      [:prismatic_logic_prolog, :knowledge_base, :get_clauses],
      %{count: length(clauses)},
      %{functor: functor, arity: arity}
    )

    {:reply, clauses, state}
  end

  @impl true
  def handle_call({:retract, term}, _from, state) do
    normalized_term = Term.normalize(term)
    {functor, arity} = extract_functor_arity(normalized_term)

    # Find and delete matching clauses
    deleted_count =
      case :ets.lookup(state.table, {functor, arity}) do
        [] ->
          0

        results ->
          matching_clauses =
            Enum.filter(results, fn
              {_key, {:fact, fact}} -> Term.equal?(fact, normalized_term)
              {_key, {:rule, head, _body}} -> Term.equal?(head, normalized_term)
            end)

          Enum.each(matching_clauses, fn clause ->
            :ets.delete_object(state.table, clause)
          end)

          length(matching_clauses)
      end

    new_state = %{state | clause_count: max(0, state.clause_count - deleted_count)}

    :telemetry.execute(
      [:prismatic_logic_prolog, :knowledge_base, :retract],
      %{count: deleted_count},
      %{functor: functor, arity: arity}
    )

    {:reply, :ok, new_state}
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) ::
          {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticLogicProlog.KnowledgeBase.handle_call(arg_1, arg_1, %{})
    result

    iex> PrismaticLogicProlog.KnowledgeBase.handle_call(arg_2, arg_2, %{})
    result

    iex> PrismaticLogicProlog.KnowledgeBase.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(state.table)

    new_state = %{state | clause_count: 0}

    :telemetry.execute(
      [:prismatic_logic_prolog, :knowledge_base, :clear],
      %{count: 1},
      %{}
    )

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      clause_count: state.clause_count,
      table_size: :ets.info(state.table, :size)
    }

    {:reply, stats, state}
  end

  # Private Helpers

  defp extract_functor_arity({:compound, functor, args}) do
    {functor, length(args)}
  end

  defp extract_functor_arity({:atom, atom}) do
    {atom, 0}
  end

  defp extract_functor_arity(atom) when is_atom(atom) do
    {atom, 0}
  end

  defp extract_functor_arity(_term) do
    {:unknown, 0}
  end
end
