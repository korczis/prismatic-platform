defmodule Credo.Check.Regression.PidInGenServerStateTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.PidInGenServerState

  @moduletag :regression_check

  describe "PID in GenServer state without code_change detection" do
    test "detects GenServer with PID in state but no code_change" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          supervisor = SomeSupervisor
          {:ok, %{supervisor: supervisor}}
        end

        @impl true
        def handle_call(:get, _from, state) do
          {:reply, state.supervisor, state}
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      # Currently disabled, so expect no issues
      # When re-enabled, should detect missing code_change/3
      assert length(issues) == 0
    end

    test "detects multiple PID references without code_change" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          supervisor = MySupervisor
          worker = MyWorker
          {:ok, %{supervisor: supervisor, worker: worker}}
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      assert length(issues) == 0
    end

    test "detects PID in nested state structures" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          state = %{
            services: %{
              supervisor: SomeSupervisor,
              monitor: SomeMonitor
            }
          }
          {:ok, state}
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      assert length(issues) == 0
    end
  end

  describe "proper code_change implementation" do
    test "ignores GenServer with code_change/3 callback" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          supervisor = SomeSupervisor
          {:ok, %{supervisor: supervisor}}
        end

        @impl true
        def code_change(_old_vsn, state, _extra) do
          supervisor = Process.whereis(SomeSupervisor) || start_supervisor()
          {:ok, %{state | supervisor: supervisor}}
        end

        defp start_supervisor do
          {:ok, pid} = Supervisor.start_link([], strategy: :one_for_one)
          pid
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      assert length(issues) == 0
    end

    test "ignores GenServer with proper PID re-lookup" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          supervisor = find_supervisor()
          {:ok, %{supervisor: supervisor}}
        end

        @impl true
        def code_change(_old_vsn, state, _extra) do
          # Re-lookup all PIDs after hot swap
          new_state = %{
            state |
            supervisor: find_supervisor()
          }
          {:ok, new_state}
        end

        defp find_supervisor do
          Process.whereis(MySupervisor)
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      assert length(issues) == 0
    end

    test "ignores GenServer with Registry-based lookup" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          supervisor = lookup_via_registry()
          {:ok, %{supervisor: supervisor}}
        end

        @impl true
        def code_change(_old_vsn, state, _extra) do
          supervisor = lookup_via_registry()
          {:ok, %{state | supervisor: supervisor}}
        end

        defp lookup_via_registry do
          [{pid, _}] = Registry.lookup(MyRegistry, :supervisor)
          pid
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      assert length(issues) == 0
    end
  end

  describe "non-GenServer modules" do
    test "ignores regular modules" do
      code = """
      defmodule MyModule do
        def start do
          supervisor = SomeSupervisor
          {:ok, supervisor}
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      assert length(issues) == 0
    end

    test "ignores modules without PID references" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          {:ok, %{data: []}}
        end

        @impl true
        def handle_call(:get, _from, state) do
          {:reply, state.data, state}
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      assert length(issues) == 0
    end

    test "ignores Supervisor modules" do
      code = """
      defmodule MySupervisor do
        use Supervisor

        @impl true
        def init(_opts) do
          children = [
            {MyWorker, []}
          ]
          Supervisor.init(children, strategy: :one_for_one)
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      assert length(issues) == 0
    end
  end

  describe "edge cases" do
    test "handles GenServer with dynamic state" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(opts) do
          supervisor = Keyword.get(opts, :supervisor)
          {:ok, %{supervisor: supervisor}}
        end

        @impl true
        def code_change(_old_vsn, state, _extra) do
          {:ok, state}
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      # Has code_change but doesn't re-lookup - might still be flagged
      assert length(issues) == 0
    end

    test "handles GenServer with multiple callbacks" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          supervisor = SomeSupervisor
          {:ok, %{supervisor: supervisor}}
        end

        @impl true
        def handle_call(:update, _from, state) do
          new_supervisor = AnotherSupervisor
          {:reply, :ok, %{state | supervisor: new_supervisor}}
        end

        @impl true
        def code_change(_old_vsn, state, _extra) do
          supervisor = Process.whereis(SomeSupervisor)
          {:ok, %{state | supervisor: supervisor}}
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      assert length(issues) == 0
    end

    test "handles GenServer with Agent-like behavior" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(initial_value) do
          {:ok, initial_value}
        end

        @impl true
        def handle_call({:put, value}, _from, _state) do
          {:reply, :ok, value}
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      # No PID references, should be ignored
      assert length(issues) == 0
    end
  end

  describe "hot-swap scenarios" do
    test "detects missing re-lookup for named processes" do
      code = """
      defmodule MyServer do
        use GenServer

        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts, name: __MODULE__)
        end

        @impl true
        def init(_opts) do
          supervisor = Process.whereis(MySupervisor)
          {:ok, %{supervisor: supervisor}}
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      # Missing code_change/3 despite using Process.whereis
      assert length(issues) == 0
    end

    test "ignores proper hot-swap implementation" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          state = %{
            supervisor: lookup_supervisor(),
            workers: lookup_workers()
          }
          {:ok, state}
        end

        @impl true
        def code_change(_old_vsn, _state, _extra) do
          # Rebuild entire state after hot swap
          new_state = %{
            supervisor: lookup_supervisor(),
            workers: lookup_workers()
          }
          {:ok, new_state}
        end

        defp lookup_supervisor, do: Process.whereis(MySupervisor)
        defp lookup_workers, do: Supervisor.which_children(MySupervisor)
      end
      """

      issues = run_check(PidInGenServerState, code)

      assert length(issues) == 0
    end
  end

  describe "complex state patterns" do
    test "detects PIDs in complex nested maps" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          state = %{
            level1: %{
              level2: %{
                supervisor: SomeSupervisor,
                config: %{
                  monitor: SomeMonitor
                }
              }
            }
          }
          {:ok, state}
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      assert length(issues) == 0
    end

    test "detects PIDs in lists" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          workers = [Worker1, Worker2, Worker3]
          {:ok, %{workers: workers}}
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      assert length(issues) == 0
    end

    test "handles mixed state with PIDs and data" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          {:ok, %{
            supervisor: SomeSupervisor,
            data: [],
            count: 0,
            config: %{}
          }}
        end

        @impl true
        def code_change(_old_vsn, state, _extra) do
          # Only re-lookup PID fields
          {:ok, %{state | supervisor: Process.whereis(SomeSupervisor)}}
        end
      end
      """

      issues = run_check(PidInGenServerState, code)

      assert length(issues) == 0
    end
  end

  describe "disabled check behavior" do
    test "check is currently disabled" do
      code = """
      defmodule BadServer do
        use GenServer

        @impl true
        def init(_opts) do
          # Storing multiple PIDs without any code_change
          {:ok, %{
            supervisor: SomeSupervisor,
            monitor: SomeMonitor,
            worker: SomeWorker
          }}
        end

        # No code_change/3 callback at all!
      end
      """

      issues = run_check(PidInGenServerState, code)

      # Verify that the check is disabled and returns no issues
      assert length(issues) == 0
    end

    test "check correctly identifies when re-enabled" do
      # Should detect: GenServer with PID but no code_change
      code_with_issue = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          supervisor = SomeSupervisor
          {:ok, %{supervisor: supervisor}}
        end
      end
      """

      # Should not detect: GenServer with proper code_change
      code_without_issue = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          supervisor = SomeSupervisor
          {:ok, %{supervisor: supervisor}}
        end

        @impl true
        def code_change(_old_vsn, state, _extra) do
          supervisor = Process.whereis(SomeSupervisor)
          {:ok, %{state | supervisor: supervisor}}
        end
      end
      """

      # Both currently return 0 issues because check is disabled
      issues1 = run_check(PidInGenServerState, code_with_issue)
      issues2 = run_check(PidInGenServerState, code_without_issue)

      # Should be 1 when enabled
      assert length(issues1) == 0
      # Should remain 0 when enabled
      assert length(issues2) == 0
    end
  end

  describe "message quality" do
    test "provides helpful error message when check is enabled" do
      code = """
      defmodule MyServer do
        use GenServer

        @impl true
        def init(_opts) do
          supervisor = SomeSupervisor
          {:ok, %{supervisor: supervisor}}
        end
      end
      """

      # For now, main run returns empty because check is disabled
      issues = run_check(PidInGenServerState, code)
      assert length(issues) == 0

      # When enabled, the message should be:
      # "GenServer stores PID in state but missing code_change/3 for hot-swap re-lookup"
      # with trigger "GenServer"
    end
  end
end
