defmodule Mix.Tasks.Performance.CheckTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Performance.Check

  describe "routes/0" do
    test "returns a non-empty list of route tuples" do
      routes = Check.routes()
      assert is_list(routes)
      assert routes != []
    end

    test "each route has {path, budget_ms, category} shape" do
      for {path, budget_ms, category} <- Check.routes() do
        assert is_binary(path)
        assert is_integer(budget_ms)
        assert budget_ms > 0
        assert is_atom(category)
      end
    end

    test "includes health check route with tighter budget" do
      health_routes =
        Check.routes()
        |> Enum.filter(fn {path, _, _} -> String.contains?(path, "health") end)

      assert health_routes != []

      for {_path, budget_ms, _cat} <- health_routes do
        assert budget_ms <= 10
      end
    end

    test "includes the real OSINT toolbox route, not the stale bare-path ones" do
      # This test used to assert "/osint/toolbox", "/osint/toolbox/czech" and
      # "/osint/toolbox/global" were all present — encoding the exact stale-
      # path bug fixed alongside it as expected behaviour. Verified against
      # router.ex directly: only /hub/osint/toolbox is a real route (it
      # redirects to /osint/tools, a :category-param page); the /czech and
      # /global bare paths never existed anywhere in the router.
      osint_routes =
        Check.routes()
        |> Enum.filter(fn {_, _, category} -> category == :osint end)

      paths = Enum.map(osint_routes, fn {path, _, _} -> path end)
      assert "/hub/osint/toolbox" in paths
      refute "/osint/toolbox" in paths
      refute "/osint/toolbox/czech" in paths
      refute "/osint/toolbox/global" in paths
    end

    test "includes perimeter routes, excluding the two that crash on render" do
      # Was `>= 4`, matching the pre-fix route list's 4 stale bare paths
      # ("/perimeter", ".../assets", ".../compliance", ".../easm"). Verified
      # against router.ex and the LiveViews directly: /compliance and /easm
      # both crash on mount (GitLab #1910) and are deliberately excluded —
      # a crash has no timing to budget, so "more perimeter routes" is not
      # the right thing to assert here. The two that remain are real and
      # correctly pathed under /hub.
      perimeter_routes =
        Check.routes()
        |> Enum.filter(fn {_, _, category} -> category == :perimeter end)

      paths = Enum.map(perimeter_routes, fn {path, _, _} -> path end)
      assert "/perimeter" in paths
      assert "/hub/perimeter/assets" in paths
      refute "/hub/perimeter/compliance" in paths
      refute "/hub/perimeter/easm" in paths
      assert length(perimeter_routes) == 2
    end

    test "includes platform routes, excluding /hub/kernel which crashes on render" do
      # Mirrors the perimeter test above for the same reason: /hub/kernel
      # crashes on mount (KeyError :cpu_cores, GitLab #1910) and is
      # deliberately excluded. Pinned explicitly so a future edit that
      # re-adds it (e.g. "fixing" the bare /kernel path without checking
      # the crash tracker) fails this test instead of passing silently.
      platform_routes =
        Check.routes()
        |> Enum.filter(fn {_, _, category} -> category == :platform end)

      paths = Enum.map(platform_routes, fn {path, _, _} -> path end)
      assert "/hub/agents" in paths
      assert "/hub/blackboard" in paths
      assert "/mcp" in paths
      refute "/hub/kernel" in paths
      assert length(platform_routes) == 3
    end

    test "all categories are known atoms" do
      known_categories = [
        :health,
        :dashboard,
        :perimeter,
        :dd,
        :osint,
        :platform,
        :learning,
        :tools
      ]

      for {_path, _budget, category} <- Check.routes() do
        assert category in known_categories,
               "Unknown category: #{category}"
      end
    end

    test "no duplicate paths" do
      paths = Enum.map(Check.routes(), fn {path, _, _} -> path end)
      assert length(paths) == length(Enum.uniq(paths))
    end
  end

  describe "quick_routes/0 — stays fast" do
    test "carries no @hub_layout_budget_ms entry" do
      # Pins the fix for a P1 an AI review caught: the route-path
      # correction had traded a stale "/academy" 404 (fails in ~1ms) for
      # the real "/hub/academy" LiveView (renders in 3.5-8.4s), silently
      # breaking --quick's documented "fast pre-commit validation"
      # contract. Any budget above the plain server-render default in this
      # list defeats that purpose, whichever route it is attached to — so
      # this asserts the property directly rather than pinning one path.
      for {path, budget_ms, _category} <- Check.quick_routes() do
        assert budget_ms <= 100,
               "#{path} carries a #{budget_ms}ms budget — quick mode must stay fast"
      end
    end

    test "does not reference the crash-excluded or removed routes either" do
      paths = Enum.map(Check.quick_routes(), fn {path, _, _} -> path end)
      refute "/hub/kernel" in paths
      refute "/hub/perimeter/compliance" in paths
      refute "/hub/perimeter/easm" in paths
      refute "/osint/toolbox/czech" in paths
      refute "/osint/toolbox/global" in paths
    end
  end

  describe "classify_measurements/4 — crash is never a pass" do
    # A crashed dispatch unwinds in microseconds. Under the old implementation
    # that elapsed time was recorded as a render time, so the fastest-looking
    # routes in the suite were the broken ones. 42us is the shape of that bug.
    @crash_us 42
    @crash {:crashed, "** (Phoenix.Router.NoRouteError) no route found for GET /boom"}

    test "a route whose dispatch raises is NOT recorded as within_budget" do
      result = Check.classify_measurements("/boom", 100, :dashboard, [{@crash_us, @crash}])

      refute result.within_budget,
             "a crashed route was recorded as within_budget — a broken route is scoring as a pass"
    end

    test "a crashed route is labelled :crashed, not :pass" do
      result = Check.classify_measurements("/boom", 100, :dashboard, [{@crash_us, @crash}])

      assert result.status == :crashed
    end

    test "a crashed route carries no timing at all" do
      result = Check.classify_measurements("/boom", 100, :dashboard, [{@crash_us, @crash}])

      assert result.server_render_ms == nil,
             "a crashed route reported a render time; no render happened, so there is no time"

      assert result.http_status == nil
    end

    test "a crashed route surfaces the failure reason" do
      result = Check.classify_measurements("/boom", 100, :dashboard, [{@crash_us, @crash}])

      assert result.error =~ "NoRouteError"
    end

    test "a crash on any sample crashes the route, even when other samples rendered" do
      measurements = [{5_000, {:ok, 200}}, {@crash_us, @crash}, {5_000, {:ok, 200}}]
      result = Check.classify_measurements("/flaky", 100, :dashboard, measurements)

      assert result.status == :crashed
      assert result.server_render_ms == nil
    end

    test "a genuinely fast route passes" do
      result = Check.classify_measurements("/fast", 100, :dashboard, [{12_000, {:ok, 200}}])

      assert result.status == :pass
      assert result.within_budget
      assert result.server_render_ms == 12.0
      assert result.http_status == 200
    end

    test "a genuinely slow route fails" do
      result = Check.classify_measurements("/slow", 100, :dashboard, [{438_690, {:ok, 200}}])

      assert result.status == :fail
      refute result.within_budget
      assert result.server_render_ms == 438.69
    end

    test "a 404 error page is NOT recorded as a fast pass" do
      # The 404 page renders in ~1ms. Timing it scored dead routes as the
      # fastest routes in the suite — 14 of them, in the real route list.
      result = Check.classify_measurements("/gone", 100, :dashboard, [{1_100, {:ok, 404}}])

      refute result.within_budget,
             "a route returning 404 was recorded as within_budget — the gate is guarding nothing"

      assert result.status == :error_response
      assert result.server_render_ms == nil
      assert result.http_status == 404
      assert result.error =~ "404"
    end

    test "a 500 response is not a pass either" do
      result = Check.classify_measurements("/broken", 100, :dashboard, [{2_000, {:ok, 500}}])

      assert result.status == :error_response
      refute result.within_budget
      assert result.server_render_ms == nil
    end

    test "a 302 redirect is reported as not measured, not as a pass" do
      # The redirect rendered; the page under test did not. Legitimate for
      # auth-gated routes, so not a violation — but not a measurement either.
      result = Check.classify_measurements("/gated", 100, :dashboard, [{900, {:ok, 302}}])

      assert result.status == :not_measured
      refute result.within_budget
      assert result.server_render_ms == nil
      assert result.http_status == 302
    end

    test "a 201 still counts as a successful render" do
      result = Check.classify_measurements("/created", 100, :dashboard, [{5_000, {:ok, 201}}])

      assert result.status == :pass
      assert result.within_budget
    end

    test "median is used across samples, not the last sample" do
      measurements = [{10_000, {:ok, 200}}, {90_000, {:ok, 200}}, {20_000, {:ok, 200}}]
      result = Check.classify_measurements("/noisy", 100, :dashboard, measurements)

      assert result.server_render_ms == 20.0
      assert result.status == :pass
    end
  end

  describe "mutation fixture — proves the crash assertion is load-bearing" do
    # Reproduction of the pre-fix logic, verbatim in behaviour: the dispatch
    # outcome is discarded (`_result`) and the elapsed time is compared to the
    # budget regardless of whether anything rendered.
    #
    #     {time_us, _result} = measure_route(path)
    #     time_ms = time_us / 1_000
    #     %{..., server_render_ms: Float.round(time_ms, 2),
    #            within_budget: time_ms <= budget_ms}
    #
    # If the assertions above ever stop being enforced, this fixture shows
    # exactly what they were protecting against.
    defp classify_as_before_fix(path, budget_ms, category, [{time_us, _outcome} | _]) do
      time_ms = time_us / 1_000

      %{
        path: path,
        budget_ms: budget_ms,
        category: category,
        server_render_ms: Float.round(time_ms, 2),
        within_budget: time_ms <= budget_ms
      }
    end

    test "the old implementation scored a crash as a sub-millisecond pass" do
      crash = [{42, {:crashed, "** (Phoenix.Router.NoRouteError) no route found"}}]
      mutant = classify_as_before_fix("/boom", 100, :dashboard, crash)

      # This is the defect, reproduced. The mutant passes a crashed route...
      assert mutant.within_budget
      assert mutant.server_render_ms == 0.04

      # ...and the current implementation, given identical input, does not.
      # The two assertions disagreeing is what proves the regression test
      # above would fail if the fix were reverted.
      fixed = Check.classify_measurements("/boom", 100, :dashboard, crash)

      refute fixed.within_budget
      assert fixed.status == :crashed
      assert mutant.within_budget != fixed.within_budget
    end

    test "the old implementation scored a 404 as the fastest kind of pass" do
      # This is the variant that actually dominated the real suite: 14 of the
      # listed routes moved under `scope \"/hub\"` and now 404, and every one
      # of them was scoring PASS at ~1ms.
      not_found = [{1_100, {:ok, 404}}]
      mutant = classify_as_before_fix("/academy", 100, :learning, not_found)

      assert mutant.within_budget
      assert mutant.server_render_ms == 1.1

      fixed = Check.classify_measurements("/academy", 100, :learning, not_found)

      refute fixed.within_budget
      assert fixed.status == :error_response
      assert mutant.within_budget != fixed.within_budget
    end
  end

  describe "normalize_samples/1 — --samples clamp" do
    test "no :samples key defaults to 1" do
      assert Check.normalize_samples([]) == 1
    end

    test "0 clamps to 1, not the descending-range trap" do
      # `1..0` counts DOWN in Elixir (1, 0) — two elements, not zero. An
      # unclamped --samples 0 would silently take two measurements instead
      # of the "take none" a caller almost certainly meant.
      assert Check.normalize_samples(samples: 0) == 1
    end

    test "a negative value also clamps to 1" do
      assert Check.normalize_samples(samples: -3) == 1
    end

    test "a positive value passes through unchanged" do
      assert Check.normalize_samples(samples: 5) == 5
    end
  end

  describe "benchmark_routes/2 — --include-slow filtering" do
    # The excluded branch never calls measure_with_warmup/4, so this needs no
    # live endpoint: if it accidentally DID try to dispatch, the assertions
    # below on `error` and `server_render_ms` would fail rather than pass by
    # accident, because a real dispatch to this bogus path would crash, not
    # render — a different status than :not_measured entirely.
    @slow_route [{"/hub/dd/does-not-need-to-exist", 100, :dd}]

    test "a slow-category route is excluded by default and never dispatched" do
      [result] = Check.benchmark_routes(@slow_route, [])

      assert result.status == :not_measured
      assert result.server_render_ms == nil
      assert result.error =~ "excluded from default profile"
    end

    test "include_slow: false excludes it explicitly" do
      [result] = Check.benchmark_routes(@slow_route, include_slow: false)
      assert result.status == :not_measured
    end

    test "a non-slow category is never excluded regardless of include_slow" do
      fast_route = [{"/api/v1/health", 100, :health}]

      [excluded] = Check.benchmark_routes(@slow_route, include_slow: false)
      [included_health] = Check.benchmark_routes(fast_route, include_slow: false)

      assert excluded.status == :not_measured
      assert included_health.status != :not_measured
    end
  end

  describe "classify_measurements/4 — mixed-status samples" do
    test "a flickering 200/500 mix does not fold the 500's timing into a :pass" do
      # Sample 1 genuinely rendered in 5ms; sample 2 was a transient 500 that
      # returned in 1ms. Before the fix, the median was taken over ALL :ok
      # elapsed times regardless of status, so the fast-failing 500 pulled
      # the reported render time down — exactly the "a response that never
      # rendered the page under test" defect class this file exists to keep
      # out of server_render_ms.
      mixed = [{5_000, {:ok, 200}}, {1_000, {:ok, 500}}]

      result = Check.classify_measurements("/flaky-status", 100, :dashboard, mixed)

      # http_status is taken from the FIRST sample (200 here), so this must
      # classify as a :pass — but its timing must come ONLY from the sample(s)
      # that actually matched that status, not from the 500.
      assert result.status == :pass
      assert result.server_render_ms == 5.0
    end

    test "when the first sample is the transient failure, only ITS class times it" do
      mixed = [{1_000, {:ok, 500}}, {5_000, {:ok, 200}}]

      result = Check.classify_measurements("/flaky-status", 100, :dashboard, mixed)

      assert result.status == :error_response
      # error_response never reports a timing at all, matching a genuine
      # single-sample 500 — the mixed 200 must not leak into it either.
      assert result.server_render_ms == nil
    end
  end
end
