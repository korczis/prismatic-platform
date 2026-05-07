defmodule Prismatic3NL.L1Logic do
  @moduledoc """
  L1 Logic Layer - Formal Reasoning and Prolog Integration.

  The L1 Logic Layer provides formal reasoning capabilities for the 3NL system
  through Prolog integration, supporting:

  - Fact assertion and retraction with ETS-backed storage
  - Rule management with dynamic loading
  - Query processing with backtracking support
  - Batch inference for multiple queries
  - Integration with the Holy Trinity (Prolog-Lean4-KuzuDB)

  ## Architecture

  ```
  L1 Logic Layer
  +---------------------+
  | Prismatic3NL.L1Logic|  <-- Main API
  +----------+----------+
             |
             v
  +----------+----------+
  | PrologEngine        |  <-- SWI-Prolog via ports / Pure Elixir
  +----------+----------+
             |
    +--------+--------+
    |        |        |
    v        v        v
  +----+  +-----+  +------+
  |Fact|  |Rule |  |Infer |
  |Store| |Mgr  |  |Engine|
  +----+  +-----+  +------+
     |       |        |
     v       v        v
  +-------------------------+
  |     ETS Tables          |
  | (10K+ facts in memory)  |
  +-------------------------+
  ```

  ## Performance Requirements

  - Sub-100ms query response time
  - Support 10K+ facts in memory
  - Concurrent query processing

  ## Usage

      # Start the L1 Logic Layer
      {:ok, l1} = Prismatic3NL.L1Logic.start_link()

      # Assert facts
      :ok = Prismatic3NL.L1Logic.assert_fact(l1, :parent, [:tom, :bob])
      :ok = Prismatic3NL.L1Logic.assert_fact(l1, :parent, [:tom, :ann])

      # Assert rules
      :ok = Prismatic3NL.L1Logic.assert_rule(l1, :grandparent, [:X, :Z], [
        {:parent, [:X, :Y]},
        {:parent, [:Y, :Z]}
      ])

      # Query with backtracking
      {:ok, solutions} = Prismatic3NL.L1Logic.query(l1, :grandparent, [:tom, :X])
      # => [{X: :pat}]

      # Batch inference
      queries = [
        {:parent, [:tom, :X]},
        {:grandparent, [:tom, :Y]}
      ]
      {:ok, results} = Prismatic3NL.L1Logic.batch_inference(l1, queries)

  ## Integration with Holy Trinity

  The L1 Logic Layer integrates with:
  - **Prolog**: Core inference engine
  - **Lean4**: Formal verification of rules
  - **KuzuDB**: Graph-based fact storage

  See `Prismatic.Formal.TrinityBridge` for full integration details.
  """

  alias Prismatic3NL.L1Logic.{
    FactStore,
    InferenceEngine,
    PrologEngine,
    RuleManager,
    Supervisor
  }

  require Logger

  @type l1_ref :: pid()
  @type predicate :: atom()
  @type args :: [term()]
  @type rule_body :: [{predicate(), args()}]
  @type query_result :: %{
          solutions: [map()],
          success: boolean(),
          execution_time_ms: non_neg_integer(),
          backtrack_count: non_neg_integer()
        }
  @type inference_result :: %{
          query: {predicate(), args()},
          result: query_result(),
          explanation: [String.t()]
        }

  # ===========================================================================
  # Lifecycle
  # ===========================================================================

  @doc """
  Starts the L1 Logic Layer supervision tree.

  ## Options

    * `:name` - Process name (default: `Prismatic3NL.L1Logic`)
    * `:prolog_backend` - Prolog backend to use (`:pure_elixir` or `:swi_port`)
    * `:max_facts` - Maximum facts in memory (default: 100_000)
    * `:query_timeout` - Query timeout in ms (default: 5_000)
    * `:max_depth` - Maximum recursion depth (default: 1_000)

  ## Examples

      {:ok, l1} = Prismatic3NL.L1Logic.start_link()

      {:ok, l1} = Prismatic3NL.L1Logic.start_link(
        name: :my_logic_layer,
        max_facts: 50_000,
        query_timeout: 10_000
      )

  """
  @spec start_link(keyword()) :: {:ok, l1_ref()} | {:error, term()}
  def start_link(opts \\ []) do
    Supervisor.start_link(opts)
  end

  @doc """
  Stops the L1 Logic Layer.
  """
  @spec stop(l1_ref()) :: :ok
  def stop(l1_ref) do
    Elixir.Supervisor.stop(l1_ref)
  end

  # ===========================================================================
  # Fact Management
  # ===========================================================================

  @doc """
  Asserts a fact into the knowledge base.

  Facts are stored in ETS for high-performance access.

  ## Parameters

    * `l1_ref` - Reference to L1 Logic Layer
    * `predicate` - Predicate name (atom)
    * `args` - List of arguments

  ## Examples

      :ok = L1Logic.assert_fact(l1, :parent, [:tom, :bob])
      :ok = L1Logic.assert_fact(l1, :age, [:tom, 45])

  """
  @spec assert_fact(l1_ref(), predicate(), args()) :: :ok | {:error, term()}
  def assert_fact(l1_ref, predicate, args) when is_atom(predicate) and is_list(args) do
    # Store in FactStore for ETS-backed retrieval
    case FactStore.assert(get_fact_store(l1_ref), predicate, args) do
      :ok ->
        # Also assert to PrologEngine for query/inference support
        PrologEngine.assert(get_prolog_engine(l1_ref), predicate, args)

      error ->
        error
    end
  end

  @doc """
  Retracts a fact from the knowledge base.

  ## Parameters

    * `l1_ref` - Reference to L1 Logic Layer
    * `predicate` - Predicate name (atom)
    * `args` - List of arguments (can include variables)

  ## Examples

      :ok = L1Logic.retract_fact(l1, :parent, [:tom, :bob])

  """
  @spec retract_fact(l1_ref(), predicate(), args()) :: :ok | {:error, term()}
  def retract_fact(l1_ref, predicate, args) when is_atom(predicate) and is_list(args) do
    # Retract from FactStore
    FactStore.retract(get_fact_store(l1_ref), predicate, args)
    # Also retract from PrologEngine
    PrologEngine.retract(get_prolog_engine(l1_ref), predicate, args)
  end

  @doc """
  Gets all facts matching the given predicate.

  ## Examples

      facts = L1Logic.get_facts(l1, :parent)
      # => [[:tom, :bob], [:tom, :ann], [:bob, :pat]]

  """
  @spec get_facts(l1_ref(), predicate()) :: [args()]
  def get_facts(l1_ref, predicate) when is_atom(predicate) do
    FactStore.get_all(get_fact_store(l1_ref), predicate)
  end

  @doc """
  Clears all facts from the knowledge base.
  """
  @spec clear_facts(l1_ref()) :: :ok
  def clear_facts(l1_ref) do
    FactStore.clear(get_fact_store(l1_ref))
    PrologEngine.clear(get_prolog_engine(l1_ref))
  end

  @doc """
  Returns the count of facts in the knowledge base.
  """
  @spec fact_count(l1_ref()) :: non_neg_integer()
  def fact_count(l1_ref) do
    FactStore.count(get_fact_store(l1_ref))
  end

  # ===========================================================================
  # Rule Management
  # ===========================================================================

  @doc """
  Asserts a rule into the knowledge base.

  Rules are Horn clauses of the form: head :- body

  ## Parameters

    * `l1_ref` - Reference to L1 Logic Layer
    * `head_predicate` - Predicate name for rule head
    * `head_args` - Arguments for rule head (can include variables)
    * `body` - List of goals in rule body

  ## Examples

      # grandparent(X, Z) :- parent(X, Y), parent(Y, Z).
      :ok = L1Logic.assert_rule(l1, :grandparent, [:X, :Z], [
        {:parent, [:X, :Y]},
        {:parent, [:Y, :Z]}
      ])

      # sibling(X, Y) :- parent(Z, X), parent(Z, Y), X \\= Y.
      :ok = L1Logic.assert_rule(l1, :sibling, [:X, :Y], [
        {:parent, [:Z, :X]},
        {:parent, [:Z, :Y]},
        {:not_equal, [:X, :Y]}
      ])

  """
  @spec assert_rule(l1_ref(), predicate(), args(), rule_body()) :: :ok | {:error, term()}
  def assert_rule(l1_ref, head_predicate, head_args, body)
      when is_atom(head_predicate) and is_list(head_args) and is_list(body) do
    RuleManager.assert_rule(
      get_rule_manager(l1_ref),
      head_predicate,
      head_args,
      body
    )
  end

  @doc """
  Retracts a rule from the knowledge base.

  ## Examples

      :ok = L1Logic.retract_rule(l1, :grandparent, 2)

  """
  @spec retract_rule(l1_ref(), predicate(), non_neg_integer()) :: :ok | {:error, term()}
  def retract_rule(l1_ref, predicate, arity) when is_atom(predicate) and is_integer(arity) do
    RuleManager.retract_rule(get_rule_manager(l1_ref), predicate, arity)
  end

  @doc """
  Loads rules from a file or module.

  Supports `.pl` Prolog files and Elixir modules implementing
  the `Prismatic3NL.L1Logic.RuleBehaviour`.

  ## Examples

      :ok = L1Logic.load_rules(l1, "priv/rules/family.pl")
      :ok = L1Logic.load_rules(l1, MyApp.FamilyRules)

  """
  @spec load_rules(l1_ref(), String.t() | module()) :: :ok | {:error, term()}
  def load_rules(l1_ref, source) do
    RuleManager.load(get_rule_manager(l1_ref), source)
  end

  @doc """
  Lists all rules in the knowledge base.

  ## Examples

      rules = L1Logic.list_rules(l1)
      # => [
      #   %{predicate: :grandparent, arity: 2, body: [...]},
      #   %{predicate: :sibling, arity: 2, body: [...]}
      # ]

  """
  @spec list_rules(l1_ref()) :: [map()]
  def list_rules(l1_ref) do
    RuleManager.list_all(get_rule_manager(l1_ref))
  end

  # ===========================================================================
  # Query Processing
  # ===========================================================================

  @doc """
  Queries the knowledge base with a goal.

  Returns all solutions via backtracking.

  ## Parameters

    * `l1_ref` - Reference to L1 Logic Layer
    * `predicate` - Predicate name to query
    * `args` - Arguments (can include variables as atoms starting with uppercase)
    * `opts` - Query options

  ## Options

    * `:limit` - Maximum number of solutions (default: unlimited)
    * `:timeout` - Query timeout in ms (default: 5_000)
    * `:with_trace` - Include explanation trace (default: false)

  ## Examples

      {:ok, result} = L1Logic.query(l1, :parent, [:tom, :X])
      # => %{
      #   solutions: [%{X: :bob}, %{X: :ann}],
      #   success: true,
      #   execution_time_ms: 2,
      #   backtrack_count: 3
      # }

      {:ok, result} = L1Logic.query(l1, :grandparent, [:tom, :X], limit: 1)

  """
  @spec query(l1_ref(), predicate(), args(), keyword()) ::
          {:ok, query_result()} | {:error, term()}
  def query(l1_ref, predicate, args, opts \\ []) when is_atom(predicate) and is_list(args) do
    InferenceEngine.query(
      get_inference_engine(l1_ref),
      predicate,
      args,
      opts
    )
  end

  @doc """
  Evaluates a rule with specific bindings and returns explanation traces.

  This is useful for understanding how conclusions are derived.

  ## Parameters

    * `l1_ref` - Reference to L1 Logic Layer
    * `predicate` - Predicate name to evaluate
    * `args` - Arguments with specific bindings
    * `opts` - Evaluation options

  ## Options

    * `:max_depth` - Maximum inference depth (default: 100)
    * `:verbose` - Include verbose trace (default: false)

  ## Examples

      {:ok, result} = L1Logic.rule_evaluation(l1, :grandparent, [:tom, :pat])
      # => %{
      #   satisfied: true,
      #   explanation: [
      #     "grandparent(tom, pat) :-",
      #     "  parent(tom, bob) [MATCHED]",
      #     "  parent(bob, pat) [MATCHED]"
      #   ]
      # }

  """
  @spec rule_evaluation(l1_ref(), predicate(), args(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def rule_evaluation(l1_ref, predicate, args, opts \\ [])
      when is_atom(predicate) and is_list(args) do
    InferenceEngine.evaluate_with_trace(
      get_inference_engine(l1_ref),
      predicate,
      args,
      opts
    )
  end

  @doc """
  Executes multiple queries in batch for efficient processing.

  Queries are executed in parallel when possible.

  ## Parameters

    * `l1_ref` - Reference to L1 Logic Layer
    * `queries` - List of query tuples `{predicate, args}`
    * `opts` - Batch options

  ## Options

    * `:parallel` - Execute queries in parallel (default: true)
    * `:timeout` - Overall timeout in ms (default: 30_000)
    * `:fail_fast` - Stop on first error (default: false)

  ## Examples

      queries = [
        {:parent, [:tom, :X]},
        {:grandparent, [:tom, :Y]},
        {:sibling, [:bob, :Z]}
      ]

      {:ok, results} = L1Logic.batch_inference(l1, queries)
      # => [
      #   %{query: {:parent, [:tom, :X]}, result: %{solutions: [...]}},
      #   %{query: {:grandparent, [:tom, :Y]}, result: %{solutions: [...]}},
      #   %{query: {:sibling, [:bob, :Z]}, result: %{solutions: [...]}}
      # ]

  """
  @spec batch_inference(l1_ref(), [{predicate(), args()}], keyword()) ::
          {:ok, [inference_result()]} | {:error, term()}
  def batch_inference(l1_ref, queries, opts \\ []) when is_list(queries) do
    InferenceEngine.batch_query(
      get_inference_engine(l1_ref),
      queries,
      opts
    )
  end

  # ===========================================================================
  # Prolog Engine Operations
  # ===========================================================================

  @doc """
  Executes raw Prolog code (when using SWI-Prolog backend).

  ## Warning

  This function is only available when using the SWI-Prolog port backend.
  Use with caution as it bypasses the high-level API.

  ## Examples

      {:ok, result} = L1Logic.execute_prolog(l1, "member(X, [1,2,3]).")

  """
  @spec execute_prolog(l1_ref(), String.t()) :: {:ok, term()} | {:error, term()}
  def execute_prolog(l1_ref, prolog_code) when is_binary(prolog_code) do
    PrologEngine.execute(get_prolog_engine(l1_ref), prolog_code)
  end

  @doc """
  Gets the status and statistics of the Prolog engine.

  ## Examples

      stats = L1Logic.engine_stats(l1)
      # => %{
      #   backend: :pure_elixir,
      #   facts_count: 1234,
      #   rules_count: 56,
      #   queries_executed: 7890,
      #   average_query_time_ms: 12.5,
      #   uptime_seconds: 3600
      # }

  """
  @spec engine_stats(l1_ref()) :: map()
  def engine_stats(l1_ref) do
    PrologEngine.stats(get_prolog_engine(l1_ref))
  end

  # ===========================================================================
  # Integration with Formal Verification
  # ===========================================================================

  @doc """
  Verifies the consistency of the knowledge base.

  Checks for:
  - Contradictory facts
  - Circular rule definitions
  - Type violations

  ## Examples

      {:ok, report} = L1Logic.verify_consistency(l1)
      # => %{
      #   consistent: true,
      #   warnings: [],
      #   checked_facts: 1234,
      #   checked_rules: 56
      # }

  """
  @spec verify_consistency(l1_ref()) :: {:ok, map()} | {:error, term()}
  def verify_consistency(l1_ref) do
    InferenceEngine.verify_consistency(get_inference_engine(l1_ref))
  end

  @doc """
  Exports the knowledge base to Prolog format.

  ## Examples

      {:ok, prolog_code} = L1Logic.export_prolog(l1)
      # => "parent(tom, bob).\\nparent(tom, ann).\\n..."

  """
  @spec export_prolog(l1_ref()) :: {:ok, String.t()} | {:error, term()}
  def export_prolog(l1_ref) do
    facts = FactStore.export(get_fact_store(l1_ref))
    rules = RuleManager.export(get_rule_manager(l1_ref))
    {:ok, facts <> "\n" <> rules}
  end

  # ===========================================================================
  # Private Helpers
  # ===========================================================================

  defp get_prolog_engine(l1_ref) do
    Supervisor.get_child(l1_ref, PrologEngine)
  end

  defp get_fact_store(l1_ref) do
    Supervisor.get_child(l1_ref, FactStore)
  end

  defp get_rule_manager(l1_ref) do
    Supervisor.get_child(l1_ref, RuleManager)
  end

  defp get_inference_engine(l1_ref) do
    Supervisor.get_child(l1_ref, InferenceEngine)
  end
end
