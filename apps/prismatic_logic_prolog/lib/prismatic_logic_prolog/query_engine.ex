defmodule PrismaticLogicProlog.QueryEngine do
  @moduledoc """
  High-level query engine for Prolog inference.

  Provides a simplified interface for querying the knowledge base
  with streaming results and various query options.

  ## Examples

      iex> alias PrismaticLogicProlog.{KnowledgeBase, QueryEngine}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> stream = QueryEngine.query(kb, goal)
      iex> solutions = Enum.to_list(stream)
      iex> length(solutions)
      1
  """

  alias PrismaticLogicProlog.{Resolution, Term}

  @type query_opts :: [
          limit: pos_integer(),
          timeout: pos_integer(),
          max_depth: pos_integer()
        ]

  @doc """
  Queries the knowledge base with a single goal.

  Returns a stream of substitutions representing solutions.

  ## Options

  - `:limit` - Maximum number of solutions to return
  - `:timeout` - Query timeout in milliseconds (default: 5000)
  - `:max_depth` - Maximum recursion depth (default: 1000)

  ## Examples

      iex> alias PrismaticLogicProlog.{KnowledgeBase, QueryEngine}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> stream = QueryEngine.query(kb, goal)
      iex> is_function(stream)
      true
  """
  @spec query(pid(), Term.t(), query_opts()) :: Stream.t()
  def query(kb, goal, opts \\ []) do
    limit = Keyword.get(opts, :limit)
    timeout = Keyword.get(opts, :timeout, 5_000)
    max_depth = Keyword.get(opts, :max_depth, 1_000)

    resolution_opts = [
      max_depth: max_depth,
      timeout: timeout,
      max_solutions: limit || :infinity
    ]

    Resolution.resolve(kb, [goal], %{}, resolution_opts)
  end

  @doc """
  Queries the knowledge base with multiple goals (conjunction).

  Returns a stream of substitutions that satisfy all goals.

  ## Examples

      iex> alias PrismaticLogicProlog.{KnowledgeBase, QueryEngine}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> KnowledgeBase.assert_fact(kb, {:compound, :male, [{:atom, :bob}]})
      iex> goals = [
      ...>   {:compound, :parent, [{:atom, :tom}, {:var, "X"}]},
      ...>   {:compound, :male, [{:var, "X"}]}
      ...> ]
      iex> stream = QueryEngine.query_all(kb, goals)
      iex> solutions = Enum.to_list(stream)
      iex> length(solutions)
      1
  """
  @spec query_all(pid(), [Term.t()], query_opts()) :: Stream.t()
  def query_all(kb, goals, opts \\ []) when is_list(goals) do
    limit = Keyword.get(opts, :limit)
    timeout = Keyword.get(opts, :timeout, 5_000)
    max_depth = Keyword.get(opts, :max_depth, 1_000)

    resolution_opts = [
      max_depth: max_depth,
      timeout: timeout,
      max_solutions: limit || :infinity
    ]

    Resolution.resolve(kb, goals, %{}, resolution_opts)
  end

  @doc """
  Counts the number of solutions for a goal.

  ## Examples

      iex> alias PrismaticLogicProlog.{KnowledgeBase, QueryEngine}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> QueryEngine.count(kb, goal)
      2
  """
  @spec count(pid(), Term.t(), query_opts()) :: non_neg_integer()
  def count(kb, goal, opts \\ []) do
    query(kb, goal, opts)
    |> Enum.count()
  end

  @doc """
  Checks if a goal has at least one solution.

  ## Examples

      iex> alias PrismaticLogicProlog.{KnowledgeBase, QueryEngine}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      iex> QueryEngine.exists?(kb, goal)
      true

      iex> alias PrismaticLogicProlog.{KnowledgeBase, QueryEngine}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]}
      iex> QueryEngine.exists?(kb, goal)
      false
  """
  @spec exists?(pid(), Term.t(), query_opts()) :: boolean()
  def exists?(kb, goal, opts \\ []) do
    # Only need to find one solution
    opts_with_limit = Keyword.put(opts, :limit, 1)

    query(kb, goal, opts_with_limit)
    |> Enum.take(1)
    |> case do
      [] -> false
      [_solution] -> true
    end
  end

  @doc """
  Finds the first solution for a goal.

  Returns `{:ok, substitution}` if a solution exists, or `:error` otherwise.

  ## Examples

      iex> alias PrismaticLogicProlog.{KnowledgeBase, QueryEngine}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> {:ok, solution} = QueryEngine.find_first(kb, goal)
      iex> solution["X"]
      {:atom, :bob}

      iex> alias PrismaticLogicProlog.{KnowledgeBase, QueryEngine}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> QueryEngine.find_first(kb, goal)
      :error
  """
  @spec find_first(pid(), Term.t(), query_opts()) :: {:ok, map()} | :error
  def find_first(kb, goal, opts \\ []) do
    opts_with_limit = Keyword.put(opts, :limit, 1)

    query(kb, goal, opts_with_limit)
    |> Enum.take(1)
    |> case do
      [] -> :error
      [solution] -> {:ok, solution}
    end
  end

  @doc """
  Finds all solutions for a goal.

  Returns a list of substitutions. Be careful with infinite result sets.

  ## Examples

      iex> alias PrismaticLogicProlog.{KnowledgeBase, QueryEngine}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> solutions = QueryEngine.find_all(kb, goal)
      iex> length(solutions)
      2
  """
  @spec find_all(pid(), Term.t(), query_opts()) :: [map()]
  def find_all(kb, goal, opts \\ []) do
    query(kb, goal, opts)
    |> Enum.to_list()
  end
end
