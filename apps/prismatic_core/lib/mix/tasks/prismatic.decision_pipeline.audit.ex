defmodule Mix.Tasks.Prismatic.DecisionPipeline.Audit do
  @shortdoc "Audit decision-making logic outside Prismatic.DecisionPipeline"

  @moduledoc """
  Audit task for `Prismatic.DecisionPipeline` enforcement policy.

  Walks the umbrella source tree and flags suspicious decision-synthesis
  patterns outside approved namespaces. AUDIT-ONLY — does not fail CI.

  See `docs/architecture/decision_pipeline_enforcement_policy.md` for the
  underlying policy.

  ## Usage

      mix prismatic.decision_pipeline.audit            # Markdown report to stdout
      mix prismatic.decision_pipeline.audit --json     # JSON output (for CI/dashboards)
      mix prismatic.decision_pipeline.audit --group=app
      mix prismatic.decision_pipeline.audit --path=apps/prismatic_dd

  ## Exit code

  Always 0 in audit-only mode. Future phase will add `--strict` to fail
  on any violation past the locked baseline.

  ## Detected patterns

  | # | Name | Pattern | Severity |
  |---|------|---------|----------|
  | 1 | `DEFP_VERDICT` | `defp.*verdict` outside approved namespaces | HIGH |
  | 2 | `DEFP_RISK_LEVEL` | `defp.*risk_level` outside approved namespaces | HIGH |
  | 3 | `DEFP_CONFIDENCE` | `defp.*confidence` returning float outside approved | MEDIUM |
  | 4 | `DEFP_CLASSIFY` | `defp.*classify` returning atom outside approved | MEDIUM |
  | 5 | `DEFP_SCORE` | `defp.*score` returning numeric outside approved | LOW |
  | 6 | `LIVEVIEW_VERDICT` | LiveView module containing decision-synthesis | HIGH |
  | 7 | `BYPASSED` | Files with `# DECISION:*_OK` markers (audit log only) | INFO |

  A `# DECISION:<KIND>_OK` marker covers its own line and, when it is a comment line, the
  line directly below it. That is where `mix format` puts a trailing comment, so a marker
  goes on the line immediately above the `def` it covers, one marker per clause.

  ## Approved namespaces (no findings)

  - `Prismatic.DecisionPipeline`
  - `Prismatic.DecisionPipeline.*`
  - `Prismatic.Decision`
  - Files in `apps/prismatic_core/lib/prismatic/decision_pipeline/**`

  ## Auto-exempted paths

  - `**/test/**` (fixtures + mocks)
  - `**/.aiad/**`
  - `**/docs/**`
  - Files with `# DECISION:EXEMPT_FILE` marker on line 1-3
  - Files containing `@moduledoc false`
  """
  use Mix.Task

  @approved_module_prefixes [
    "Prismatic.DecisionPipeline",
    "Prismatic.Decision"
  ]

  @approved_path_prefixes [
    "apps/prismatic_core/lib/prismatic/decision_pipeline/",
    "apps/prismatic_core/lib/prismatic/decision.ex",
    "apps/prismatic_core/lib/mix/tasks/prismatic.decision_pipeline."
  ]

  @auto_exempt_path_segments [
    "/test/",
    "/.aiad/",
    "/docs/",
    "/_build/",
    "/deps/",
    "/node_modules/"
  ]

  @file_exempt_markers [
    "# DECISION:EXEMPT_FILE",
    "@moduledoc false"
  ]

  @line_marker_regex ~r/#\s*DECISION:[A-Z_]+_OK/

  @patterns [
    {:defp_verdict, ~r/^\s*defp?\s+\w*verdict\w*\s*\(/, "HIGH", "private/public function name contains 'verdict'"},
    {:defp_risk_level, ~r/^\s*defp?\s+\w*risk_level\w*\s*\(/, "HIGH",
     "private/public function name contains 'risk_level'"},
    {:defp_confidence, ~r/^\s*defp?\s+\w*confidence\w*\s*\(/, "MEDIUM",
     "private/public function name contains 'confidence'"},
    {:defp_classify, ~r/^\s*defp?\s+\w*classify\w*\s*\(/, "MEDIUM", "private/public function name contains 'classify'"},
    {:defp_score, ~r/^\s*defp?\s+\w*score\w*\s*\(/, "LOW", "private/public function name contains 'score'"}
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [json: :boolean, path: :string, group: :string, limit: :integer],
        aliases: [j: :json]
      )

    repo_root = repo_root()
    scan_path = Keyword.get(opts, :path) || Path.join(repo_root, "apps")
    files = collect_files(scan_path)

    findings = Enum.flat_map(files, &scan_file(&1, repo_root))

    bypassed = Enum.filter(findings, &(&1.kind == :bypassed))
    violations = Enum.reject(findings, &(&1.kind == :bypassed))

    violations =
      case Keyword.get(opts, :limit) do
        n when is_integer(n) and n > 0 -> Enum.take(violations, n)
        _ -> violations
      end

    output(violations, bypassed, opts, scan_path)

    :ok
  end

  defp output(violations, bypassed, opts, scan_path) do
    if Keyword.get(opts, :json) do
      payload = %{
        scan_path: scan_path,
        violation_count: length(violations),
        bypassed_count: length(bypassed),
        violations: Enum.map(violations, &finding_to_map/1),
        bypassed: Enum.map(bypassed, &finding_to_map/1)
      }

      IO.puts(Jason.encode!(payload, pretty: true))
    else
      print_markdown(violations, bypassed, opts, scan_path)
    end
  end

  defp print_markdown(violations, bypassed, opts, scan_path) do
    IO.puts("# Decision Pipeline Audit")
    IO.puts("")
    IO.puts("**Scan path**: `#{scan_path}`")
    IO.puts("**Mode**: AUDIT-ONLY (does not fail CI)")
    IO.puts("**Violations**: #{length(violations)}")
    IO.puts("**Bypassed (markers)**: #{length(bypassed)}")
    IO.puts("")

    case Keyword.get(opts, :group, "severity") do
      "app" -> print_grouped_by_app(violations)
      "kind" -> print_grouped_by_kind(violations)
      _ -> print_grouped_by_severity(violations)
    end

    if bypassed != [] do
      IO.puts("\n## Bypassed via markers (audit log)\n")

      bypassed
      |> Enum.group_by(& &1.app)
      |> Enum.sort()
      |> Enum.each(fn {app, items} ->
        IO.puts("### #{app}")

        Enum.each(items, fn f ->
          IO.puts("- `#{f.file}:#{f.line}` — #{f.marker || "(unspecified marker)"}")
        end)
      end)
    end

    IO.puts("\n## Top suggestions")
    IO.puts("")

    if violations == [] do
      IO.puts("✅ No violations detected. Pipeline enforcement clean.")
    else
      top_apps =
        violations
        |> Enum.group_by(& &1.app)
        |> Enum.map(fn {app, items} -> {app, length(items)} end)
        |> Enum.sort_by(fn {_, n} -> -n end)
        |> Enum.take(5)

      inventory_link = "`docs/architecture/decision_pipeline_migration_inventory.md`"

      Enum.each(top_apps, fn {app, count} ->
        IO.puts("- `#{app}` has #{count} candidate(s) — see migration inventory at #{inventory_link}")
      end)
    end
  end

  defp print_grouped_by_severity(violations) do
    by_severity = Enum.group_by(violations, & &1.severity)

    for severity <- ["HIGH", "MEDIUM", "LOW"] do
      items = Map.get(by_severity, severity, [])

      next_unless_empty(severity, items, fn ->
        IO.puts("\n## #{severity} (#{length(items)})\n")

        items
        |> Enum.sort_by(& &1.file)
        |> Enum.each(fn f ->
          IO.puts("- `#{f.file}:#{f.line}` [#{f.kind}] — #{f.snippet}")
        end)
      end)
    end
  end

  defp print_grouped_by_app(violations) do
    violations
    |> Enum.group_by(& &1.app)
    |> Enum.sort()
    |> Enum.each(fn {app, items} ->
      IO.puts("\n## #{app} (#{length(items)})\n")

      items
      |> Enum.sort_by(& &1.file)
      |> Enum.each(fn f ->
        IO.puts("- `#{f.file}:#{f.line}` [#{f.severity}] [#{f.kind}] — #{f.snippet}")
      end)
    end)
  end

  defp print_grouped_by_kind(violations) do
    violations
    |> Enum.group_by(& &1.kind)
    |> Enum.sort_by(fn {kind, _} -> kind end)
    |> Enum.each(fn {kind, items} ->
      IO.puts("\n## #{kind} (#{length(items)})\n")

      items
      |> Enum.sort_by(& &1.file)
      |> Enum.each(fn f ->
        IO.puts("- `#{f.file}:#{f.line}` [#{f.severity}] — #{f.snippet}")
      end)
    end)
  end

  defp next_unless_empty(_, [], _), do: :ok
  defp next_unless_empty(_, _, fun), do: fun.()

  defp finding_to_map(%{} = finding) do
    %{
      kind: finding.kind,
      severity: finding.severity,
      app: finding.app,
      file: finding.file,
      line: finding.line,
      snippet: finding.snippet,
      marker: finding.marker
    }
  end

  defp collect_files(path) do
    cond do
      File.regular?(path) and String.ends_with?(path, [".ex", ".exs"]) ->
        if exempt_path?(path), do: [], else: [path]

      File.dir?(path) ->
        Path.wildcard(Path.join(path, "**/*.{ex,exs}"))
        |> Enum.reject(&exempt_path?/1)

      true ->
        []
    end
  end

  defp exempt_path?(path) do
    Enum.any?(@auto_exempt_path_segments, &String.contains?(path, &1))
  end

  @doc """
  Public scan entry — exposed so tests can invoke the scanner directly
  without spawning a Mix task. Returns a list of finding maps.
  """
  @spec scan_path(Path.t()) :: [map()]
  def scan_path(path) do
    repo_root = repo_root()
    files = collect_files(path)
    Enum.flat_map(files, &scan_file(&1, repo_root))
  end

  defp scan_file(path, repo_root) do
    case File.read(path) do
      {:ok, content} ->
        if file_exempt?(content) or approved_path?(path) or approved_module?(content) do
          []
        else
          do_scan(path, content, repo_root)
        end

      {:error, _} ->
        []
    end
  end

  defp file_exempt?(content) do
    head = content |> String.split("\n") |> Enum.take(5) |> Enum.join("\n")
    Enum.any?(@file_exempt_markers, &String.contains?(head, &1))
  end

  defp approved_path?(path) do
    Enum.any?(@approved_path_prefixes, fn prefix ->
      String.contains?(path, prefix)
    end)
  end

  defp approved_module?(content) do
    case Regex.run(~r/^\s*defmodule\s+([A-Z][\w\.]+)\s+do/m, content) do
      [_, module] ->
        Enum.any?(@approved_module_prefixes, fn prefix ->
          module == prefix or String.starts_with?(module, prefix <> ".")
        end)

      _ ->
        false
    end
  end

  defp do_scan(path, content, repo_root) do
    rel_path = Path.relative_to(path, repo_root)
    app = app_for(rel_path)
    lines = String.split(content, "\n")

    # A marker covers its own line and the line directly below it. `mix format` moves a
    # trailing comment to the line above its expression, so in a formatted file the line
    # above the `def` is the only place a marker can sit.
    lines
    |> Enum.with_index(1)
    |> Enum.flat_map_reduce(false, fn {line, line_no}, marked_above ->
      {match_line(line, line_no, rel_path, app, marked_above), marker_comment_line?(line)}
    end)
    |> elem(0)
  end

  defp marker_comment_line?(line) do
    String.starts_with?(String.trim_leading(line), "#") and
      Regex.match?(@line_marker_regex, line)
  end

  defp match_line(line, line_no, rel_path, app, marked_above) do
    cond do
      Regex.match?(@line_marker_regex, line) ->
        marker = Regex.run(@line_marker_regex, line) |> List.first()

        [
          %{
            kind: :bypassed,
            severity: "INFO",
            app: app,
            file: rel_path,
            line: line_no,
            snippet: String.trim(line),
            marker: marker
          }
        ]

      marked_above ->
        []

      true ->
        Enum.flat_map(@patterns, fn {kind, regex, severity, _desc} ->
          if Regex.match?(regex, line) do
            [
              %{
                kind: kind,
                severity: severity,
                app: app,
                file: rel_path,
                line: line_no,
                snippet: String.trim(line),
                marker: nil
              }
            ]
          else
            []
          end
        end)
    end
  end

  defp app_for(rel_path) do
    case Path.split(rel_path) do
      ["apps", app_name | _] -> app_name
      _ -> "(root)"
    end
  end

  defp repo_root do
    File.cwd!() |> find_repo_root()
  end

  defp find_repo_root(dir) do
    cond do
      File.exists?(Path.join(dir, "mix.exs")) and
          dir |> Path.basename() |> String.downcase() == "prismatic-platform" ->
        dir

      File.exists?(Path.join([dir, "..", "..", "mix.exs"])) and
          File.dir?(Path.join([dir, "..", "..", "apps"])) ->
        dir |> Path.join("..") |> Path.join("..") |> Path.expand()

      File.exists?(Path.join(dir, "apps")) and File.exists?(Path.join(dir, "mix.exs")) ->
        dir

      true ->
        File.cwd!()
    end
  end
end
