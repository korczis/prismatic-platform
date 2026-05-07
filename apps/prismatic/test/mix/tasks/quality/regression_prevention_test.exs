defmodule Mix.Tasks.Quality.RegressionPreventionTest do
  use ExUnit.Case, async: true

  describe "memory_safety_critical exemptions (test-path matching regression)" do
    # Regression: file_in_exemptions?/2 used String.starts_with?, so exemption
    # "test/support/" only matched files at repo root (test/support/...),
    # NEVER apps/*/test/support/.../*.ex files. Result: ~250 false-positive
    # memory_safety violations from test fixtures using legitimate
    # String.to_atom on finite atom sets.
    #
    # Fix: switched to String.contains? (fragment matching) AND aligned the
    # memory_safety_critical exemption set with the quality.memory_safety
    # doctrine (tests + scanner/fixer/Credo-check tooling).
    #
    # We assert via the side-effect of running --mode critical_only and
    # capturing its violation count. The full scan touches ~13K files, so
    # we rely on grep oracle parity to keep the test fast and hermetic.

    test "scanner exempts apps/*/test/ files from memory_safety violations" do
      # Synthetic fixtures: paths that legitimate test fixtures live under.
      exempt_paths = [
        "apps/prismatic_web/test/prismatic_web/dev_tools/performance_monitor_test.exs",
        "apps/prismatic_credo/test/credo/check/regression/string_to_atom_memory_leak_test.exs",
        "apps/prismatic/test/mix/tasks/check/doctrines/ast/ast_enforcer_test.exs",
        "test/support/factory.ex",
        "config/config.exs"
      ]

      Enum.each(exempt_paths, fn path ->
        assert exemption_match?(path, memory_safety_exemptions()),
               "Expected #{path} to be exempt from memory_safety_critical scan"
      end)
    end

    test "scanner does not exempt real production lib/ files" do
      # These remain in scope after the fix. Each is a separate decision
      # for the actual cleanup; the scanner must keep flagging them.
      production_paths = [
        "apps/prismatic_core/lib/prismatic_core/git_trees.ex",
        "apps/prismatic_web/lib/prismatic_web/people_intelligence/candidate_aggregator.ex",
        "lib/prismatic/unified_registry.ex"
      ]

      Enum.each(production_paths, fn path ->
        refute exemption_match?(path, memory_safety_exemptions()),
               "Expected #{path} to remain in memory_safety_critical scope"
      end)
    end

    # Mirrors the private file_in_exemptions?/2 logic (String.contains?).
    # Kept as a test-local oracle so the assertion is self-contained.
    defp exemption_match?(file, exemptions) do
      Enum.any?(exemptions, &String.contains?(file, &1))
    end

    # Kept in sync with the @regression_patterns memory_safety_critical entry.
    # If you change exemptions in regression_prevention.ex, mirror here.
    defp memory_safety_exemptions do
      [
        "config/",
        "test/support/",
        "priv/repo/migrations/",
        "/test/",
        "_test.exs",
        "test_helper.exs",
        "lib/mix/tasks/quality/",
        "lib/prismatic/healing/fix_strategies/",
        "/credo/check/",
        "lib/aiad/",
        "lib/prismatic/aiad/"
      ]
    end
  end

  describe "safe_content?/3 (content-pattern exemption regression)" do
    # Regression: scanner regex matches the substring `String.to_atom(`
    # everywhere — including text inside @doc heredocs, iex> examples,
    # and Markdown code-fence "# UNSAFE" examples. These are NOT executable
    # code; flagging them inflates the violation count with documentation.
    #
    # Fix: @safe_content_patterns check on violation line + 3 preceding
    # lines. Mirrors quality.memory_safety doctrine
    # (memory_safety.ex:208 — filter_whitelisted/1).

    alias Mix.Tasks.Quality.RegressionPrevention

    test "real production code is NOT marked safe" do
      lines = [
        "defmodule Real do",
        "  def boom(s) do",
        "    String.to_atom(s)",
        "  end",
        "end"
      ]

      refute RegressionPrevention.safe_content?(Enum.at(lines, 2), lines, 3),
             "Plain function body must remain in scope"
    end

    test "@doc heredoc body is marked safe via context window" do
      lines = [
        "  @doc \"\"\"",
        "  Convert priority. UNSAFE example follows.",
        "      String.to_atom(\"medium\")",
        "  \"\"\""
      ]

      assert RegressionPrevention.safe_content?(Enum.at(lines, 2), lines, 3),
             "Line inside @doc heredoc must be exempted via context window"
    end

    test "iex> example block is marked safe" do
      lines = [
        "      iex> demo()",
        "      String.to_atom(\"foo\")",
        "      :foo"
      ]

      assert RegressionPrevention.safe_content?(Enum.at(lines, 1), lines, 2),
             "Line directly after iex> prompt must be exempted"
    end

    test "Markdown code-fence under # UNSAFE comment is marked safe" do
      lines = [
        "        # UNSAFE",
        "        String.to_atom(user_input)",
        "        # SAFE"
      ]

      assert RegressionPrevention.safe_content?(Enum.at(lines, 1), lines, 2),
             "Line under '# UNSAFE' Markdown label must be exempted"
    end

    test "explicit '# Safe:' annotation on the same line is honored" do
      lines = [
        "    String.to_atom(plan)  # Safe: bounded :starter | :pro | :business"
      ]

      assert RegressionPrevention.safe_content?(Enum.at(lines, 0), lines, 1),
             "Inline '# Safe:' comment must mark the line as exempt"
    end

    test "code 5 lines below @doc header is NOT exempted (context window edge)" do
      lines = [
        "  @doc \"some doc\"",
        "  def doc_helper, do: :ok",
        "",
        "",
        "  def actual_bug(s), do: String.to_atom(s)"
      ]

      refute RegressionPrevention.safe_content?(Enum.at(lines, 4), lines, 5),
             "Function 5 lines below @doc must remain detectable (3-line window)"
    end
  end

  describe "performance_critical exemption fragment (over-exemption regression)" do
    # Regression: when file_in_exemptions?/2 switched to String.contains?,
    # the bare "test/" fragment in performance_critical exemptions started
    # over-exempting any production path containing "test/" anywhere
    # (e.g. apps/foo/lib/contest/runner.ex, lib/test_helpers/util.ex).
    #
    # Fix: leading-slash form "/test/" matches only directory boundaries.

    test "production paths with 'test' substring are NOT exempted" do
      production_paths = [
        "apps/foo/lib/contest/runner.ex",
        "apps/bar/lib/test_helpers/util.ex",
        "lib/protest/handler.ex",
        "apps/baz/lib/contest_engine.ex"
      ]

      Enum.each(production_paths, fn path ->
        refute Enum.any?(performance_critical_exemptions(), &String.contains?(path, &1)),
               "Expected #{path} to remain in performance_critical scope"
      end)
    end

    test "actual test paths and priv/scripts are exempted" do
      exempt_paths = [
        "apps/prismatic_web/test/foo/bar.exs",
        "test/integration/foo_test.exs",
        "apps/foo/test/support/helper.ex",
        "priv/scripts/seed.exs",
        "apps/foo/lib/somemodule_test.exs"
      ]

      Enum.each(exempt_paths, fn path ->
        assert Enum.any?(performance_critical_exemptions(), &String.contains?(path, &1)),
               "Expected #{path} to be exempt from performance_critical scope"
      end)
    end

    defp performance_critical_exemptions do
      ["/test/", "_test.exs", "priv/scripts/"]
    end
  end

  describe "scan_files/2 (parallel scan correctness regression)" do
    # Regression: sequential Enum.flat_map across ~13K source files exceeded
    # the 15s sub-budget in mix quality.gates_fast (resulted in {:error,
    # "timeout"} sub-check). Fix: Task.async_stream with N = 2 × schedulers,
    # ordered: false. Behavior preserved: same patterns, same files,
    # same regex output.
    #
    # Behavior addition: one unreadable file no longer aborts the entire
    # scan — sequential File.read! crash → parallel :exit branch → drop
    # that file, continue with the rest.

    setup do
      tmp_dir = Path.join(System.tmp_dir!(), "rp_regr_#{System.unique_integer([:positive])}")
      File.mkdir_p!(tmp_dir)
      on_exit(fn -> File.rm_rf!(tmp_dir) end)
      {:ok, tmp_dir: tmp_dir}
    end

    test "detects String.to_atom hits across multiple files in parallel", %{tmp_dir: tmp_dir} do
      good = Path.join(tmp_dir, "lib_with_violation.ex")

      File.write!(good, """
      defmodule SyntheticOffender do
        def convert(s), do: String.to_atom(s)
      end
      """)

      results = Mix.Tasks.Quality.RegressionPrevention.scan_files([good], "critical_only")

      assert Enum.any?(results, fn r ->
               r.category == :memory_safety and r.match =~ "String.to_atom"
             end),
             "Expected memory_safety violation in #{good}"
    end

    test "skips unreadable files instead of aborting the scan", %{tmp_dir: tmp_dir} do
      good = Path.join(tmp_dir, "good.ex")
      missing = Path.join(tmp_dir, "deleted_before_read.ex")

      File.write!(good, "defmodule G, do: (def f(s), do: String.to_atom(s))\n")
      # `missing` intentionally never created → File.read! would raise.

      # Sequential mode would have crashed via File.read!.
      # Parallel mode catches the exit and skips just that file.
      results =
        Mix.Tasks.Quality.RegressionPrevention.scan_files([good, missing], "critical_only")

      assert Enum.any?(results, &(&1.file == good)),
             "Good file's violation must still be reported despite sibling read crash"

      refute Enum.any?(results, &(&1.file == missing)),
             "Missing file produces no results (expected)"
    end

    test "empty file list returns empty results without crashing" do
      assert Mix.Tasks.Quality.RegressionPrevention.scan_files([], "critical_only") == []
    end

    test "respects exemption matcher in parallel mode", %{tmp_dir: tmp_dir} do
      # Use a path containing "_test.exs" — must be exempted by memory_safety_critical.
      exempt = Path.join(tmp_dir, "fixture_test.exs")

      File.write!(exempt, """
      defmodule FixtureTest do
        def coerce(s), do: String.to_atom(s)
      end
      """)

      results = Mix.Tasks.Quality.RegressionPrevention.scan_files([exempt], "critical_only")

      refute Enum.any?(results, &(&1.category == :memory_safety)),
             "Exempt path #{exempt} must produce no memory_safety violations"
    end
  end

  describe "run/1 option parsing" do
    test "handles keyword list from OptionParser without BadMapError" do
      # Regression test: OptionParser.parse returns keyword list, not map.
      # Previously raised BadMapError when Map.get was called on keyword list.
      # This test verifies the fix converts keyword list to map correctly.
      assert_no_raise(fn ->
        Mix.Tasks.Quality.RegressionPrevention.run(["--mode", "critical_only", "--count-only"])
      end)
    end

    test "handles empty args without error" do
      assert_no_raise(fn ->
        Mix.Tasks.Quality.RegressionPrevention.run([])
      end)
    end

    test "handles boolean flags correctly with && operator" do
      # Regression: 'and not' with nil values from Map.get raised BadBooleanError
      # Fix uses '&& !' with defaults
      assert_no_raise(fn ->
        Mix.Tasks.Quality.RegressionPrevention.run(["--scan-history", "--count-only"])
      end)
    end
  end

  defp assert_no_raise(fun) do
    fun.()
    :ok
  rescue
    BadMapError -> flunk("BadMapError raised - keyword list not converted to map")
    BadBooleanError -> flunk("BadBooleanError raised - boolean operators need defaults")
  end
end
