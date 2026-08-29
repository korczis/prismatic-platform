defmodule Mix.Tasks.Performance.CheckTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Performance.Check

  @moduletag :unit

  # Nothing in this file dispatches a request. `classify_measurements/4` and
  # `normalize_samples/1` are pure, and `benchmark_routes/2` is only ever
  # called with a slow-category route — that branch returns before it reaches
  # `measure_route/1`, so no endpoint is touched. The task itself is never run.

  @crash {:crashed, "** (Phoenix.Router.NoRouteError) no route found for GET /boom"}

  describe "classify_measurements/4 — a crash carries no timing" do
    test "a crashed dispatch is :crashed, untimed, and out of budget" do
      # A dispatch that blows up on the way in unwinds in microseconds. Scoring
      # it by elapsed time made the most broken routes the fastest in the suite.
      result = Check.classify_measurements("/boom", 100, :dashboard, [{42, @crash}])

      assert result.status == :crashed
      assert result.server_render_ms == nil
      assert result.http_status == nil
      refute result.within_budget
      assert result.error =~ "NoRouteError"
    end

    test "one crashed sample crashes the route even when other samples rendered" do
      measurements = [{5_000, {:ok, 200}}, {42, @crash}, {5_000, {:ok, 200}}]
      result = Check.classify_measurements("/flaky", 100, :dashboard, measurements)

      assert result.status == :crashed
      assert result.server_render_ms == nil
      refute result.within_budget
    end

    test "the crashed result still carries the route's own budget and category" do
      result = Check.classify_measurements("/boom", 250, :perimeter, [{42, @crash}])

      assert result.path == "/boom"
      assert result.budget_ms == 250
      assert result.category == :perimeter
    end
  end

  describe "classify_measurements/4 — only a 2xx render is timed" do
    test "a fast 2xx render passes and reports its median in milliseconds" do
      result = Check.classify_measurements("/fast", 100, :dashboard, [{12_340, {:ok, 200}}])

      assert result.status == :pass
      assert result.within_budget
      assert result.server_render_ms == 12.34
      assert result.http_status == 200
    end

    test "a 2xx render over budget fails but keeps its timing" do
      result = Check.classify_measurements("/slow", 100, :dashboard, [{438_690, {:ok, 200}}])

      assert result.status == :fail
      refute result.within_budget
      assert result.server_render_ms == 438.69
    end

    test "a render exactly at the budget passes — the comparison is inclusive" do
      result = Check.classify_measurements("/edge", 100, :dashboard, [{100_000, {:ok, 200}}])

      assert result.status == :pass
      assert result.server_render_ms == 100.0
    end

    test "any 2xx counts as a render, not only 200" do
      created = Check.classify_measurements("/created", 100, :dashboard, [{5_000, {:ok, 201}}])
      last_2xx = Check.classify_measurements("/edge2xx", 100, :dashboard, [{5_000, {:ok, 299}}])

      assert created.status == :pass
      assert last_2xx.status == :pass
    end

    test "a 4xx is :error_response with no timing — a 404 page is not the page" do
      result = Check.classify_measurements("/gone", 100, :dashboard, [{1_100, {:ok, 404}}])

      assert result.status == :error_response
      assert result.server_render_ms == nil
      assert result.http_status == 404
      refute result.within_budget
      assert result.error =~ "404"
    end

    test "a 5xx is :error_response too" do
      result = Check.classify_measurements("/broken", 100, :dashboard, [{2_000, {:ok, 500}}])

      assert result.status == :error_response
      assert result.server_render_ms == nil
      refute result.within_budget
    end

    test "a 3xx is :not_measured — the redirect rendered, the target page did not" do
      result = Check.classify_measurements("/gated", 100, :dashboard, [{900, {:ok, 302}}])

      assert result.status == :not_measured
      assert result.server_render_ms == nil
      assert result.http_status == 302
      refute result.within_budget
    end

    test "the redirect band starts at 300, so 300 is not a render" do
      result = Check.classify_measurements("/moved", 100, :dashboard, [{900, {:ok, 300}}])

      assert result.status == :not_measured
    end
  end

  describe "classify_measurements/4 — median across samples" do
    test "an odd sample count reports the middle value, not the first or last" do
      measurements = [{10_000, {:ok, 200}}, {90_000, {:ok, 200}}, {20_000, {:ok, 200}}]
      result = Check.classify_measurements("/noisy", 100, :dashboard, measurements)

      assert result.server_render_ms == 20.0
      assert result.status == :pass
    end

    test "an even sample count averages the two middle values" do
      measurements = [{20_000, {:ok, 200}}, {10_000, {:ok, 200}}]
      result = Check.classify_measurements("/noisy-even", 100, :dashboard, measurements)

      assert result.server_render_ms == 15.0
    end

    test "a transient 500 does not pull down a passing route's reported time" do
      # Only samples matching the classified http_status are folded in. The 500
      # returned in 1ms without rendering the page under test; letting it into
      # the median would report a render time no render ever took.
      mixed = [{5_000, {:ok, 200}}, {1_000, {:ok, 500}}]
      result = Check.classify_measurements("/flaky-status", 100, :dashboard, mixed)

      assert result.status == :pass
      assert result.server_render_ms == 5.0
    end

    test "when the first sample is the failure, the good sample does not rescue it" do
      mixed = [{1_000, {:ok, 500}}, {5_000, {:ok, 200}}]
      result = Check.classify_measurements("/flaky-status", 100, :dashboard, mixed)

      assert result.status == :error_response
      assert result.server_render_ms == nil
    end
  end

  describe "result invariants every consumer depends on" do
    # output_console/4, output_json/3, save_baseline/1 and check_regression/1 all
    # read these keys off every result. A result missing one, or carrying a
    # timing it did not earn, corrupts the report and the persisted baseline.
    @expected_keys [
      :path,
      :budget_ms,
      :category,
      :status,
      :server_render_ms,
      :http_status,
      :error,
      :within_budget
    ]

    test "every outcome produces the full result shape" do
      for result <- one_of_each_outcome() do
        assert Enum.sort(Map.keys(result)) == Enum.sort(@expected_keys),
               "#{result.status} result has the wrong key set: #{inspect(Map.keys(result))}"
      end
    end

    test "within_budget is true for :pass and for nothing else" do
      for result <- one_of_each_outcome() do
        assert result.within_budget == (result.status == :pass),
               "#{result.status} reported within_budget: #{result.within_budget}"
      end
    end

    test "a timing exists only where the page under test actually rendered" do
      for result <- one_of_each_outcome() do
        timed? = result.server_render_ms != nil

        assert timed? == result.status in [:pass, :fail],
               "#{result.status} carries server_render_ms: #{inspect(result.server_render_ms)}"
      end
    end
  end

  describe "normalize_samples/1 — the --samples clamp" do
    test "no :samples option means a single measurement" do
      assert Check.normalize_samples([]) == 1
    end

    test "0 clamps to 1 instead of the descending-range trap" do
      # Unclamped, `1..0` counts DOWN in Elixir and yields two elements, so
      # --samples 0 would take MORE measurements than --samples 1.
      assert Check.normalize_samples(samples: 0) == 1
      assert Enum.count(1..Check.normalize_samples(samples: 0)) == 1
    end

    test "a negative value clamps to 1 as well" do
      assert Check.normalize_samples(samples: -3) == 1
      assert Enum.count(1..Check.normalize_samples(samples: -3)) == 1
    end

    test "a positive value is taken as given" do
      assert Check.normalize_samples(samples: 5) == 5
      assert Enum.count(1..Check.normalize_samples(samples: 5)) == 5
    end
  end

  describe "benchmark_routes/2 — the slow profile is skipped, not hidden" do
    # A :dd route is never dispatched by default, so these need no endpoint. If
    # the exclusion branch ever stopped short-circuiting, a real dispatch to
    # this nonexistent path would come back :crashed or :error_response — a
    # different status than asserted, so the test fails rather than passing by
    # accident.
    @slow_route {"/hub/dd/never-dispatched", 5_000, :dd}

    test "a slow-category route is reported as :not_measured with the reason" do
      [result] = Check.benchmark_routes([@slow_route], [])

      assert result.status == :not_measured
      assert result.server_render_ms == nil
      assert result.http_status == nil
      assert result.error =~ "excluded from default profile"
      assert result.error =~ "--include-slow"
    end

    test "include_slow: false is the same as omitting it" do
      [explicit] = Check.benchmark_routes([@slow_route], include_slow: false)

      assert explicit.status == :not_measured
    end

    test "an excluded route keeps its own path, budget and category" do
      [result] = Check.benchmark_routes([@slow_route], [])

      assert result.path == "/hub/dd/never-dispatched"
      assert result.budget_ms == 5_000
      assert result.category == :dd
    end

    test "an excluded route is not a violation but is still reported" do
      # run/1 fails the gate on exactly [:fail, :crashed, :error_response]; an
      # exclusion must stay outside that set while remaining in the result list,
      # so an unmeasured gate can never be silently dropped from the report.
      routes = [@slow_route, {"/hub/dd/also-skipped", 5_000, :dd}]
      results = Check.benchmark_routes(routes, [])

      assert Enum.map(results, & &1.path) == Enum.map(routes, fn {path, _, _} -> path end)

      for result <- results do
        refute result.status in [:fail, :crashed, :error_response]
      end
    end
  end

  describe "routes/0 and quick_routes/0 — the two lists cannot drift" do
    test "the gate actually has something to measure" do
      # An empty route list would make the performance gate pass unconditionally.
      refute Enum.empty?(Check.routes())
      refute Enum.empty?(Check.quick_routes())
    end

    test "every route is dispatchable and comparable against its budget" do
      # classify_response/5 compares time_ms <= budget_ms and output_console/4
      # calls Integer.to_string/1 on it; dispatch needs an absolute path.
      for {path, budget_ms, category} <- Check.routes() do
        assert String.starts_with?(path, "/"), "#{path} is not an absolute path"
        assert is_integer(budget_ms) and budget_ms > 0, "#{path} has budget #{inspect(budget_ms)}"
        assert is_atom(category)
      end
    end

    test "no path is listed twice" do
      # save_baseline/1 keys the baseline by path, so a duplicate silently loses
      # one entry — and a path listed twice with two hand-typed budgets is the
      # exact drift that produced the /hub/academy 8_500-vs-100 mismatch.
      paths = Enum.map(Check.routes(), fn {path, _, _} -> path end)

      assert paths -- Enum.uniq(paths) == []
    end

    test "each quick route is the same entry as in the full list" do
      full = Map.new(Check.routes(), fn {path, budget, category} -> {path, {budget, category}} end)

      for {path, budget, category} <- Check.quick_routes() do
        assert Map.fetch(full, path) == {:ok, {budget, category}},
               "#{path} in quick_routes/0 does not match routes/0: " <>
                 "#{inspect({budget, category})} vs #{inspect(Map.get(full, path))}"
      end
    end

    test "quick mode carries no raised layout budget" do
      # --quick exists for fast pre-commit validation. Any entry budgeted above
      # the ordinary server-render budget is a multi-second /hub layout render.
      for {path, budget_ms, _category} <- Check.quick_routes() do
        assert budget_ms <= 100, "#{path} carries a #{budget_ms}ms budget in quick mode"
      end
    end
  end

  describe "mutation fixture — the crash and 404 assertions are load-bearing" do
    test "the pre-fix logic scored a crashed route as a sub-millisecond pass" do
      crash = [{42, @crash}]

      mutant = classify_as_before_fix("/boom", 100, :dashboard, crash)
      fixed = Check.classify_measurements("/boom", 100, :dashboard, crash)

      assert mutant.within_budget
      assert mutant.server_render_ms == 0.04
      refute fixed.within_budget
      assert fixed.status == :crashed
    end

    test "the pre-fix logic scored a 404 as the fastest route in the suite" do
      not_found = [{1_100, {:ok, 404}}]

      mutant = classify_as_before_fix("/academy", 100, :learning, not_found)
      fixed = Check.classify_measurements("/academy", 100, :learning, not_found)

      assert mutant.within_budget
      assert mutant.server_render_ms == 1.1
      refute fixed.within_budget
      assert fixed.status == :error_response
    end
  end

  # One result per documented outcome, built through the real function so the
  # invariant tests above cannot drift from what the module actually returns.
  defp one_of_each_outcome do
    [
      Check.classify_measurements("/pass", 100, :dashboard, [{12_000, {:ok, 200}}]),
      Check.classify_measurements("/fail", 100, :dashboard, [{200_000, {:ok, 200}}]),
      Check.classify_measurements("/crash", 100, :dashboard, [{42, @crash}]),
      Check.classify_measurements("/error", 100, :dashboard, [{1_100, {:ok, 404}}]),
      Check.classify_measurements("/redirect", 100, :dashboard, [{900, {:ok, 302}}]),
      hd(Check.benchmark_routes([{"/hub/dd/excluded", 5_000, :dd}], []))
    ]
  end

  # The behaviour before the fix, reproduced: the dispatch outcome was discarded
  # and elapsed time was compared against the budget whatever had rendered.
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
end
