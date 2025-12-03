defmodule Credo.Check.Regression.EtsWithoutNamedTableTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.EtsWithoutNamedTable

  @moduletag :regression_check

  describe "ETS tables without :named_table option" do
    test "detects :ets.new/2 without :named_table" do
      code = """
      defmodule MyModule do
        @impl true
        def init(_) do
          table = :ets.new(:my_table, [:set, :protected])
          {:ok, %{table: table}}
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.message =~ ":ets.new/2"
      assert issue.message =~ ":named_table"
      assert issue.message =~ "hot-swap compatibility"
      assert issue.trigger == ":ets.new"
    end

    test "detects multiple :ets.new/2 calls without :named_table" do
      code = """
      defmodule MyModule do
        def create_tables do
          cache = :ets.new(:cache, [:set, :protected])
          index = :ets.new(:index, [:ordered_set, :public])
          {cache, index}
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 2
      triggers = Enum.map(issues, & &1.trigger)
      assert Enum.all?(triggers, &(&1 == ":ets.new"))
    end

    test "detects :ets.new/2 with empty options list" do
      code = """
      defmodule MyModule do
        @impl true
        def init(_) do
          :ets.new(:simple_table, [])
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 1
    end

    test "detects :ets.new/2 with only type options" do
      code = """
      defmodule MyModule do
        def setup do
          :ets.new(:data, [:set])
          :ets.new(:ordered, [:ordered_set])
          :ets.new(:bag_data, [:bag])
          :ets.new(:duplicate_bag, [:duplicate_bag])
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 4
    end

    test "detects :ets.new/2 with access options but no :named_table" do
      code = """
      defmodule MyModule do
        def setup do
          :ets.new(:protected_table, [:set, :protected])
          :ets.new(:private_table, [:set, :private])
          :ets.new(:public_table, [:set, :public])
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 3
    end

    test "detects :ets.new/2 with performance options but no :named_table" do
      code = """
      defmodule MyModule do
        def high_performance_tables do
          :ets.new(:compressed, [:set, :compressed])
          :ets.new(:concurrent, [:set, {:read_concurrency, true}])
          :ets.new(:optimized, [:set, {:write_concurrency, true}, :compressed])
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 3
    end
  end

  describe "ETS tables with :named_table option" do
    test "ignores :ets.new/2 with :named_table" do
      code = """
      defmodule MyModule do
        @impl true
        def init(_) do
          :ets.new(:my_table, [:set, :protected, :named_table])
          {:ok, %{}}
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 0
    end

    test "ignores multiple :ets.new/2 calls with :named_table" do
      code = """
      defmodule MyModule do
        def create_tables do
          :ets.new(:cache, [:set, :protected, :named_table])
          :ets.new(:index, [:ordered_set, :public, :named_table])
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 0
    end

    test "ignores :ets.new/2 with :named_table in different positions" do
      code = """
      defmodule MyModule do
        def setup do
          :ets.new(:table1, [:named_table, :set, :protected])
          :ets.new(:table2, [:set, :named_table, :protected])
          :ets.new(:table3, [:set, :protected, :named_table])
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 0
    end

    test "ignores :ets.new/2 with :named_table and performance options" do
      code = """
      defmodule MyModule do
        def optimized_named_tables do
          :ets.new(:fast_cache, [:set, :named_table, :compressed, {:read_concurrency, true}])
          :ets.new(:writer_table, [:bag, :named_table, {:write_concurrency, true}])
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 0
    end
  end

  describe "mixed scenarios" do
    test "detects only tables without :named_table in mixed code" do
      code = """
      defmodule MyModule do
        def setup_tables do
          # This should be detected - no :named_table
          cache = :ets.new(:cache, [:set, :protected])

          # This should be ignored - has :named_table
          :ets.new(:persistent_data, [:set, :protected, :named_table])

          # This should be detected - no :named_table
          temp = :ets.new(:temp, [:bag, :public])

          {cache, temp}
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 2
    end

    test "handles complex table creation patterns" do
      code = """
      defmodule TableManager do
        def create_cache_system do
          # Cache without named table - should be detected
          cache_opts = [:set, :protected, {:read_concurrency, true}]
          cache = :ets.new(:cache, cache_opts)

          # Index with named table - should be ignored
          index_opts = [:ordered_set, :public, :named_table]
          :ets.new(:index, index_opts)

          # Stats without named table - should be detected
          :ets.new(:stats, [:bag])

          cache
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      # All 3 calls are detected because:
      # 1. cache_opts is a variable (can't statically analyze)
      # 2. index_opts is a variable (even though it contains :named_table, check is conservative)
      # 3. [:bag] is a literal list without :named_table
      assert length(issues) == 3
    end
  end

  describe "edge cases" do
    test "handles :ets.new/2 with variable options" do
      code = """
      defmodule MyModule do
        def dynamic_table(opts) do
          :ets.new(:dynamic, opts)
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      # Variable options can't be statically analyzed, so should be detected
      # (conservative approach - assume no :named_table unless explicitly visible)
      assert length(issues) == 1
    end

    test "handles :ets.new/2 with computed options" do
      code = """
      defmodule MyModule do
        def computed_table do
          base_opts = [:set, :protected]
          opts = base_opts ++ [:compressed]
          :ets.new(:computed, opts)
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      # Computed options can't be statically analyzed
      assert length(issues) == 1
    end

    test "handles :ets.new/2 in different contexts" do
      code = """
      defmodule MyModule do
        def conditional_table(condition) do
          if condition do
            :ets.new(:conditional, [:set, :protected])
          else
            :ets.new(:alternative, [:bag, :public, :named_table])
          end
        end

        def case_table(type) do
          case type do
            :fast -> :ets.new(:fast, [:set])
            :slow -> :ets.new(:slow, [:ordered_set, :named_table])
          end
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      # Should detect the two tables without :named_table
      assert length(issues) == 2
    end

    test "handles :ets.new/2 in anonymous functions" do
      code = """
      defmodule MyModule do
        def table_factory do
          fn name ->
            :ets.new(name, [:set, :protected])
          end
        end

        def table_mapper(names) do
          Enum.map(names, fn name ->
            :ets.new(name, [:bag, :named_table])
          end)
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      # Only the first function creates table without :named_table
      assert length(issues) == 1
    end

    test "handles :ets.new/2 with macro-generated options" do
      code = """
      defmodule MyModule do
        defmacro table_opts, do: [:set, :protected]

        def macro_table do
          :ets.new(:macro, table_opts())
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      # Macro calls can't be statically analyzed
      assert length(issues) == 1
    end
  end

  describe "non-ETS code" do
    test "ignores other function calls" do
      code = """
      defmodule MyModule do
        def other_operations do
          GenServer.start_link(__MODULE__, [])
          Agent.start_link(fn -> %{} end)
          Registry.start_link(keys: :unique, name: MyRegistry)
          Map.new([{:a, 1}, {:b, 2}])
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 0
    end

    test "ignores :ets calls other than :new" do
      code = """
      defmodule MyModule do
        def ets_operations(table) do
          :ets.insert(table, {:key, :value})
          :ets.lookup(table, :key)
          :ets.delete(table, :key)
          :ets.tab2list(table)
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 0
    end

    test "ignores calls to other modules with new function" do
      code = """
      defmodule MyModule do
        def other_new_calls do
          Map.new()
          Set.new()
          MapSet.new()
          Stream.new()
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 0
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyModule do
        def create_table do
          :ets.new(:my_table, [:set])
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.message =~ ":ets.new/2"
      assert issue.message =~ ":named_table"
      assert issue.message =~ "hot-swap"
      assert issue.trigger == ":ets.new"
    end

    test "includes correct line number" do
      code = """
      defmodule MyModule do
        def create_tables do
          # Line 3
          first = :ets.new(:first, [:set])

          # Line 5
          second = :ets.new(:second, [:bag])

          {first, second}
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 2
      line_numbers = Enum.map(issues, & &1.line_no)
      # Should point to the actual :ets.new lines (accounting for comments and spacing)
      assert Enum.all?(line_numbers, &(&1 in [4, 7]))
    end
  end

  describe "real-world patterns" do
    test "detects GenServer state tables without :named_table" do
      code = """
      defmodule MyGenServer do
        use GenServer

        @impl true
        def init(_) do
          state_table = :ets.new(__MODULE__, [:set, :protected])
          {:ok, %{table: state_table}}
        end

        @impl true
        def handle_call(:get_table, _from, state) do
          {:reply, state.table, state}
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 1
    end

    test "detects Agent-based table management without :named_table" do
      code = """
      defmodule TableAgent do
        def start_link(opts) do
          Agent.start_link(fn ->
            table = :ets.new(:agent_table, [:set, :protected])
            %{table: table}
          end, opts)
        end

        def get_table(agent) do
          Agent.get(agent, & &1.table)
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 1
    end

    test "detects cache implementation without :named_table" do
      code = """
      defmodule Cache do
        def start do
          cache = :ets.new(:cache, [:set, :protected, {:read_concurrency, true}])
          lookup = :ets.new(:lookup, [:ordered_set, :protected])
          stats = :ets.new(:stats, [:bag, :public])

          {:ok, {cache, lookup, stats}}
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 3
    end

    test "ignores proper hot-swap compatible implementation" do
      code = """
      defmodule HotSwapCache do
        @impl true
        def init(_) do
          :ets.new(__MODULE__, [:set, :protected, :named_table])
          :ets.new(:cache_index, [:ordered_set, :public, :named_table])
          {:ok, %{}}
        end

        def get(key) do
          case :ets.lookup(__MODULE__, key) do
            [{^key, value}] -> {:ok, value}
            [] -> :not_found
          end
        end
      end
      """

      issues = run_check(EtsWithoutNamedTable, code)

      assert length(issues) == 0
    end
  end
end
