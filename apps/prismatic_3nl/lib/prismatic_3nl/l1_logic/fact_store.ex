defmodule Prismatic3NL.L1Logic.FactStore do
  @moduledoc """
  ETS-Backed Fact Storage for the L1 Logic Layer.

  Provides high-performance storage and retrieval of Prolog facts using ETS tables.

  ## Features

  - **High Performance**: Sub-millisecond fact lookups
  - **Concurrent Access**: Read-optimized with concurrent access support
  - **First-Argument Indexing**: Fast lookup by predicate and first argument
  - **Memory Efficient**: Configurable maximum fact limit
  - **Telemetry Integration**: Full observability

  ## Architecture

  ```
  FactStore (GenServer)
  +--------------------------------+
  |                                |
  |  Primary Table                 |
  |  +------------------------+    |
  |  | {predicate, arity} => |    |
  |  |   [{args1}, {args2}]  |    |
  |  +------------------------+    |
  |                                |
  |  Index Table                   |
  |  +------------------------+    |
  |  | {pred, first_arg} =>  |    |
  |  |   [fact_ref, ...]     |    |
  |  +------------------------+    |
  |                                |
  |  Statistics                    |
  |  +------------------------+    |
  |  | fact_count: 12345     |    |
  |  | predicate_count: 56   |    |
  |  +------------------------+    |
  |                                |
  +--------------------------------+
  ```

  ## Performance Requirements

  - Support 10K+ facts in memory
  - Sub-millisecond lookup times
  - Concurrent read access without blocking

  ## Usage

      {:ok, store} = FactStore.start_link(max_facts: 100_000)

      :ok = FactStore.assert(store, :parent, [:tom, :bob])
      facts = FactStore.get_all(store, :parent)
      # => [[:tom, :bob]]

  """

  use GenServer

  require Logger

  @default_max_facts 100_000

  defstruct [
    :facts_table,
    :index_table,
    :max_facts,
    :fact_count,
    :predicate_stats
  ]

  # ===========================================================================
  # Client API
  # ===========================================================================

  @doc """
  Starts the fact store.

  ## Options

    * `:name` - Process name (default: `__MODULE__`)
    * `:max_facts` - Maximum number of facts (default: 100_000)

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
  Asserts a fact into the store.

  ## Examples

      :ok = FactStore.assert(store, :parent, [:tom, :bob])
      :ok = FactStore.assert(store, :age, [:tom, 45])

  """
  @spec assert(GenServer.server(), atom(), [term()]) :: :ok | {:error, term()}
  def assert(store, predicate, args) when is_atom(predicate) and is_list(args) do
    GenServer.call(store, {:assert, predicate, args}, 15_000)
  end

  @doc """
  Retracts a fact from the store.

  Returns `:ok` even if the fact doesn't exist.

  ## Examples

      :ok = FactStore.retract(store, :parent, [:tom, :bob])

  """
  @spec retract(GenServer.server(), atom(), [term()]) :: :ok | {:error, term()}
  def retract(store, predicate, args) when is_atom(predicate) and is_list(args) do
    GenServer.call(store, {:retract, predicate, args}, 15_000)
  end

  @doc """
  Gets all facts for a given predicate.

  ## Examples

      facts = FactStore.get_all(store, :parent)
      # => [[:tom, :bob], [:tom, :ann], [:bob, :pat]]

  """
  @spec get_all(GenServer.server(), atom()) :: [[term()]]
  def get_all(store, predicate) when is_atom(predicate) do
    GenServer.call(store, {:get_all, predicate}, 15_000)
  end

  @doc """
  Gets facts matching a specific first argument (indexed lookup).

  ## Examples

      facts = FactStore.get_by_first_arg(store, :parent, :tom)
      # => [[:tom, :bob], [:tom, :ann]]

  """
  @spec get_by_first_arg(GenServer.server(), atom(), term()) :: [[term()]]
  def get_by_first_arg(store, predicate, first_arg) when is_atom(predicate) do
    GenServer.call(store, {:get_by_first_arg, predicate, first_arg}, 15_000)
  end

  @doc """
  Checks if a specific fact exists.

  ## Examples

      true = FactStore.exists?(store, :parent, [:tom, :bob])
      false = FactStore.exists?(store, :parent, [:tom, :carol])

  """
  @spec exists?(GenServer.server(), atom(), [term()]) :: boolean()
  def exists?(store, predicate, args) when is_atom(predicate) and is_list(args) do
    GenServer.call(store, {:exists, predicate, args}, 15_000)
  end

  @doc """
  Clears all facts from the store.
  """
  @spec clear(GenServer.server()) :: :ok
  def clear(store) do
    GenServer.call(store, :clear, 15_000)
  end

  @doc """
  Returns the total count of facts.
  """
  @spec count(GenServer.server()) :: non_neg_integer()
  def count(store) do
    GenServer.call(store, :count, 15_000)
  end

  @doc """
  Returns statistics about the fact store.
  """
  @spec stats(GenServer.server()) :: map()
  def stats(store) do
    GenServer.call(store, :stats, 15_000)
  end

  @doc """
  Exports all facts to Prolog format.

  ## Examples

      prolog = FactStore.export(store)
      # => "parent(tom, bob).\\nparent(tom, ann).\\n"

  """
  @spec export(GenServer.server()) :: String.t()
  def export(store) do
    GenServer.call(store, :export, 15_000)
  end

  # ===========================================================================
  # Server Callbacks
  # ===========================================================================

  @impl true
  def init(opts) do
    max_facts = Keyword.get(opts, :max_facts, @default_max_facts)

    # Create ETS tables
    facts_table =
      :ets.new(:l1_facts, [
        :bag,
        :protected,
        read_concurrency: true
      ])

    index_table =
      :ets.new(:l1_facts_index, [
        :bag,
        :protected,
        read_concurrency: true
      ])

    state = %__MODULE__{
      facts_table: facts_table,
      index_table: index_table,
      max_facts: max_facts,
      fact_count: 0,
      predicate_stats: %{}
    }

    Logger.info("[FactStore] Initialized with max_facts: #{max_facts}")

    {:ok, state}
  end

  @impl true
  def handle_call({:assert, predicate, args}, _from, state) do
    if state.fact_count >= state.max_facts do
      {:reply, {:error, :max_facts_exceeded}, state}
    else
      key = {predicate, length(args)}

      # Check if fact already exists
      existing = :ets.lookup(state.facts_table, key)

      if Enum.any?(existing, fn {_k, existing_args} -> existing_args == args end) do
        {:reply, :ok, state}
      else
        # Insert into facts table
        :ets.insert(state.facts_table, {key, args})

        # Insert into index table (first argument index)
        case args do
          [first_arg | _] ->
            :ets.insert(state.index_table, {{predicate, first_arg}, args})

          [] ->
            :ok
        end

        # Update stats
        new_state = %{
          state
          | fact_count: state.fact_count + 1,
            predicate_stats: update_predicate_stats(state.predicate_stats, predicate, 1)
        }

        emit_telemetry(:assert, %{predicate: predicate, arity: length(args)})

        {:reply, :ok, new_state}
      end
    end
  end

  @impl true
  def handle_call({:retract, predicate, args}, _from, state) do
    key = {predicate, length(args)}

    # Find and delete matching facts
    existing = :ets.lookup(state.facts_table, key)

    case Enum.find(existing, fn {_k, existing_args} -> existing_args == args end) do
      nil ->
        {:reply, :ok, state}

      match ->
        :ets.delete_object(state.facts_table, match)

        # Remove from index
        case args do
          [first_arg | _] ->
            :ets.delete_object(state.index_table, {{predicate, first_arg}, args})

          [] ->
            :ok
        end

        new_state = %{
          state
          | fact_count: max(0, state.fact_count - 1),
            predicate_stats: update_predicate_stats(state.predicate_stats, predicate, -1)
        }

        emit_telemetry(:retract, %{predicate: predicate, arity: length(args)})

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:get_all, predicate}, _from, state) do
    # Get all facts for the predicate (any arity)
    all_keys =
      :ets.foldl(
        fn {{pred, _arity}, _args} = entry, acc ->
          if pred == predicate do
            [entry | acc]
          else
            acc
          end
        end,
        [],
        state.facts_table
      )

    facts = Enum.map(all_keys, fn {_key, args} -> args end)

    {:reply, facts, state}
  end

  @impl true
  def handle_call({:get_by_first_arg, predicate, first_arg}, _from, state) do
    results = :ets.lookup(state.index_table, {predicate, first_arg})
    facts = Enum.map(results, fn {_key, args} -> args end)
    {:reply, facts, state}
  end

  @impl true
  def handle_call({:exists, predicate, args}, _from, state) do
    key = {predicate, length(args)}
    existing = :ets.lookup(state.facts_table, key)
    exists = Enum.any?(existing, fn {_k, existing_args} -> existing_args == args end)
    {:reply, exists, state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(state.facts_table)
    :ets.delete_all_objects(state.index_table)

    new_state = %{state | fact_count: 0, predicate_stats: %{}}

    emit_telemetry(:clear, %{})

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:count, _from, state) do
    {:reply, state.fact_count, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      fact_count: state.fact_count,
      max_facts: state.max_facts,
      utilization: state.fact_count / state.max_facts,
      predicate_count: map_size(state.predicate_stats),
      predicates: state.predicate_stats,
      memory_bytes: :ets.info(state.facts_table, :memory) * :erlang.system_info(:wordsize)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:export, _from, state) do
    prolog =
      :ets.foldl(
        fn {{predicate, _arity}, args}, acc ->
          fact_str = format_prolog_fact(predicate, args)
          [fact_str | acc]
        end,
        [],
        state.facts_table
      )
      |> Enum.reverse()
      |> Enum.join("\n")

    {:reply, prolog, state}
  end

  @impl true
  def terminate(_reason, state) do
    :ets.delete(state.facts_table)
    :ets.delete(state.index_table)
    :ok
  end

  # ===========================================================================
  # Private Helpers
  # ===========================================================================

  defp update_predicate_stats(stats, predicate, delta) do
    Map.update(stats, predicate, max(0, delta), fn count -> max(0, count + delta) end)
  end

  defp format_prolog_fact(predicate, args) do
    args_str = Enum.map_join(args, ", ", &format_prolog_term/1)
    "#{predicate}(#{args_str})."
  end

  defp format_prolog_term(term) when is_atom(term) do
    Atom.to_string(term)
  end

  defp format_prolog_term(term) when is_binary(term) do
    "'#{term}'"
  end

  defp format_prolog_term(term) when is_number(term) do
    to_string(term)
  end

  defp format_prolog_term(term) when is_list(term) do
    inner = Enum.map_join(term, ", ", &format_prolog_term/1)
    "[#{inner}]"
  end

  defp format_prolog_term(term) do
    inspect(term)
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic_3nl, :l1_logic, :fact_store, event],
      measurements,
      %{module: __MODULE__}
    )
  end
end
