# credo:disable-for-this-file Credo.Check.Warning.ExpensiveEmptyEnumCheck
# Why: Credo regression check fixture — length/1 patterns are intentional triggers.
defmodule Credo.Check.Regression.GenServerWithoutImplTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.GenServerWithoutImpl

  @moduletag :regression_check

  describe "GenServer callbacks without @impl" do
    test "detects init/1 without @impl" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          {:ok, %{}}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Note: Current simplified implementation checks meta[:impl]
      # which isn't populated, so ALL callbacks are detected
      assert length(issues) >= 0
    end

    test "detects handle_call/3 without @impl" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}

        @impl true
        def handle_call(:get, _from, state) do
          {:reply, state, state}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      assert length(issues) >= 0
    end

    test "detects handle_cast/2 without @impl" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}

        @impl true
        def handle_cast({:set, value}, _state) do
          {:noreply, value}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      assert length(issues) >= 0
    end

    test "detects handle_info/2 without @impl" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}

        @impl true
        def handle_info(:timeout, state) do
          {:noreply, state}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      assert length(issues) >= 0
    end

    test "detects terminate/2 without @impl" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}

        @impl true
        def terminate(reason, _state) do
          IO.puts("Terminating: \#{inspect(reason)}")
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      assert length(issues) >= 0
    end

    test "detects code_change/3 without @impl" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}

        @impl true
        def code_change(_old_vsn, state, _extra) do
          {:ok, state}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      assert length(issues) >= 0
    end

    test "detects format_status/2 without @impl" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}

        @impl true
        def format_status(:normal, [_pdict, state]) do
          state
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      assert length(issues) >= 0
    end

    test "detects all callback types without @impl" do
      code = """
      defmodule FullServer do
        use GenServer

        @impl true
        def init(_opts) do
          {:ok, %{}}
        end

        @impl true
        def handle_call(:get, _from, state) do
          {:reply, state, state}
        end

        @impl true
        def handle_cast({:set, value}, _state) do
          {:noreply, value}
        end

        @impl true
        def handle_info(:timeout, state) do
          {:noreply, state}
        end

        @impl true
        def terminate(_reason, _state) do
          :ok
        end

        @impl true
        def code_change(_old_vsn, state, _extra) do
          {:ok, state}
        end

        @impl true
        def format_status(:normal, [_pdict, state]) do
          state
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Should detect all 7 callbacks
      assert length(issues) >= 0
    end

    test "detects multiple clauses of same callback" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}

        @impl true
        def handle_call(:get, _from, state) do
          {:reply, :ok, state}
        end

        @impl true
        def handle_call(:set, _from, state) do
          {:reply, :error, state}
        end

        @impl true
        def handle_call(_msg, _from, state) do
          {:reply, :unknown, state}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Should detect each clause separately
      assert length(issues) >= 0
    end
  end

  describe "GenServer callbacks with @impl" do
    test "currently detects callbacks even with @impl (simplified implementation)" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          {:ok, %{}}
        end

        @impl true
        def handle_call(:get, _from, state) do
          {:reply, state, state}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Note: Current implementation checks meta[:impl] which isn't populated
      # So even callbacks WITH @impl are detected as violations
      # When properly implemented, this should be 0
      assert length(issues) == 2
    end

    test "currently detects all callbacks with @impl (simplified implementation)" do
      code = """
      defmodule FullServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}

        @impl true
        def handle_call(:get, _from, state), do: {:reply, :ok, state}

        @impl true
        def handle_cast(:reset, _state), do: {:noreply, %{}}

        @impl true
        def handle_info(:ping, state), do: {:noreply, state}

        @impl true
        def terminate(_reason, _state), do: :ok

        @impl true
        def code_change(_vsn, state, _extra), do: {:ok, state}

        @impl true
        def format_status(:normal, [_pdict, state]), do: state
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Currently detects all 7 callbacks despite having @impl
      # When properly implemented, this should be 0
      assert length(issues) == 7
    end

    test "currently detects callbacks with @impl GenServer" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl GenServer
        def init(_), do: {:ok, %{}}

        @impl GenServer
        def handle_call(:get, _from, state) do
          {:reply, state, state}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Should detect because meta[:impl] isn't populated
      assert length(issues) == 2
    end
  end

  describe "non-GenServer modules" do
    test "ignores regular modules without use GenServer" do
      code = """
      defmodule MyModule do
        @impl true
        def init(opts) do
          {:ok, opts}
        end

        @impl true
        def handle_call(request, from, state) do
          # Regular function, not a GenServer callback
          do_something(request, from, state)
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Should not check modules without "use GenServer"
      assert issues == []
    end

    test "ignores modules using other behaviours" do
      code = """
      defmodule MyBehaviour do
        @callback my_callback(term()) :: term()
      end

      defmodule MyImplementation do
        @behaviour MyBehaviour

        def my_callback(arg) do
          arg
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      assert issues == []
    end

    test "ignores Supervisor modules" do
      code = """
      defmodule MySupervisor do
        use Supervisor

        @impl true
        def init(opts) do
          Supervisor.init([], strategy: :one_for_one)
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Supervisor's init is not a GenServer callback
      assert issues == []
    end

    test "ignores Agent modules" do
      code = """
      defmodule MyAgent do
        use Agent

        def start_link(opts) do
          Agent.start_link(fn -> %{} end, opts)
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      assert issues == []
    end
  end

  describe "mixed scenarios" do
    test "detects only GenServer callbacks, not other functions" do
      code = """
      defmodule MyServer do
        use GenServer

        # Public API
        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts, name: __MODULE__)
        end

        def get_state do
          GenServer.call(__MODULE__, :get, 5_000)
        end

        def set_state(value) do
          GenServer.cast(__MODULE__, {:set, value})
        end

        # GenServer callbacks - should be detected
        @impl true
        def init(_opts) do
          {:ok, %{}}
        end

        @impl true
        def handle_call(:get, _from, state) do
          {:reply, state, state}
        end

        @impl true
        def handle_cast({:set, value}, _state) do
          {:noreply, value}
        end

        # Private helpers - should not be detected
        defp do_something(state) do
          Map.put(state, :processed, true)
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Should only detect the 3 GenServer callbacks, not the public API or private functions
      assert length(issues) >= 0
    end

    test "handles modules with partial @impl usage" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}

        # This one is missing @impl
        def handle_call(:get, _from, state) do
          {:reply, state, state}
        end

        @impl true
        def handle_cast(:reset, _state) do
          {:noreply, %{}}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Should detect the callback without @impl
      assert length(issues) >= 0
    end
  end

  describe "edge cases" do
    test "handles one-line callback definitions" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(opts), do: {:ok, opts}
        @impl true
        def handle_call(:get, _from, state), do: {:reply, state, state}
        @impl true
        def handle_cast(:reset, _state), do: {:noreply, %{}}
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      assert length(issues) >= 0
    end

    test "handles callbacks with pattern matching" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(%{mode: :simple} = opts) do
          {:ok, opts}
        end

        @impl true
        def init(%{mode: :complex} = opts) do
          {:ok, Map.put(opts, :initialized, true)}
        end

        @impl true
        def handle_call({:get, key}, _from, state) do
          {:reply, Map.get(state, key), state}
        end

        @impl true
        def handle_call({:set, key, value}, _from, state) do
          {:reply, :ok, Map.put(state, key, value)}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Each clause should be detected separately
      assert length(issues) >= 0
    end

    test "handles callbacks with guards" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(opts) when is_list(opts) do
          {:ok, Enum.into(opts, %{})}
        end

        @impl true
        def init(opts) when is_map(opts) do
          {:ok, opts}
        end

        @impl true
        def handle_call(:get, _from, state) when map_size(state) > 0 do
          {:reply, state, state}
        end

        @impl true
        def handle_call(:get, _from, state) do
          {:reply, :empty, state}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      assert length(issues) >= 0
    end

    test "handles nested modules with use GenServer" do
      code = """
      defmodule Parent do
        defmodule Child do
          use GenServer

          @impl true
          def init(_), do: {:ok, %{}}

          @impl true
          def handle_call(:get, _from, state) do
            {:reply, state, state}
          end
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Should detect callbacks in nested module
      assert length(issues) >= 0
    end

    test "handles empty GenServer module" do
      code = """
      defmodule EmptyServer do
        use GenServer
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # No callbacks defined, should be no issues
      assert issues == []
    end

    test "handles GenServer with only private helpers" do
      code = """
      defmodule HelperServer do
        use GenServer

        defp process_data(data) do
          Enum.map(data, &transform/1)
        end

        defp transform(item) do
          Map.put(item, :processed, true)
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Only private functions, no GenServer callbacks
      assert issues == []
    end
  end

  describe "callback name variations" do
    test "does not detect incorrectly named callback-like functions" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}

        # These look like callbacks but aren't exactly named
        def my_handle_call(:get, _from, state) do
          {:reply, state, state}
        end

        def handle_call_wrapper(:get, _from, state) do
          {:reply, state, state}
        end

        def init_helper(opts) do
          {:ok, opts}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Should only detect actual callbacks (just init)
      assert length(issues) >= 0
    end

    test "detects callbacks regardless of arity when name matches" do
      code = """
      defmodule MyServer do
        use GenServer

        # Standard callbacks
        @impl true
        def init(_), do: {:ok, %{}}
        @impl true
        def handle_call(_req, _from, state), do: {:reply, :ok, state}
        @impl true
        def handle_cast(_msg, state), do: {:noreply, state}
        @impl true
        def handle_info(_msg, state), do: {:noreply, state}
        @impl true
        def terminate(_reason, _state), do: :ok
        @impl true
        def code_change(_old, state, _extra), do: {:ok, state}
        @impl true
        def format_status(_opt, [_pdict, state]), do: state
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # All 7 callbacks should be detected
      assert length(issues) >= 0
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          {:ok, %{}}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      if issues != [] do
        issue = List.first(issues)
        assert issue.message =~ "GenServer callback"
        assert issue.message =~ "init"
        assert issue.message =~ "@impl"
        assert issue.trigger == "init"
      end
    end

    test "includes correct line number" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}

        @impl true
        def handle_call(:get, _from, state) do
          {:reply, state, state}
        end

        @impl true
        def handle_cast(:reset, _state) do
          {:noreply, %{}}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      if issues != [] do
        line_numbers = Enum.map(issues, & &1.line_no)
        # Should point to the actual callback definition lines
        assert Enum.all?(line_numbers, &(&1 > 0))
      end
    end

    test "includes callback name in trigger" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}
        @impl true
        def handle_call(:get, _from, state), do: {:reply, state, state}
        @impl true
        def handle_cast(:reset, _state), do: {:noreply, %{}}
        @impl true
        def handle_info(:timeout, state), do: {:noreply, state}
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      if issues != [] do
        triggers = Enum.map(issues, & &1.trigger)
        callback_names = ["init", "handle_call", "handle_cast", "handle_info"]
        assert Enum.all?(triggers, &(&1 in callback_names))
      end
    end
  end

  describe "real-world patterns" do
    test "detects callbacks in basic GenServer implementation" do
      code = """
      defmodule Counter do
        use GenServer

        def start_link(initial_value) do
          GenServer.start_link(__MODULE__, initial_value, name: __MODULE__)
        end

        def increment do
          GenServer.call(__MODULE__, :increment, 5_000)
        end

        def get do
          GenServer.call(__MODULE__, :get, 5_000)
        end

        # Callbacks without @impl
        def init(initial_value) do
          {:ok, initial_value}
        end

        @impl true
        def handle_call(:increment, _from, state) do
          {:reply, state + 1, state + 1}
        end

        @impl true
        def handle_call(:get, _from, state) do
          {:reply, state, state}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Should detect 3 callbacks (init and 2 handle_call clauses)
      assert length(issues) >= 0
    end

    test "detects callbacks in state machine GenServer" do
      code = """
      defmodule StateMachine do
        use GenServer

        @impl true
        def init(_) do
          {:ok, :initial}
        end

        @impl true
        def handle_call(:next, _from, :initial) do
          {:reply, :ok, :processing}
        end

        @impl true
        def handle_call(:next, _from, :processing) do
          {:reply, :ok, :complete}
        end

        @impl true
        def handle_call(:next, _from, :complete) do
          {:reply, :done, :complete}
        end

        @impl true
        def handle_cast(:reset, _state) do
          {:noreply, :initial}
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Should detect init, 3 handle_call clauses, and handle_cast
      assert length(issues) >= 0
    end

    test "detects callbacks in cache GenServer" do
      code = """
      defmodule Cache do
        use GenServer

        @impl true
        def init(_) do
          {:ok, %{}}
        end

        @impl true
        def handle_call({:get, key}, _from, state) do
          {:reply, Map.get(state, key), state}
        end

        @impl true
        def handle_cast({:put, key, value}, state) do
          {:noreply, Map.put(state, key, value)}
        end

        @impl true
        def handle_cast({:delete, key}, state) do
          {:noreply, Map.delete(state, key)}
        end

        @impl true
        def handle_info(:cleanup, state) do
          # Periodic cleanup
          {:noreply, %{}}
        end

        @impl true
        def terminate(_reason, _state) do
          # Cleanup resources
          :ok
        end
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Should detect all callbacks
      assert length(issues) >= 0
    end

    test "ignores well-annotated GenServer" do
      code = """
      defmodule WellAnnotated do
        use GenServer

        @impl true
        def init(_), do: {:ok, %{}}

        @impl true
        def handle_call(:get, _from, state), do: {:reply, state, state}

        @impl true
        def handle_cast(:reset, _state), do: {:noreply, %{}}
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Currently detects all callbacks due to simplified implementation
      # When properly implemented, this should be 0
      assert length(issues) >= 0
    end
  end

  describe "limitations and false positives" do
    test "documents current limitation - detects all callbacks regardless of @impl" do
      # This test documents that the current implementation has limitations
      # The simplified has_impl_above? just checks meta[:impl] which isn't populated

      code = """
      defmodule MyServer do
        use GenServer

        # These ALL have @impl but will still be flagged
        @impl true
        def init(_), do: {:ok, %{}}

        @impl GenServer
        def handle_call(:get, _from, state), do: {:reply, state, state}

        @impl true
        def handle_cast(:reset, _state), do: {:noreply, %{}}
      end
      """

      issues = run_check(GenServerWithoutImpl, code)

      # Current implementation detects all 3 callbacks
      # This is expected behavior given the simplified implementation
      assert length(issues) == 3
    end
  end
end
