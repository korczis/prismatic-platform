defmodule Mix.Tasks.Quality.EnforceStandard do
  @moduledoc """
  Enforces Universal App Quality Standard across all umbrella apps.

  Scans every umbrella app and checks compliance against the mandatory
  quality standard. Reports violations with a detailed table and
  per-app scoring. Optionally generates missing Quality DNA files.

  ## Usage

      mix quality.enforce_standard              # Check all apps
      mix quality.enforce_standard --fix        # Auto-fix what can be fixed
      mix quality.enforce_standard --app myapp  # Check specific app
      mix quality.enforce_standard --json       # JSON output

  ## Checks Performed

  1. **Elixir version** - Must be `~> 1.19` in mix.exs
  2. **warnings_as_errors** - Must have `elixirc_options: [warnings_as_errors: true]`
  3. **Dialyzer config** - Must have `dialyzer: [plt_file: ...]`
  4. **Test coverage config** - Must have `test_coverage: [tool: ExCoveralls]`
  5. **Quality alias** - Must have `quality` in aliases
  6. **CLAUDE.md** - File must exist in app root
  7. **Quality DNA** - `.claude/quality-dna/current-state.json` must exist
  8. **Test files** - `test/` directory must have at least 1 test file

  ## Scoring

  Each check contributes points to a 60-point subtotal:

  | Check              | Points |
  |--------------------|--------|
  | Elixir version     | 5      |
  | warnings_as_errors | 10     |
  | Dialyzer config    | 10     |
  | Test coverage      | 5      |
  | Quality alias      | 5      |
  | CLAUDE.md          | 10     |
  | Quality DNA        | 5      |
  | Test files         | 10     |

  The remaining 40 points come from runtime checks (compilation,
  credo, dialyzer execution, etc.) handled by `mix quality.gates`.

  ## Fix Mode

  When `--fix` is passed, the task will:
  - Generate missing Quality DNA files with default content
  - Report what needs manual fixing (mix.exs changes, CLAUDE.md, tests)

  It will NOT modify mix.exs files. Use `mix quality.standardize_mix` for that.
  """

  use Mix.Task

  @shortdoc "Enforce quality standard across all umbrella apps"

  @checks [
    :elixir_version,
    :warnings_as_errors,
    :dialyzer_config,
    :test_coverage_config,
    :quality_alias,
    :claude_md,
    :quality_dna,
    :test_files
  ]

  @check_points %{
    elixir_version: 5,
    warnings_as_errors: 10,
    dialyzer_config: 10,
    test_coverage_config: 5,
    quality_alias: 5,
    claude_md: 10,
    quality_dna: 5,
    test_files: 10
  }

  @max_score Enum.reduce(@check_points, 0, fn {_k, v}, acc -> acc + v end)

  @type check_result :: :pass | :fail
  @type app_result :: %{
          app: String.t(),
          path: String.t(),
          checks: %{atom() => check_result()},
          score: non_neg_integer()
        }

  @impl Mix.Task
  @spec run(list(String.t())) :: :ok
  def run(args) do
    {opts, _remaining, _errors} =
      OptionParser.parse(args,
        strict: [
          fix: :boolean,
          app: :string,
          json: :boolean,
          help: :boolean
        ]
      )

    if Keyword.get(opts, :help, false) do
      Mix.shell().info(@moduledoc)
      :ok
    else
      run_enforcement(opts)
    end
  end

  @spec run_enforcement(keyword()) :: :ok
  defp run_enforcement(opts) do
    apps = find_umbrella_apps(Keyword.get(opts, :app))
    fix_mode = Keyword.get(opts, :fix, false)
    json_mode = Keyword.get(opts, :json, false)

    results =
      apps
      |> Enum.map(&check_app/1)
      |> Enum.sort_by(& &1.score)

    if fix_mode do
      apply_fixes(results)
    end

    if json_mode do
      print_json_results(results)
    else
      print_results_table(results)
      print_summary(results)
    end

    :ok
  end

  @spec find_umbrella_apps(String.t() | nil) :: list(String.t())
  defp find_umbrella_apps(nil) do
    apps_dir = Path.join(Map.get(Mix.Project.config(), :apps_path, "apps"), "")

    apps_dir
    |> Path.join("*")
    |> Path.wildcard()
    |> Enum.filter(&File.dir?/1)
    |> Enum.filter(fn path -> File.exists?(Path.join(path, "mix.exs")) end)
    |> Enum.sort()
  end

  defp find_umbrella_apps(app_name) do
    apps_dir = Map.get(Mix.Project.config(), :apps_path, "apps")
    path = Path.join(apps_dir, app_name)

    if File.dir?(path) and File.exists?(Path.join(path, "mix.exs")) do
      [path]
    else
      Mix.shell().error("App not found: #{app_name}")
      []
    end
  end

  @spec check_app(String.t()) :: app_result()
  defp check_app(app_path) do
    app_name = Path.basename(app_path)

    checks =
      @checks
      |> Enum.map(fn check ->
        result = run_single_check(check, app_path)
        {check, result}
      end)
      |> Map.new()

    score = calculate_score(checks)

    %{
      app: app_name,
      path: app_path,
      checks: checks,
      score: score
    }
  end

  @spec run_single_check(atom(), String.t()) :: check_result()
  defp run_single_check(:elixir_version, app_path), do: check_elixir_version(app_path)
  defp run_single_check(:warnings_as_errors, app_path), do: check_warnings_as_errors(app_path)
  defp run_single_check(:dialyzer_config, app_path), do: check_dialyzer_config(app_path)
  defp run_single_check(:test_coverage_config, app_path), do: check_test_coverage_config(app_path)
  defp run_single_check(:quality_alias, app_path), do: check_quality_alias(app_path)
  defp run_single_check(:claude_md, app_path), do: check_claude_md(app_path)
  defp run_single_check(:quality_dna, app_path), do: check_quality_dna(app_path)
  defp run_single_check(:test_files, app_path), do: check_test_files(app_path)

  @spec check_elixir_version(String.t()) :: check_result()
  defp check_elixir_version(app_path) do
    mix_exs = read_mix_exs(app_path)

    if mix_exs != nil and Regex.match?(~r/elixir:\s*"~>\s*1\.19"/, mix_exs) do
      :pass
    else
      :fail
    end
  end

  @spec check_warnings_as_errors(String.t()) :: check_result()
  defp check_warnings_as_errors(app_path) do
    mix_exs = read_mix_exs(app_path)

    if mix_exs != nil and
         Regex.match?(~r/elixirc_options:\s*\[.*warnings_as_errors:\s*true/, mix_exs) do
      :pass
    else
      :fail
    end
  end

  @spec check_dialyzer_config(String.t()) :: check_result()
  defp check_dialyzer_config(app_path) do
    mix_exs = read_mix_exs(app_path)

    if mix_exs != nil and Regex.match?(~r/dialyzer:\s*\[/, mix_exs) do
      :pass
    else
      :fail
    end
  end

  @spec check_test_coverage_config(String.t()) :: check_result()
  defp check_test_coverage_config(app_path) do
    mix_exs = read_mix_exs(app_path)

    if mix_exs != nil and Regex.match?(~r/test_coverage:\s*\[.*tool:\s*ExCoveralls/, mix_exs) do
      :pass
    else
      :fail
    end
  end

  @spec check_quality_alias(String.t()) :: check_result()
  defp check_quality_alias(app_path) do
    mix_exs = read_mix_exs(app_path)

    if mix_exs != nil and Regex.match?(~r/quality:/, mix_exs) do
      :pass
    else
      :fail
    end
  end

  @spec check_claude_md(String.t()) :: check_result()
  defp check_claude_md(app_path) do
    if File.exists?(Path.join(app_path, "CLAUDE.md")) do
      :pass
    else
      :fail
    end
  end

  @spec check_quality_dna(String.t()) :: check_result()
  defp check_quality_dna(app_path) do
    dna_path = Path.join([app_path, ".claude", "quality-dna", "current-state.json"])

    if File.exists?(dna_path) do
      :pass
    else
      :fail
    end
  end

  @spec check_test_files(String.t()) :: check_result()
  defp check_test_files(app_path) do
    test_dir = Path.join(app_path, "test")

    if File.dir?(test_dir) do
      test_files =
        test_dir
        |> Path.join("**/*_test.exs")
        |> Path.wildcard()

      if length(test_files) > 0 do
        :pass
      else
        :fail
      end
    else
      :fail
    end
  end

  @spec read_mix_exs(String.t()) :: String.t() | nil
  defp read_mix_exs(app_path) do
    path = Path.join(app_path, "mix.exs")

    case File.read(path) do
      {:ok, content} -> content
      {:error, _reason} -> nil
    end
  end

  @spec calculate_score(%{atom() => check_result()}) :: non_neg_integer()
  defp calculate_score(checks) do
    Enum.reduce(checks, 0, fn {check, result}, acc ->
      if result == :pass do
        acc + Map.get(@check_points, check, 0)
      else
        acc
      end
    end)
  end

  @spec apply_fixes(list(app_result())) :: :ok
  defp apply_fixes(results) do
    Mix.shell().info("\n--- Fix Mode ---\n")

    fixed_count =
      results
      |> Enum.reduce(0, fn result, acc ->
        acc + fix_app(result)
      end)

    Mix.shell().info("\nFixed #{fixed_count} issue(s).\n")
    :ok
  end

  @spec fix_app(app_result()) :: non_neg_integer()
  defp fix_app(result) do
    fixes = 0

    fixes =
      if Map.get(result.checks, :quality_dna) == :fail do
        generate_quality_dna(result.path, result.app)
        fixes + 1
      else
        fixes
      end

    if Map.get(result.checks, :claude_md) == :fail do
      Mix.shell().info("  [MANUAL] #{result.app}: Create CLAUDE.md (use app-specific template)")
    end

    if Map.get(result.checks, :test_files) == :fail do
      Mix.shell().info("  [MANUAL] #{result.app}: Add test files to test/ directory")
    end

    mix_exs_issues =
      [
        :elixir_version,
        :warnings_as_errors,
        :dialyzer_config,
        :test_coverage_config,
        :quality_alias
      ]
      |> Enum.filter(fn check -> Map.get(result.checks, check) == :fail end)

    if length(mix_exs_issues) > 0 do
      issue_names = Enum.map(mix_exs_issues, &check_label/1) |> Enum.join(", ")

      Mix.shell().info(
        "  [MANUAL] #{result.app}: Fix mix.exs issues: #{issue_names} (use mix quality.standardize_mix)"
      )
    end

    fixes
  end

  @spec generate_quality_dna(String.t(), String.t()) :: :ok
  defp generate_quality_dna(app_path, app_name) do
    dna_dir = Path.join([app_path, ".claude", "quality-dna"])
    dna_path = Path.join(dna_dir, "current-state.json")

    File.mkdir_p!(dna_dir)

    now = DateTime.utc_now() |> DateTime.to_iso8601()

    content =
      Jason.encode!(
        %{
          "last_check" => now,
          "quality_score" => 0,
          "generated_at" => now,
          "emergency_blocks_active" => false,
          "enforcement_level" => "warning",
          "check_count" => 0,
          "auto_evolution_count" => 0,
          "guardian_version" => "1.0.0",
          "app_name" => app_name,
          "platform_state" => %{
            "warning_threshold" => 98,
            "check_interval_minutes" => 5,
            "quality_floor" => 95
          }
        },
        pretty: true
      )

    File.write!(dna_path, content)
    Mix.shell().info("  [FIXED] #{app_name}: Generated .claude/quality-dna/current-state.json")
    :ok
  end

  @spec print_results_table(list(app_result())) :: :ok
  defp print_results_table(results) do
    # Column widths
    app_width = max(30, results |> Enum.map(&String.length(&1.app)) |> Enum.max(fn -> 10 end))
    col_w = 6

    header_separator = build_separator(app_width, col_w)
    header = build_header(app_width, col_w)

    Mix.shell().info("\n  Universal App Quality Standard Enforcement\n")
    Mix.shell().info(header_separator)
    Mix.shell().info(header)
    Mix.shell().info(header_separator)

    Enum.each(results, fn result ->
      row = build_row(result, app_width, col_w)
      Mix.shell().info(row)
    end)

    Mix.shell().info(header_separator)
    :ok
  end

  @spec build_separator(non_neg_integer(), non_neg_integer()) :: String.t()
  defp build_separator(app_width, col_w) do
    app_bar = String.duplicate("-", app_width + 2)
    col_bar = String.duplicate("-", col_w)
    score_bar = String.duplicate("-", 7)

    "+-#{app_bar}-+" <>
      Enum.map_join(1..8, "", fn _i -> "+#{col_bar}" end) <>
      "+#{score_bar}+"
  end

  @spec build_header(non_neg_integer(), non_neg_integer()) :: String.t()
  defp build_header(app_width, col_w) do
    labels = ["Elixir", " W.E. ", " Dial ", " Cov  ", " Qual ", " Doc  ", " DNA  ", " Test "]

    app_label = String.pad_trailing("App", app_width + 2)

    cols =
      labels
      |> Enum.map_join("", fn label -> "|#{String.pad_trailing(label, col_w)}" end)

    "| #{app_label} |#{cols}| Score |"
  end

  @spec build_row(app_result(), non_neg_integer(), non_neg_integer()) :: String.t()
  defp build_row(result, app_width, col_w) do
    app_label = String.pad_trailing(result.app, app_width + 2)

    check_order = [
      :elixir_version,
      :warnings_as_errors,
      :dialyzer_config,
      :test_coverage_config,
      :quality_alias,
      :claude_md,
      :quality_dna,
      :test_files
    ]

    cols =
      check_order
      |> Enum.map_join("", fn check ->
        icon = if Map.get(result.checks, check) == :pass, do: "  OK  ", else: " FAIL "
        "|#{String.pad_trailing(icon, col_w)}"
      end)

    score_str = String.pad_leading("#{result.score}/#{@max_score}", 5)

    "| #{app_label} |#{cols}| #{score_str} |"
  end

  @spec print_summary(list(app_result())) :: :ok
  defp print_summary(results) do
    total_apps = length(results)
    perfect_apps = Enum.count(results, fn r -> r.score == @max_score end)
    failing_apps = Enum.count(results, fn r -> r.score < @max_score end)

    avg_score =
      if total_apps > 0 do
        total = Enum.reduce(results, 0, fn r, acc -> acc + r.score end)
        Float.round(total / total_apps, 1)
      else
        0.0
      end

    per_check_pass_rates =
      @checks
      |> Enum.map(fn check ->
        pass_count = Enum.count(results, fn r -> Map.get(r.checks, check) == :pass end)
        rate = if total_apps > 0, do: Float.round(pass_count / total_apps * 100, 1), else: 0.0
        {check, pass_count, rate}
      end)

    Mix.shell().info("\n  Summary")
    Mix.shell().info("  " <> String.duplicate("=", 50))
    Mix.shell().info("  Total apps:           #{total_apps}")
    Mix.shell().info("  Perfect score (#{@max_score}/#{@max_score}): #{perfect_apps}")
    Mix.shell().info("  Needs improvement:    #{failing_apps}")
    Mix.shell().info("  Average score:        #{avg_score}/#{@max_score}")
    Mix.shell().info("")
    Mix.shell().info("  Per-Check Compliance:")

    Enum.each(per_check_pass_rates, fn {check, pass_count, rate} ->
      label = check_label(check) |> String.pad_trailing(22)
      bar_len = round(rate / 5)
      bar = String.duplicate("#", bar_len) |> String.pad_trailing(20)
      Mix.shell().info("    #{label} #{pass_count}/#{total_apps} (#{rate}%) [#{bar}]")
    end)

    Mix.shell().info("")

    # Show worst offenders
    worst =
      results
      |> Enum.filter(fn r -> r.score < @max_score end)
      |> Enum.sort_by(& &1.score)
      |> Enum.take(10)

    if length(worst) > 0 do
      Mix.shell().info("  Lowest Scoring Apps:")

      Enum.each(worst, fn r ->
        failed_checks =
          r.checks
          |> Enum.filter(fn {_k, v} -> v == :fail end)
          |> Enum.map(fn {k, _v} -> check_label(k) end)
          |> Enum.join(", ")

        Mix.shell().info("    #{r.score}/#{@max_score}  #{r.app}  (missing: #{failed_checks})")
      end)

      Mix.shell().info("")
    end

    :ok
  end

  @spec print_json_results(list(app_result())) :: :ok
  defp print_json_results(results) do
    json_data =
      results
      |> Enum.map(fn r ->
        checks =
          r.checks
          |> Enum.map(fn {k, v} -> {Atom.to_string(k), v == :pass} end)
          |> Map.new()

        %{
          "app" => r.app,
          "path" => r.path,
          "checks" => checks,
          "score" => r.score,
          "max_score" => @max_score
        }
      end)

    output = %{
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "total_apps" => length(results),
      "max_score" => @max_score,
      "results" => json_data
    }

    Mix.shell().info(Jason.encode!(output, pretty: true))
    :ok
  end

  @spec check_label(atom()) :: String.t()
  defp check_label(:elixir_version), do: "Elixir ~> 1.19"
  defp check_label(:warnings_as_errors), do: "warnings_as_errors"
  defp check_label(:dialyzer_config), do: "Dialyzer config"
  defp check_label(:test_coverage_config), do: "Test coverage"
  defp check_label(:quality_alias), do: "Quality alias"
  defp check_label(:claude_md), do: "CLAUDE.md"
  defp check_label(:quality_dna), do: "Quality DNA"
  defp check_label(:test_files), do: "Test files"
end
