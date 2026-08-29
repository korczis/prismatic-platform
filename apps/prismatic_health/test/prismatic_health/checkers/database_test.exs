defmodule PrismaticHealth.Checkers.DatabaseTest do
  use ExUnit.Case, async: true

  alias PrismaticHealth.Checkers.Database

  # Fake Ecto-repo-shaped modules used to exercise Database's rescue/catch
  # branches deterministically, without depending on a live Postgres/MySQL/
  # SQLite connection. Each implements just enough of the Ecto.Repo surface
  # (`__adapter__/0` + `query/3`) for the private `repo_available?/1` check
  # (`Code.ensure_loaded/1` == `{:module, repo}` and
  # `function_exported?(repo, :__adapter__, 0)`) to treat them as an
  # available repo, so `collect_single_repo_info/2` proceeds into
  # `test_connection/2` and `execute_safe_query/3` against our fake query
  # implementation instead of being filtered out as inaccessible.
  #
  # None of these fakes define `get_dynamic_repo/0`, so
  # `get_pool_info/1` (private, called when `include_pool_stats: true`)
  # deterministically hits its own `UndefinedFunctionError` rescue branch
  # rather than attempting a real `DBConnection.status/1` call against a
  # pool that was never started.

  defmodule FakeWorkingRepo do
    @moduledoc false
    def __adapter__, do: :fake_adapter
    def query(_query, _params, _opts \\ []), do: {:ok, %{num_rows: 1, rows: [[1]], columns: ["health_check"]}}
  end

  defmodule FakeEmptyResultRepo do
    @moduledoc false
    def __adapter__, do: :fake_adapter
    def query(_query, _params, _opts \\ []), do: {:ok, %{num_rows: 0, rows: [], columns: []}}
  end

  defmodule FakeErrorTupleRepo do
    @moduledoc false
    def __adapter__, do: :fake_adapter
    def query(_query, _params, _opts \\ []), do: {:error, :simulated_query_error}
  end

  # Simulates the Postgrex.Error / DBConnection.ConnectionError class of
  # failure documented in database.ex's ZERO:BARE_RESCUE_OK comments: an
  # adapter-specific exception raised out of `repo.query/3`.
  defmodule FakeRaisingRepo do
    @moduledoc false
    def __adapter__, do: :fake_adapter
    def query(_query, _params, _opts \\ []), do: raise(ArgumentError, "simulated fake adapter failure")
  end

  # Simulates a query timeout exit signal, caught by the `:exit, {:timeout, _}`
  # clauses in `test_connection/2` and `execute_safe_query/3`.
  defmodule FakeTimeoutRepo do
    @moduledoc false
    def __adapter__, do: :fake_adapter
    def query(_query, _params, _opts \\ []), do: exit({:timeout, :simulated_fake_timeout})
  end

  # Simulates a thrown (non-exit, non-raise) value, caught by the generic
  # `kind, error ->` catch clauses.
  defmodule FakeThrowRepo do
    @moduledoc false
    def __adapter__, do: :fake_adapter
    def query(_query, _params, _opts \\ []), do: throw(:simulated_fake_throw)
  end

  describe "health_check/1 - repo discovery and graceful degradation" do
    test "returns a well-formed health result with no repos configured" do
      result = Database.health_check([])
      assert {:ok, status, data} = result
      assert status in [:healthy, :degraded, :unhealthy]
      assert is_map(data)

      assert Map.has_key?(data, :repos)
      assert Map.has_key?(data, :total_repos)
      assert Map.has_key?(data, :healthy_repos)
      assert Map.has_key?(data, :failed_repos)
      assert Map.has_key?(data, :average_query_time)
      assert Map.has_key?(data, :recommendations)
      assert is_list(data.repos)
      assert is_integer(data.total_repos)
      assert is_integer(data.healthy_repos)
      assert is_integer(data.failed_repos)
      assert is_number(data.average_query_time)
      assert is_list(data.recommendations)
      assert data.recommendations != []
    end

    test "auto-discovers repos via :application.get_key/2 without crashing when opts omit :repos" do
      # On this machine/app, discover_repos/0 (private) looks up
      # `:application.get_key(:prismatic_platform, :modules)` -- an
      # application name that does not exist in this umbrella (real apps are
      # named e.g. :prismatic, :prismatic_ir_pvm, ...), so :application.get_key/2
      # returns :undefined and discover_repos/0 falls back to `[]`. This
      # asserts that real, reproducible behavior rather than assuming any
      # repos get discovered.
      {:ok, _status, data} = Database.health_check([])
      assert data.total_repos == 0
      assert data.repos == []
    end

    test "filters out repos that are not atoms instead of crashing (FunctionClauseError path)" do
      # Code.ensure_loaded/1 raises FunctionClauseError for non-atom
      # arguments (verified empirically); repo_available?/1 (private)
      # rescues that internally and treats the repo as unavailable.
      result = Database.health_check(repos: ["a_string_repo", 123, %{}])
      assert {:ok, status, data} = result
      assert status in [:healthy, :degraded, :unhealthy]
      assert data.repos == []
      assert data.total_repos == 0
    end

    test "filters out atoms that are not loadable modules instead of crashing" do
      result = Database.health_check(repos: [:definitely_not_a_real_module_xyz])
      assert {:ok, _status, data} = result
      assert data.repos == []
      assert data.total_repos == 0
    end

    test "filters out real modules that are not Ecto repos instead of crashing" do
      # Enum is a real, loaded module but does not export __adapter__/0, so
      # repo_available?/1 returns false without raising.
      result = Database.health_check(repos: [Enum, String])
      assert {:ok, _status, data} = result
      assert data.repos == []
      assert data.total_repos == 0
    end

    test "reports healthy status when there are zero repos to check" do
      assert {:ok, :healthy, data} = Database.health_check(repos: [])
      assert data.total_repos == 0
      assert data.failed_repos == 0
    end
  end

  describe "health_check/1 - rescue-guarded exception paths against fake repos" do
    test "collects full repo info when repo.query/3 succeeds" do
      {:ok, status, data} = Database.health_check(repos: [FakeWorkingRepo])
      assert status in [:healthy, :degraded, :unhealthy]
      assert data.total_repos == 1
      assert [repo_info] = data.repos
      assert repo_info.repo == FakeWorkingRepo
      assert repo_info.accessible == true
      assert repo_info.connection_test.status == :connected
      assert Map.has_key?(repo_info, :basic_queries)
      assert Map.has_key?(repo_info, :adapter_checks)
      # "fake_adapter" doesn't match the Postgres/MySQL/SQLite adapter-name
      # cases in add_adapter_specific_checks/3 (private), so it falls
      # through to the not_implemented default branch.
      assert repo_info.adapter_checks.specific_checks == :not_implemented
      assert data.healthy_repos == 1
      assert data.failed_repos == 0

      # include_pool_stats defaults to true; FakeWorkingRepo does not define
      # get_dynamic_repo/0, so get_pool_info/1 (private) deterministically
      # hits its UndefinedFunctionError rescue branch.
      assert Map.has_key?(data, :pool_statistics)
      assert [pool_entry] = data.pool_statistics.pools
      assert pool_entry.pool_info == %{error: "pool_info_unavailable"}
    end

    test "gracefully handles a query returning a non-single-row {:ok, result} tuple" do
      {:ok, _status, data} = Database.health_check(repos: [FakeEmptyResultRepo])
      assert [repo_info] = data.repos
      assert repo_info.accessible == true
      assert repo_info.connection_test.status == :connected
      assert Map.has_key?(repo_info.connection_test, :result)
    end

    test "gracefully handles a query returning an {:error, reason} tuple" do
      {:ok, _status, data} = Database.health_check(repos: [FakeErrorTupleRepo])
      assert [repo_info] = data.repos
      assert repo_info.accessible == true
      assert repo_info.connection_test.status == :error
      assert repo_info.connection_test.error =~ "simulated_query_error"
      assert data.failed_repos == 1
    end

    test "gracefully handles a raised exception from repo.query/3 (ArgumentError path)" do
      {:ok, status, data} = Database.health_check(repos: [FakeRaisingRepo])
      assert status in [:healthy, :degraded, :unhealthy]
      assert [repo_info] = data.repos
      assert repo_info.accessible == true
      assert repo_info.connection_test.status == :exception
      assert repo_info.connection_test.error =~ "simulated fake adapter failure"
      assert data.failed_repos == 1
    end

    test "gracefully handles a query timeout exit signal" do
      {:ok, _status, data} = Database.health_check(repos: [FakeTimeoutRepo])
      assert [repo_info] = data.repos
      assert repo_info.accessible == true
      assert repo_info.connection_test.status == :timeout
      assert repo_info.connection_test.error == "query_timeout"
    end

    test "gracefully handles a thrown (non-exit, non-raise) value from repo.query/3" do
      {:ok, _status, data} = Database.health_check(repos: [FakeThrowRepo])
      assert [repo_info] = data.repos
      assert repo_info.accessible == true
      assert repo_info.connection_test.status == :error
      assert repo_info.connection_test.error =~ "throw"
      assert repo_info.connection_test.error =~ "simulated_fake_throw"
    end

    test "handles a mix of working, failing, and inaccessible repos in a single call" do
      {:ok, status, data} =
        Database.health_check(repos: [FakeWorkingRepo, FakeRaisingRepo, :not_a_real_module, FakeTimeoutRepo])

      assert status in [:healthy, :degraded, :unhealthy]
      # :not_a_real_module is filtered out (not accessible); the other three
      # remain (all accessible, some failed).
      assert data.total_repos == 3
      assert data.healthy_repos == 1
      assert data.failed_repos == 2
      assert data.recommendations != []
    end
  end

  describe "health_check/1 - outer exception boundary" do
    test "returns an {:error, {:exception, _}} tuple instead of crashing when opts is not a keyword list" do
      # build_config/1 (private) calls Keyword.get/3 on opts directly;
      # passing a non-list raises FunctionClauseError (verified empirically),
      # which is not caught by any inner rescue and propagates to the
      # top-level try/rescue in health_check/1.
      result = Database.health_check(:not_a_keyword_list)
      assert {:error, {:exception, message}} = result
      assert is_binary(message)
    end
  end

  describe "health_check/1 - options handling" do
    test "handles nil/default options gracefully" do
      result = Database.health_check()
      assert match?({:ok, _status, _data}, result)
    end

    test "ignores unknown options" do
      result = Database.health_check(unknown_option: :value, another: 123)
      assert match?({:ok, _status, _data}, result)
    end

    test "respects custom timeout and query_timeout options without crashing" do
      result = Database.health_check(repos: [FakeWorkingRepo], timeout: 500, query_timeout: 250)
      assert match?({:ok, _status, _data}, result)
    end

    test "respects include_pool_stats: false" do
      {:ok, _status, data} = Database.health_check(repos: [FakeWorkingRepo], include_pool_stats: false)
      refute Map.has_key?(data, :pool_statistics)
    end

    test "respects include_slow_queries: true" do
      {:ok, _status, data} = Database.health_check(repos: [FakeWorkingRepo], include_slow_queries: true)
      assert Map.has_key?(data, :slow_query_analysis)
    end

    test "respects a custom health_query option" do
      result = Database.health_check(repos: [FakeWorkingRepo], health_query: "SELECT 42")
      assert match?({:ok, _status, _data}, result)
    end
  end

  describe "health_check/1 - status determination" do
    test "reports unhealthy status when any repo has failed" do
      assert {:ok, :unhealthy, data} = Database.health_check(repos: [FakeRaisingRepo])
      assert data.failed_repos > 0
    end

    test "reports healthy status when all repos are connected" do
      assert {:ok, :healthy, data} = Database.health_check(repos: [FakeWorkingRepo])
      assert data.healthy_repos == data.total_repos
    end
  end

  describe "health_check/1 - performance characteristics" do
    test "completes within a reasonable time budget" do
      start_time = System.monotonic_time()
      Database.health_check(repos: [FakeWorkingRepo])
      duration = System.monotonic_time() - start_time
      duration_ms = System.convert_time_unit(duration, :native, :millisecond)

      assert duration_ms < 5_000
    end

    test "handles concurrent calls correctly" do
      tasks =
        for _i <- 1..5 do
          Task.async(fn -> Database.health_check(repos: [FakeWorkingRepo]) end)
        end

      results = Enum.map(tasks, &Task.await/1)

      Enum.each(results, fn result ->
        assert match?({:ok, _status, _data}, result)
      end)
    end
  end

  describe "telemetry integration" do
    test "emits a completion telemetry event with duration measurement" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-database-complete",
        [:prismatic_health, :checker, :database, :complete],
        fn event, measurements, metadata, _config ->
          send(test_pid, {ref, :telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      Database.health_check(repos: [FakeWorkingRepo])

      assert_receive {^ref, :telemetry_event, event, measurements, metadata}, 5000
      assert event == [:prismatic_health, :checker, :database, :complete]
      assert is_integer(measurements.duration)
      assert metadata.checker == :database

      :telemetry.detach("test-database-complete")
    end
  end
end
