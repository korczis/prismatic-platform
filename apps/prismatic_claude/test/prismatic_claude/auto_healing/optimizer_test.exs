defmodule PrismaticClaude.AutoHealing.OptimizerTest do
  @moduledoc """
  Regression and behavior test suite for `PrismaticClaude.AutoHealing.Optimizer`.

  Exercises the real public GenServer API rather than mere existence checks:

  - `start_link/1` — registers itself under its own module name.
  - `optimize/1` — runs a single optimization pass for each `optimization_type`
    (`:database_pool`, `:cache`, `:memory`, `:cpu`, `:query`, `:cost`, `:all`)
    and asserts the well-formed `optimization_result` envelope.
  - `optimize_all/0` — runs the full six-component sweep.
  - `get_recommendations/0` — recommendation generation from optimization
    history.
  - `get_optimization_history/1` — history accumulation and `:limit` handling.
  - `get_performance_baseline/0` and `rebuild_baseline/0` — baseline lifecycle.

  `:database_pool` and `:query` transitively call `Prismatic.Repo.query/3`
  (via `collect_database_pool_metrics/0` and `collect_query_metrics/0`).
  Whether Postgres/TimescaleDB is reachable from this suite depends on the
  sandbox this runs in. Both `perform_optimization_for_type/2` clauses for
  those types, and their underlying `collect_*_metrics/0` helpers, already
  carry typed `rescue error in [Postgrex.Error, DBConnection.ConnectionError]`
  clauses plus an outer catch-all rescue in `execute_optimization/2` — so
  regardless of DB reachability, `optimize/1` must never crash the calling
  process and must always return either `{:ok, result}` (DB reachable, or a
  gracefully-degraded estimate) or `{:error, result}` (DB unreachable and the
  failure surfaced). Tests for those two types assert this tolerant contract;
  tests for the DB-independent types (`:cache`, `:memory`, `:cpu`, `:cost`)
  assert the full `{:ok, result}` shape directly, since they only touch
  `:erlang.memory/0`, `:ets`, and VM scheduler introspection.

  `Optimizer` registers itself under its own module name (`name: __MODULE__`
  in `start_link/1`), so this suite runs with `async: false` and starts/stops
  its own GenServer instance per test to avoid name clashes with any other
  concurrently running test file. Each test starts the optimizer with
  `auto_optimize: false` so no background optimization timer interferes with
  test isolation (the initial performance-baseline computation kicked off via
  `Task.start/1` in `init/1` is unconditional and independent of that flag,
  but runs in a detached process and cannot crash the GenServer under test).
  """

  use ExUnit.Case, async: false

  alias PrismaticClaude.AutoHealing.Optimizer

  @optimization_types [:database_pool, :cache, :memory, :cpu, :query, :cost]
  @valid_statuses [:success, :partial, :skipped, :failed]

  setup do
    {:ok, pid} = Optimizer.start_link(auto_optimize: false)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    %{pid: pid}
  end

  defp assert_optimization_result(result, expected_type) do
    assert result.type == expected_type
    assert result.status in @valid_statuses
    assert is_list(result.improvements)
    assert is_map(result.metrics_before)
    assert is_map(result.metrics_after)
    assert is_integer(result.duration_ms)
    assert result.duration_ms >= 0
    assert is_list(result.recommendations)
    assert %DateTime{} = result.timestamp

    Enum.each(result.improvements, fn improvement ->
      assert Map.has_key?(improvement, :action)
      assert Map.has_key?(improvement, :priority)
    end)
  end

  describe "start_link/1" do
    test "starts the GenServer and registers it under its own module name", %{pid: pid} do
      assert Process.alive?(pid)
      assert Process.whereis(Optimizer) == pid
    end
  end

  describe "optimize/1 — DB-independent types" do
    for type <- [:cache, :memory, :cpu, :cost] do
      test "optimizes #{type} and returns a well-formed result" do
        type = unquote(type)
        assert {:ok, result} = Optimizer.optimize(type)
        assert_optimization_result(result, type)
      end
    end
  end

  describe "optimize/1 — DB-dependent types" do
    test "optimizes :database_pool gracefully whether or not Postgres is reachable" do
      case Optimizer.optimize(:database_pool) do
        {:ok, result} -> assert_optimization_result(result, :database_pool)
        {:error, result} -> assert result.type == :database_pool
      end
    end

    test "optimizes :query gracefully whether or not Postgres is reachable" do
      case Optimizer.optimize(:query) do
        {:ok, result} -> assert_optimization_result(result, :query)
        {:error, result} -> assert result.type == :query
      end
    end
  end

  describe "optimize/1 — :all aggregate type" do
    test "aggregates improvements across every component without crashing" do
      case Optimizer.optimize(:all) do
        {:ok, result} ->
          assert result.type == :all
          assert result.status in @valid_statuses
          assert is_list(result.improvements)

        {:error, result} ->
          assert result.type == :all
      end

      # The GenServer must still be alive and responsive afterwards, regardless
      # of whether any DB-backed sub-step degraded gracefully.
      assert Process.alive?(Process.whereis(Optimizer))
    end
  end

  describe "optimize_all/0" do
    test "runs the full six-component sweep and returns one result per type" do
      assert {:ok, results} = Optimizer.optimize_all()
      assert is_list(results)
      assert length(results) == length(@optimization_types)
      assert Enum.map(results, & &1.type) == @optimization_types

      Enum.each(results, fn result ->
        assert result.status in @valid_statuses
        assert is_list(result.improvements)
        assert %DateTime{} = result.timestamp
      end)
    end

    test "records every sweep result in the optimization history" do
      assert {:ok, results} = Optimizer.optimize_all()
      assert {:ok, history} = Optimizer.get_optimization_history(limit: 100)

      assert length(history) >= length(results)
    end
  end

  describe "get_recommendations/0" do
    test "returns general guidance before any optimization has run" do
      assert {:ok, recommendations} = Optimizer.get_recommendations()
      assert is_list(recommendations)
      assert length(recommendations) >= 1

      Enum.each(recommendations, fn recommendation ->
        assert Map.has_key?(recommendation, :priority)
        assert Map.has_key?(recommendation, :category)
        assert Map.has_key?(recommendation, :description)
        assert Map.has_key?(recommendation, :impact)
        assert Map.has_key?(recommendation, :effort)
        assert Map.has_key?(recommendation, :estimated_improvement)
      end)
    end

    test "still returns a well-formed list after optimizations have run" do
      {:ok, _results} = Optimizer.optimize_all()

      assert {:ok, recommendations} = Optimizer.get_recommendations()
      assert is_list(recommendations)
    end
  end

  describe "get_optimization_history/1" do
    test "returns an empty history before any optimization has occurred" do
      assert {:ok, []} = Optimizer.get_optimization_history()
    end

    test "returns recorded results after optimize/1, respecting :limit" do
      assert {:ok, _result} = Optimizer.optimize(:cache)
      assert {:ok, _result} = Optimizer.optimize(:memory)

      assert {:ok, limited_history} = Optimizer.get_optimization_history(limit: 1)
      assert length(limited_history) == 1

      assert {:ok, full_history} = Optimizer.get_optimization_history()
      assert length(full_history) == 2
      # Most recent result is prepended first.
      assert hd(full_history).type == :memory
    end

    test "defaults to a limit of 100 when no options are given" do
      assert {:ok, _result} = Optimizer.optimize(:cost)
      assert {:ok, history} = Optimizer.get_optimization_history([])
      assert is_list(history)
      assert length(history) <= 100
    end
  end

  describe "get_performance_baseline/0" do
    test "returns either the not-ready error or a well-formed baseline" do
      case Optimizer.get_performance_baseline() do
        {:error, :baseline_not_ready} ->
          :ok

        {:ok, baseline} ->
          assert %DateTime{} = baseline.computed_at
          assert is_integer(baseline.period_days)
          assert is_map(baseline.metrics)
      end
    end
  end

  describe "rebuild_baseline/0" do
    test "always returns :ok (asynchronous cast) and keeps the process alive", %{pid: pid} do
      assert :ok = Optimizer.rebuild_baseline()
      assert Process.alive?(pid)
    end
  end
end
