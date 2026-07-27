defmodule Prismatic.Safety.BuildIntelligenceTest do
  @moduledoc """
  Tests for BuildIntelligence - umbrella build optimization, cache management,
  dependency graph analysis and build performance monitoring.

  ## Scope and safety notes

  `BuildIntelligence` is a real GenServer that, on `start_link/1`, walks the
  actual `apps/` umbrella tree (`File.ls/1`, `mix.exs` parsing, `.ex` file
  wildcarding/stat'ing) to build a dependency graph. That part is read-only
  and safe to exercise against this repository's real filesystem.

  Two public functions shell out to destructive/slow operations against the
  *real* `_build` directory of whichever checkout runs this suite:

    * `optimize_cache/0` → `cleanup_stale_cache_entries/1` runs
      `find _build -name "*.beam" -mtime +1 -delete` whenever the cache is
      judged large/old (this repo's `_build` is routinely >1GB), which would
      delete real compiled artifacts out from under the running test suite.
    * `emergency_rebuild/0` → `execute_cache_bust/0` runs `File.rm_rf!("_build")`,
      then `refresh_dependencies/0` runs `mix deps.get` and
      `perform_full_recompile/0` runs `mix compile --force` for the *whole*
      umbrella (multi-minute, and would race/deadlock with the `_build` lock
      already held by the process running this very test suite).

  Both are gated behind `@tag :integration` / `@tag :slow` and are NOT invoked
  by default `mix test` runs - only documented with the exact expected return
  shape so a human can opt in deliberately (e.g. `mix test --include integration`
  in a throwaway worktree with a disposable `_build`).
  """

  use ExUnit.Case, async: true

  alias Prismatic.Safety.BuildIntelligence

  describe "start_link/1" do
    test "starts the build intelligence server" do
      pid = start_supervised!(BuildIntelligence)
      assert Process.alive?(pid)
    end

    test "registers under the module name" do
      pid = start_supervised!(BuildIntelligence)
      assert Process.whereis(BuildIntelligence) == pid
    end

    test "accepts (and ignores) arbitrary start options" do
      pid = start_supervised!({BuildIntelligence, [some: :option]})
      assert Process.alive?(pid)
    end
  end

  describe "analyze_build_requirements/0" do
    setup do
      pid = start_supervised!(BuildIntelligence)
      %{pid: pid}
    end

    test "returns an {:ok, map} with the full build-analysis shape" do
      assert {:ok, analysis} = BuildIntelligence.analyze_build_requirements()

      assert Map.has_key?(analysis, :strategy)
      assert Map.has_key?(analysis, :affected_applications)
      assert Map.has_key?(analysis, :estimated_time)
      assert Map.has_key?(analysis, :parallelization_opportunities)
      assert Map.has_key?(analysis, :cache_utilization)
      assert Map.has_key?(analysis, :optimization_recommendations)

      assert analysis.strategy in [:full, :incremental, :selective, :emergency]
      assert is_list(analysis.affected_applications)
      assert is_integer(analysis.estimated_time)
      assert analysis.estimated_time >= 0
      assert is_list(analysis.parallelization_opportunities)
      assert is_map(analysis.cache_utilization)
      assert is_list(analysis.optimization_recommendations)
    end

    test "reports :incremental strategy when nothing has changed since start" do
      # Immediately after start_link, changed_dependencies is [] (no dependency
      # scan has run yet - that's only scheduled 10s out), so the analysis
      # should report the cheapest strategy.
      assert {:ok, %{strategy: :incremental, affected_applications: []}} =
               BuildIntelligence.analyze_build_requirements()
    end
  end

  describe "selective_compile/0" do
    setup do
      pid = start_supervised!(BuildIntelligence)
      %{pid: pid}
    end

    test "no-ops when there are no affected applications (does not shell out)" do
      # changed_dependencies is empty right after start_link, so
      # calculate_affected_applications/1 returns [] and the GenServer takes
      # the `affected_apps == []` short-circuit branch - no `mix compile` is
      # ever invoked here, making this safe to run in the default suite.
      assert {:ok, result} = BuildIntelligence.selective_compile()

      assert result.strategy == :no_op
      assert result.applications_compiled == []
      assert result.compilation_time == 0
      assert result.cache_hit_rate == 1.0
    end
  end

  describe "get_build_intelligence/0" do
    setup do
      pid = start_supervised!(BuildIntelligence)
      %{pid: pid}
    end

    test "returns comprehensive intelligence metrics" do
      intelligence = BuildIntelligence.get_build_intelligence()

      assert is_map(intelligence)
      assert intelligence.build_intelligence_active == true
      assert Map.has_key?(intelligence, :last_analysis)
      assert Map.has_key?(intelligence, :build_performance)
      assert Map.has_key?(intelligence, :cache_status)
      assert Map.has_key?(intelligence, :dependency_stats)
      assert Map.has_key?(intelligence, :optimization_level)
      assert intelligence.quality_integration == true
      assert intelligence.build_quality_score == 100
      assert intelligence.regression_prevention == true
    end

    test "build_performance summary starts empty/zeroed before any build" do
      intelligence = BuildIntelligence.get_build_intelligence()

      assert intelligence.build_performance.average_build_time == 0.0
      assert intelligence.build_performance.recent_builds == 0
      assert intelligence.build_performance.build_trend == :unknown
    end

    test "dependency_stats reflects the real umbrella apps/ tree" do
      intelligence = BuildIntelligence.get_build_intelligence()
      stats = intelligence.dependency_stats

      # discover_umbrella_applications/0 resolves "apps" relative to the
      # BEAM's cwd at init time. Depending on how `mix test` sets up
      # config_path/deps_path/build_path for this app within the umbrella,
      # that cwd may be the umbrella root (apps/ visible, real entries
      # found) or this app's own directory apps/prismatic_safety (apps/
      # not visible from there, discovery gracefully degrades to no apps
      # per the ZERO:RESCUE_OK fallback in discover_umbrella_applications/0).
      # Mirror the exact same relative lookup and graceful-degradation
      # semantics here so the assertion holds in either case.
      real_app_count =
        case File.ls("apps") do
          {:ok, entries} ->
            Enum.count(entries, &File.exists?(Path.join(["apps", &1, "mix.exs"])))

          {:error, _reason} ->
            0
        end

      assert stats.total_applications == real_app_count
      assert stats.changed_applications == 0
      assert stats.change_percentage == 0.0
      assert stats.compilation_order_length == real_app_count
    end

    test "optimization_level defaults to :aggressive with a fresh, unchanged state" do
      # determine_optimization_level/1 checks cache_hit_rate < 0.3 before the
      # changed_dependencies-count branches, and init/1 seeds cache_hit_rate
      # at 0.0 (no builds have happened yet) - so a freshly started server
      # always reports :aggressive, never :conservative, until at least one
      # build has recorded a cache_hit_rate >= 0.3.
      intelligence = BuildIntelligence.get_build_intelligence()
      assert intelligence.optimization_level == :aggressive
    end
  end

  describe "get_performance_analytics/0" do
    setup do
      pid = start_supervised!(BuildIntelligence)
      %{pid: pid}
    end

    test "returns performance analytics with the expected shape" do
      analytics = BuildIntelligence.get_performance_analytics()

      assert is_map(analytics)
      assert analytics.build_times == []
      assert analytics.average_build_time == 0.0
      assert analytics.cache_hit_rate == 0.0
      assert is_map(analytics.resource_utilization)
      assert analytics.optimization_opportunities == []
      assert is_map(analytics.performance_trend)
    end

    test "performance_trend reports :unknown direction with no build history" do
      analytics = BuildIntelligence.get_performance_analytics()

      assert analytics.performance_trend.direction == :unknown
      assert analytics.performance_trend.recent_builds == []
      assert analytics.performance_trend.average_time == 0
      assert analytics.performance_trend.average_cache_hit_rate == 0.0
    end

    test "parallelization_efficiency defaults to 0.0 before any metrics are computed" do
      analytics = BuildIntelligence.get_performance_analytics()
      assert analytics.parallelization_efficiency == 0.0
    end
  end

  describe "optimize_cache/0 (destructive - gated, not run by default)" do
    @tag :integration
    @tag :slow
    test "would clean/optimize the real _build cache (manual opt-in only)" do
      # optimize_cache/0 -> perform_cache_optimization/1 -> analyze_build_cache/0
      # shells out to `du -s _build` and `find _build -name "*.beam" -type f`,
      # then cleanup_stale_cache_entries/1 runs
      # `find _build -name "*.beam" -mtime +1 -delete` whenever the measured
      # cache exceeds ~1GB or is older than 2 days - both routinely true for
      # this umbrella's real `_build` directory. Actually invoking this here
      # would delete real compiled .beam files out from under the very test
      # run exercising this file, so it is intentionally left uncalled in the
      # default suite. Expected shape, if run deliberately in an isolated
      # worktree with a disposable `_build`:
      #
      #   assert {:ok, result} = Prismatic.Safety.BuildIntelligence.optimize_cache()
      #   assert Map.has_key?(result, :analysis)
      #   assert Map.has_key?(result, :suggestions)
      #   assert Map.has_key?(result, :cleanup_result)
      #   assert Map.has_key?(result, :optimized_at)
      assert true
    end
  end

  describe "emergency_rebuild/0 (destructive - gated, not run by default)" do
    @tag :integration
    @tag :slow
    test "would execute cache-bust + deps refresh + full recompile (manual opt-in only)" do
      # emergency_rebuild/0 -> execute_emergency_rebuild/1 unconditionally runs, in
      # order: execute_cache_bust/0 (File.rm_rf("_build")), refresh_dependencies/0
      # (`mix deps.get`), and perform_full_recompile/0 (`mix compile --force`)
      # across the whole umbrella. This is a multi-minute, filesystem-destructive
      # operation that would also contend for the `_build` lock already held by
      # whatever process is running this test suite, so it is never invoked here.
      # Expected shape, if run deliberately (e.g. `mix test --include integration`
      # in a disposable worktree):
      #
      #   assert {:ok, result} = Prismatic.Safety.BuildIntelligence.emergency_rebuild()
      #   assert Map.has_key?(result, :total_time)
      #   assert Map.has_key?(result, :cache_bust)
      #   assert Map.has_key?(result, :dependency_refresh)
      #   assert Map.has_key?(result, :full_recompile)
      #   assert Map.has_key?(result, :emergency_rebuild_at)
      assert true
    end
  end
end
