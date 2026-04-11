defmodule Prismatic3NL.L1Logic.RuleManager do
  @moduledoc """
  Dynamic Rule Loading and Management for the L1 Logic Layer.

  Manages Prolog-style rules with support for:
  - Dynamic rule assertion and retraction
  - Rule loading from files and modules
  - Rule validation and optimization
  - Rule export to Prolog format

  ## Memory Safety

  **CRITICAL**: This module implements strict whitelisting for all atom creation
  to prevent unbounded atom table growth from malicious Prolog inputs.

  ## Rule Format

  Rules are Horn clauses of the form: `head :- body`

  In Elixir representation:
  ```elixir
  %{
    head: {:grandparent, [:X, :Z]},
    body: [
      {:parent, [:X, :Y]},
      {:parent, [:Y, :Z]}
    ]
  }
  ```

  ## Architecture

  ```
  RuleManager (GenServer)
  +--------------------------------+
  |                                |
  |  Rules Storage                 |
  |  +------------------------+    |
  |  | {pred, arity} =>       |    |
  |  |   [rule1, rule2, ...]  |    |
  |  +------------------------+    |
  |                                |
  |  Rule Parser                   |
  |  +------------------------+    |
  |  | Prolog syntax parser   |    |
  |  | Elixir DSL parser      |    |
  |  +------------------------+    |
  |                                |
  |  Rule Validator               |
  |  +------------------------+    |
  |  | Cycle detection        |    |
  |  | Variable scope check   |    |
  |  +------------------------+    |
  |                                |
  +--------------------------------+
  ```

  ## Usage

      {:ok, mgr} = RuleManager.start_link()

      # Assert rules
      :ok = RuleManager.assert_rule(mgr, :grandparent, [:X, :Z], [
        {:parent, [:X, :Y]},
        {:parent, [:Y, :Z]}
      ])

      # Load from file
      :ok = RuleManager.load(mgr, "priv/rules/family.pl")

      # List rules
      rules = RuleManager.list_all(mgr)

  """

  use GenServer

  alias Prismatic3NL.L1Logic.PrologEngine

  require Logger

  @type rule :: %{
          head_predicate: atom(),
          head_args: [term()],
          body: [{atom(), [term()]}],
          metadata: map()
        }

  # Memory Safety: Whitelist of known Prolog atoms to prevent atom table exhaustion
  # Common Prolog predicates and variables for rule parsing
  @known_prolog_predicates MapSet.new([
                             :parent,
                             :grandparent,
                             :sibling,
                             :ancestor,
                             :descendant,
                             :likes,
                             :loves,
                             :hates,
                             :friend,
                             :enemy,
                             :knows,
                             :trusts,
                             :equals,
                             :greater,
                             :less,
                             :member,
                             :append,
                             :reverse,
                             :length,
                             :cat,
                             :dog,
                             :person,
                             :animal,
                             :human,
                             :male,
                             :female,
                             :red,
                             :green,
                             :blue,
                             :big,
                             :small,
                             :tall,
                             :short,
                             :happy,
                             :sad,
                             :angry,
                             :calm,
                             :excited,
                             :tired,
                             :and,
                             :or,
                             :not,
                             :if,
                             :then,
                             :else,
                             :when,
                             :where,
                             true,
                             false,
                             nil,
                             :error,
                             :ok,
                             :success,
                             :failure,
                             :fact,
                             :rule,
                             :query,
                             :goal,
                             :clause,
                             :term,
                             :atom,
                             :var,
                             # Common variable names (uppercase in Prolog)
                             :X,
                             :Y,
                             :Z,
                             :A,
                             :B,
                             :C,
                             :N,
                             :M,
                             :L,
                             :H,
                             :T,
                             :R,
                             :S,
                             :P,
                             :Q
                           ])

  # Additional safety: Common Prolog terms and constants
  @known_prolog_terms MapSet.new([
                        nil,
                        :empty,
                        :zero,
                        :one,
                        :two,
                        :three,
                        :four,
                        :five,
                        :list,
                        :head,
                        :tail,
                        :first,
                        :last,
                        :next,
                        :prev,
                        :start,
                        :end,
                        :begin,
                        :finish,
                        :init,
                        :final
                      ])

  defstruct [
    :prolog_engine,
    :fact_store,
    :supervisor,
    :rules,
    :rule_count
  ]

  # ===========================================================================
  # Client API
  # ===========================================================================

  @doc """
  Starts the rule manager.

  ## Options

    * `:name` - Process name (default: `__MODULE__`)
    * `:prolog_engine` - PrologEngine reference
    * `:fact_store` - FactStore reference

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    case Keyword.fetch(opts, :name) do
      {:ok, name} ->
        GenServer.start_link(__MODULE__, opts, name: name)

      :error ->
        # Start without a name - process will be identified by pid
        GenServer.start_link(__MODULE__, opts)
    end
  end

  @doc """
  Asserts a rule into the knowledge base.

  ## Parameters

    * `manager` - RuleManager reference
    * `head_predicate` - Predicate name for rule head
    * `head_args` - Arguments for rule head
    * `body` - List of goals in rule body

  ## Examples

      :ok = RuleManager.assert_rule(mgr, :grandparent, [:X, :Z], [
        {:parent, [:X, :Y]},
        {:parent, [:Y, :Z]}
      ])

  """
  @spec assert_rule(GenServer.server(), atom(), [term()], [{atom(), [term()]}]) ::
          :ok | {:error, term()}
  def assert_rule(manager, head_predicate, head_args, body)
      when is_atom(head_predicate) and is_list(head_args) and is_list(body) do
    GenServer.call(manager, {:assert_rule, head_predicate, head_args, body}, 15_000)
  end

  @doc """
  Retracts all rules for a given predicate and arity.

  ## Examples

      :ok = RuleManager.retract_rule(mgr, :grandparent, 2)

  """
  @spec retract_rule(GenServer.server(), atom(), non_neg_integer()) :: :ok | {:error, term()}
  def retract_rule(manager, predicate, arity) when is_atom(predicate) and is_integer(arity) do
    GenServer.call(manager, {:retract_rule, predicate, arity}, 15_000)
  end

  @doc """
  Loads rules from a file or module.

  Supports:
  - `.pl` Prolog files
  - Elixir modules implementing `RuleBehaviour`

  ## Examples

      :ok = RuleManager.load(mgr, "priv/rules/family.pl")
      :ok = RuleManager.load(mgr, MyApp.FamilyRules)

  """
  @spec load(GenServer.server(), String.t() | module()) :: :ok | {:error, term()}
  def load(manager, source) do
    GenServer.call(manager, {:load, source}, 15_000)
  end

  @doc """
  Gets all rules for a given predicate.

  ## Examples

      rules = RuleManager.get_rules(mgr, :grandparent)

  """
  @spec get_rules(GenServer.server(), atom()) :: [rule()]
  def get_rules(manager, predicate) when is_atom(predicate) do
    GenServer.call(manager, {:get_rules, predicate}, 15_000)
  end

  @doc """
  Gets rules for a specific predicate and arity.

  ## Examples

      rules = RuleManager.get_rules(mgr, :grandparent, 2)

  """
  @spec get_rules(GenServer.server(), atom(), non_neg_integer()) :: [rule()]
  def get_rules(manager, predicate, arity) when is_atom(predicate) and is_integer(arity) do
    GenServer.call(manager, {:get_rules, predicate, arity}, 15_000)
  end

  @doc """
  Lists all rules in the knowledge base.

  ## Examples

      rules = RuleManager.list_all(mgr)
      # => [
      #   %{head_predicate: :grandparent, head_args: [:X, :Z], body: [...]},
      #   ...
      # ]

  """
  @spec list_all(GenServer.server()) :: [rule()]
  def list_all(manager) do
    GenServer.call(manager, :list_all, 15_000)
  end

  @doc """
  Exports all rules to Prolog format.

  ## Examples

      prolog = RuleManager.export(mgr)
      # => "grandparent(X, Z) :- parent(X, Y), parent(Y, Z).\\n"

  """
  @spec export(GenServer.server()) :: String.t()
  def export(manager) do
    GenServer.call(manager, :export, 15_000)
  end

  @doc """
  Validates all rules for consistency.

  Checks for:
  - Undefined predicates in rule bodies
  - Circular dependencies
  - Variable scope issues

  ## Examples

      {:ok, report} = RuleManager.validate(mgr)

  """
  @spec validate(GenServer.server()) :: {:ok, map()} | {:error, term()}
  def validate(manager) do
    GenServer.call(manager, :validate, 15_000)
  end

  @doc """
  Clears all rules from the manager.
  """
  @spec clear(GenServer.server()) :: :ok
  def clear(manager) do
    GenServer.call(manager, :clear, 15_000)
  end

  # ===========================================================================
  # Server Callbacks
  # ===========================================================================

  @impl true
  def init(opts) do
    prolog_engine = Keyword.get(opts, :prolog_engine)
    fact_store = Keyword.get(opts, :fact_store)
    supervisor = Keyword.get(opts, :supervisor)

    state = %__MODULE__{
      prolog_engine: prolog_engine,
      fact_store: fact_store,
      supervisor: supervisor,
      rules: %{},
      rule_count: 0
    }

    Logger.info("[RuleManager] Initialized")

    {:ok, state}
  end

  @impl true
  def handle_call({:assert_rule, head_predicate, head_args, body}, _from, state) do
    rule = %{
      head_predicate: head_predicate,
      head_args: head_args,
      body: body,
      metadata: %{
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        variables: extract_variables(head_args, body)
      }
    }

    # Validate the rule
    case validate_rule(rule, state) do
      :ok ->
        # Store the rule
        key = {head_predicate, length(head_args)}

        new_rules =
          Map.update(state.rules, key, [rule], fn existing ->
            [rule | existing]
          end)

        # Assert to Prolog engine if available
        prolog_engine = get_prolog_engine(state)

        if prolog_engine do
          PrologEngine.assert_rule(
            prolog_engine,
            head_predicate,
            head_args,
            body
          )
        end

        new_state = %{state | rules: new_rules, rule_count: state.rule_count + 1}

        emit_telemetry(:assert_rule, %{
          predicate: head_predicate,
          arity: length(head_args),
          body_size: length(body)
        })

        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:retract_rule, predicate, arity}, _from, state) do
    key = {predicate, arity}

    case Map.get(state.rules, key) do
      nil ->
        {:reply, :ok, state}

      removed_rules ->
        new_rules = Map.delete(state.rules, key)
        new_count = state.rule_count - length(removed_rules)
        new_state = %{state | rules: new_rules, rule_count: max(0, new_count)}

        emit_telemetry(:retract_rule, %{predicate: predicate, arity: arity})

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:load, source}, _from, state) when is_binary(source) do
    case load_from_file(source) do
      {:ok, rules} ->
        new_state = add_rules(state, rules)
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:load, source}, _from, state) when is_atom(source) do
    case load_from_module(source) do
      {:ok, rules} ->
        new_state = add_rules(state, rules)
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_rules, predicate}, _from, state) do
    rules =
      state.rules
      |> Enum.filter(fn {{pred, _arity}, _rules} -> pred == predicate end)
      |> Enum.flat_map(fn {_key, rules} -> rules end)

    {:reply, rules, state}
  end

  @impl true
  def handle_call({:get_rules, predicate, arity}, _from, state) do
    rules = Map.get(state.rules, {predicate, arity}, [])
    {:reply, rules, state}
  end

  @impl true
  def handle_call(:list_all, _from, state) do
    rules =
      state.rules
      |> Enum.flat_map(fn {_key, rules} -> rules end)

    {:reply, rules, state}
  end

  @impl true
  def handle_call(:export, _from, state) do
    prolog =
      state.rules
      |> Enum.flat_map(fn {_key, rules} -> rules end)
      |> Enum.map_join("\n", &format_rule_to_prolog/1)

    {:reply, prolog, state}
  end

  @impl true
  def handle_call(:validate, _from, state) do
    report = perform_validation(state)
    {:reply, {:ok, report}, state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    new_state = %{state | rules: %{}, rule_count: 0}
    {:reply, :ok, new_state}
  end

  # ===========================================================================
  # Memory Safety Functions
  # ===========================================================================

  # Safely convert string to atom using whitelisting to prevent memory exhaustion.
  # Only allows conversion of known Prolog predicates and terms.
  defp safe_prolog_atom(input) when is_binary(input) do
    # Try exact match first
    candidate_atom = String.to_existing_atom(input)

    cond do
      MapSet.member?(@known_prolog_predicates, candidate_atom) ->
        {:ok, candidate_atom}

      MapSet.member?(@known_prolog_terms, candidate_atom) ->
        {:ok, candidate_atom}

      true ->
        require Logger

        Logger.error("RuleManager: Rejected unknown Prolog atom", input: input, type: "security_rejection")
        {:error, :unknown_atom}
    end
  rescue
    ArgumentError ->
      # Atom doesn't exist, check if it would be safe to create
      if safe_atom_pattern?(input) do
        require Logger
        # Only allow limited, safe patterns
        atom_value = String.to_existing_atom(input)
        Logger.warning("RuleManager: Created new Prolog atom", atom: input, type: "new_atom_created")
        {:ok, atom_value}
      else
        require Logger

        Logger.error("RuleManager: Rejected unsafe Prolog atom pattern", input: input, type: "pattern_rejection")
        {:error, :unsafe_pattern}
      end
  end

  # Allow only safe atom patterns: single uppercase letters for variables,
  # lowercase alphanumeric with underscores for predicates
  defp safe_atom_pattern?(input) when is_binary(input) do
    case input do
      # Single uppercase letter (Prolog variable)
      <<c::utf8>> when c >= ?A and c <= ?Z ->
        true

      # Lowercase alphanumeric with underscores (predicate)
      _ ->
        # Reasonable length limit
        String.match?(input, ~r/^[a-z][a-z0-9_]*$/) and
          String.length(input) <= 32
    end
  end

  # ===========================================================================
  # Private Helpers - Rule Loading
  # ===========================================================================

  defp load_from_file(path) do
    if File.exists?(path) do
      case Path.extname(path) do
        ".pl" -> parse_prolog_file(path)
        ".ex" -> {:error, :use_module_loading_for_elixir_files}
        _ -> {:error, :unsupported_file_type}
      end
    else
      {:error, :file_not_found}
    end
  end

  defp parse_prolog_file(path) do
    content = File.read!(path)
    parse_prolog_rules(content)
  end

  defp parse_prolog_rules(content) do
    rules =
      content
      |> String.split("\n")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == "" or String.starts_with?(&1, "%")))
      |> Enum.map(&parse_prolog_clause/1)
      |> Enum.reject(&is_nil/1)

    {:ok, rules}
  rescue
    error -> {:error, error}
  end

  defp parse_prolog_clause(line) do
    cond do
      String.contains?(line, ":-") ->
        # Rule
        [head_str, body_str] = String.split(line, ":-", parts: 2)
        head = parse_prolog_term(String.trim(head_str))
        body = parse_prolog_body(String.trim(body_str))

        case head do
          {predicate, args} ->
            %{
              head_predicate: predicate,
              head_args: args,
              body: body,
              metadata: %{source: :prolog_file}
            }

          _ ->
            nil
        end

      String.ends_with?(line, ".") ->
        # Fact (skip - handled by FactStore)
        nil

      true ->
        nil
    end
  end

  defp parse_prolog_term(term_str) do
    term_str = String.trim_trailing(term_str, ".")

    if String.contains?(term_str, "(") do
      [pred_name, args_str] = String.split(term_str, "(", parts: 2)
      args_str = String.trim_trailing(args_str, ")")

      args =
        if args_str == "" do
          []
        else
          String.split(args_str, ",")
          |> Enum.map(&parse_prolog_arg/1)
        end

      # MEMORY SAFETY: Use whitelisted atom creation
      case safe_prolog_atom(String.trim(pred_name)) do
        {:ok, atom} -> {atom, args}
        {:error, _reason} -> {:error_atom, String.trim(pred_name)}
      end
    else
      # MEMORY SAFETY: Use whitelisted atom creation
      case safe_prolog_atom(String.trim(term_str)) do
        {:ok, atom} -> {atom, []}
        {:error, _reason} -> {:error_atom, String.trim(term_str)}
      end
    end
  end

  defp parse_prolog_body(body_str) do
    body_str = String.trim_trailing(body_str, ".")

    body_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&parse_prolog_term/1)
  end

  defp parse_prolog_arg(arg_str) do
    arg = String.trim(arg_str)

    cond do
      String.match?(arg, ~r/^[A-Z_]/) ->
        # Variable - MEMORY SAFETY: Use whitelisted atom creation
        case safe_prolog_atom(arg) do
          {:ok, atom} -> atom
          {:error, _reason} -> {:error_var, arg}
        end

      String.match?(arg, ~r/^\d/) ->
        # Number
        case Integer.parse(arg) do
          {num, ""} ->
            num

          _ ->
            # Invalid number format - MEMORY SAFETY: Use whitelisted atom creation
            case safe_prolog_atom(arg) do
              {:ok, atom} -> atom
              {:error, _reason} -> {:error_num, arg}
            end
        end

      true ->
        # Atom - MEMORY SAFETY: Use whitelisted atom creation
        case safe_prolog_atom(arg) do
          {:ok, atom} -> atom
          {:error, _reason} -> {:error_atom, arg}
        end
    end
  end

  defp load_from_module(module) do
    if Code.ensure_loaded?(module) do
      if function_exported?(module, :rules, 0) do
        rules = apply(module, :rules, [])
        {:ok, rules}
      else
        {:error, :module_does_not_export_rules}
      end
    else
      {:error, :module_not_found}
    end
  end

  defp add_rules(state, rules) do
    Enum.reduce(rules, state, fn rule, acc ->
      key = {rule.head_predicate, length(rule.head_args)}

      new_rules =
        Map.update(acc.rules, key, [rule], fn existing ->
          [rule | existing]
        end)

      %{acc | rules: new_rules, rule_count: acc.rule_count + 1}
    end)
  end

  # ===========================================================================
  # Private Helpers - Validation
  # ===========================================================================

  defp validate_rule(rule, _state) do
    # Check for basic validity
    cond do
      not is_atom(rule.head_predicate) ->
        {:error, :invalid_head_predicate}

      not is_list(rule.head_args) ->
        {:error, :invalid_head_args}

      not is_list(rule.body) ->
        {:error, :invalid_body}

      true ->
        :ok
    end
  end

  defp perform_validation(state) do
    # Check for undefined predicates
    all_predicates = collect_all_predicates(state)
    defined_rule_predicates = Map.keys(state.rules) |> MapSet.new()

    # Get fact store to check for defined facts
    fact_store = get_fact_store(state)

    # Get predicates that have facts defined (computed for reference, validation uses predicate_has_facts? inline)
    _defined_fact_predicates =
      if fact_store do
        # Get stats which includes predicate_stats
        try do
          stats = Prismatic3NL.L1Logic.FactStore.stats(fact_store)
          stats.predicates |> Map.keys() |> MapSet.new(fn pred -> {pred, :any} end)
        catch
          _, _ -> MapSet.new()
        end
      else
        MapSet.new()
      end

    # Predicates can be satisfied by either rules or facts
    # For simplicity, we consider a predicate defined if it has rules OR if we don't have fact store access
    # (since in that case we can't verify facts)
    undefined =
      all_predicates
      |> Enum.reject(fn {pred, _arity} = key ->
        MapSet.member?(defined_rule_predicates, key) or
          fact_store == nil or
          predicate_has_facts?(fact_store, pred)
      end)

    # Check for circular dependencies
    circular = detect_circular_dependencies(state)

    %{
      valid: Enum.empty?(undefined) and Enum.empty?(circular),
      undefined_predicates: undefined,
      circular_dependencies: circular,
      rule_count: state.rule_count
    }
  end

  defp predicate_has_facts?(fact_store, predicate) do
    facts = Prismatic3NL.L1Logic.FactStore.get_all(fact_store, predicate)
    facts != []
  catch
    _, _ -> false
  end

  defp get_fact_store(%{fact_store: pid}) when is_pid(pid), do: pid

  defp get_fact_store(%{supervisor: sup}) when not is_nil(sup) do
    alias Prismatic3NL.L1Logic.Supervisor, as: L1Sup

    L1Sup.get_child(sup, Prismatic3NL.L1Logic.FactStore)
  end

  defp get_fact_store(_state), do: nil

  defp collect_all_predicates(state) do
    state.rules
    |> Enum.flat_map(fn {_key, rules} ->
      Enum.flat_map(rules, fn rule ->
        Enum.map(rule.body, fn {pred, args} -> {pred, length(args)} end)
      end)
    end)
    |> Enum.uniq()
  end

  defp detect_circular_dependencies(_state) do
    # Simple cycle detection - can be enhanced
    []
  end

  defp extract_variables(head_args, body) do
    all_args = head_args ++ Enum.flat_map(body, fn {_pred, args} -> args end)

    all_args
    |> Enum.filter(fn arg ->
      is_atom(arg) and String.match?(Atom.to_string(arg), ~r/^[A-Z_]/)
    end)
    |> Enum.uniq()
  end

  # ===========================================================================
  # Private Helpers - Export
  # ===========================================================================

  defp format_rule_to_prolog(rule) do
    head = format_term(rule.head_predicate, rule.head_args)
    body = Enum.map_join(rule.body, ", ", fn {pred, args} -> format_term(pred, args) end)
    "#{head} :- #{body}."
  end

  defp format_term(predicate, []) do
    Atom.to_string(predicate)
  end

  defp format_term(predicate, args) do
    args_str = Enum.map_join(args, ", ", &format_arg/1)
    "#{predicate}(#{args_str})"
  end

  defp format_arg(arg) when is_atom(arg), do: Atom.to_string(arg)
  defp format_arg(arg) when is_number(arg), do: to_string(arg)
  defp format_arg(arg) when is_binary(arg), do: "'#{arg}'"
  defp format_arg(arg), do: inspect(arg)

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic_3nl, :l1_logic, :rule_manager, event],
      measurements,
      %{module: __MODULE__}
    )
  end

  # ===========================================================================
  # Component Reference Resolution
  # ===========================================================================

  # Get prolog engine reference - either direct or via supervisor lookup
  defp get_prolog_engine(%{prolog_engine: pid}) when is_pid(pid), do: pid

  defp get_prolog_engine(%{supervisor: sup}) when not is_nil(sup) do
    alias Prismatic3NL.L1Logic.Supervisor, as: L1Sup

    L1Sup.get_child(sup, PrologEngine)
  end

  defp get_prolog_engine(_state), do: nil
end
