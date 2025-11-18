defmodule PrismaticLogicProlog do
  @moduledoc """
  Public API for Prolog engine.

  PrismaticLogicProlog provides a pure Elixir implementation of a Prolog
  inference engine with logical reasoning capabilities.

  ## Quick Start

      # Create a knowledge base
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Assert facts
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})

      # Assert rules
      :ok = PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]},
        [
          {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
          {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
        ]
      )

      # Query
      results = PrismaticLogicProlog.query(kb, {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]})
      |> Enum.to_list()

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> solutions = PrismaticLogicProlog.query(kb, goal) |> Enum.to_list()
      iex> length(solutions)
      1

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> PrismaticLogicProlog.exists?(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      true

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> PrismaticLogicProlog.count(kb, goal)
      2
  """

  alias PrismaticLogicProlog.{KnowledgeBase, QueryEngine, Term}

  @type knowledge_base :: pid()
  @type prolog_term :: Term.t()
  @type substitution :: %{String.t() => prolog_term()}
  @type query_opts :: QueryEngine.query_opts()

  # Knowledge Base Management

  @doc """
  Starts a new knowledge base.

  ## Options

  - `:name` - Optional name for the knowledge base

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> is_pid(kb)
      true
  """
  @spec start_link(keyword()) :: {:ok, knowledge_base()} | {:error, term()}
  defdelegate start_link(opts \\ []), to: KnowledgeBase

  @doc """
  Asserts a fact into the knowledge base.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      :ok
  """
  @spec assert(knowledge_base(), prolog_term()) :: :ok
  def assert(kb, fact) do
    KnowledgeBase.assert_fact(kb, fact)
  end

  @doc """
  Asserts a rule into the knowledge base.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}
      iex> body = [
      ...>   {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
      ...>   {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ...> ]
      iex> PrismaticLogicProlog.assert_rule(kb, head, body)
      :ok
  """
  @spec assert_rule(knowledge_base(), prolog_term(), [prolog_term()]) :: :ok
  defdelegate assert_rule(kb, head, body), to: KnowledgeBase

  @doc """
  Retracts a clause from the knowledge base.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> fact = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      iex> PrismaticLogicProlog.assert(kb, fact)
      iex> PrismaticLogicProlog.retract(kb, fact)
      :ok
  """
  @spec retract(knowledge_base(), prolog_term()) :: :ok
  defdelegate retract(kb, term), to: KnowledgeBase

  @doc """
  Clears all clauses from the knowledge base.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> PrismaticLogicProlog.clear(kb)
      :ok
  """
  @spec clear(knowledge_base()) :: :ok
  defdelegate clear(kb), to: KnowledgeBase

  # Query Interface

  @doc """
  Queries the knowledge base with a goal.

  Returns a stream of substitutions representing solutions.

  ## Options

  - `:limit` - Maximum number of solutions
  - `:timeout` - Query timeout in milliseconds
  - `:max_depth` - Maximum recursion depth

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> stream = PrismaticLogicProlog.query(kb, goal)
      iex> is_function(stream)
      true
  """
  @spec query(knowledge_base(), prolog_term(), query_opts()) :: Stream.t()
  defdelegate query(kb, goal, opts \\ []), to: QueryEngine

  @doc """
  Queries the knowledge base with multiple goals (conjunction).

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> PrismaticLogicProlog.assert(kb, {:compound, :male, [{:atom, :bob}]})
      iex> goals = [
      ...>   {:compound, :parent, [{:atom, :tom}, {:var, "X"}]},
      ...>   {:compound, :male, [{:var, "X"}]}
      ...> ]
      iex> stream = PrismaticLogicProlog.query_all(kb, goals)
      iex> solutions = Enum.to_list(stream)
      iex> length(solutions)
      1
  """
  @spec query_all(knowledge_base(), [prolog_term()], query_opts()) :: Stream.t()
  defdelegate query_all(kb, goals, opts \\ []), to: QueryEngine

  @doc """
  Counts the number of solutions for a goal.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> PrismaticLogicProlog.count(kb, goal)
      2
  """
  @spec count(knowledge_base(), prolog_term(), query_opts()) :: non_neg_integer()
  defdelegate count(kb, goal, opts \\ []), to: QueryEngine

  @doc """
  Checks if a goal has at least one solution.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      iex> PrismaticLogicProlog.exists?(kb, goal)
      true

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      iex> PrismaticLogicProlog.exists?(kb, goal)
      false
  """
  @spec exists?(knowledge_base(), prolog_term(), query_opts()) :: boolean()
  defdelegate exists?(kb, goal, opts \\ []), to: QueryEngine

  @doc """
  Finds the first solution for a goal.

  Returns `{:ok, substitution}` if found, or `:error` otherwise.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> {:ok, solution} = PrismaticLogicProlog.find_first(kb, goal)
      iex> solution["X"]
      {:atom, :bob}
  """
  @spec find_first(knowledge_base(), prolog_term(), query_opts()) ::
          {:ok, substitution()} | :error
  defdelegate find_first(kb, goal, opts \\ []), to: QueryEngine

  @doc """
  Finds all solutions for a goal.

  Returns a list of substitutions.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> solutions = PrismaticLogicProlog.find_all(kb, goal)
      iex> length(solutions)
      2
  """
  @spec find_all(knowledge_base(), prolog_term(), query_opts()) :: [substitution()]
  defdelegate find_all(kb, goal, opts \\ []), to: QueryEngine

  # Statistics

  @doc """
  Returns statistics about the knowledge base.

  ## Examples

      iex> {:ok, kb} = PrismaticLogicProlog.start_link()
      iex> stats = PrismaticLogicProlog.stats(kb)
      iex> is_map(stats)
      true
  """
  @spec stats(knowledge_base()) :: map()
  defdelegate stats(kb), to: KnowledgeBase
end
