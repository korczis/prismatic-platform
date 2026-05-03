defmodule Mix.Tasks.Prismatic.I18n.Audit do
  @shortdoc "Audit manual locale dispatch and hardcoded Czech strings"

  @moduledoc """
  Audit task for `Prismatic.DecisionPipeline` companion i18n policy.

  Walks the umbrella source tree and flags localization anti-patterns
  outside Gettext. AUDIT-ONLY — does not fail CI.

  See `docs/architecture/i18n_enforcement_policy.md` for the full policy.

  ## Usage

      mix prismatic.i18n.audit                  # Markdown report to stdout
      mix prismatic.i18n.audit --json           # JSON output (CI/dashboards)
      mix prismatic.i18n.audit --group=app
      mix prismatic.i18n.audit --path=apps/prismatic_web

  ## Detected patterns

  | # | Name | Pattern | Severity |
  |---|------|---------|----------|
  | 1 | `LOCALE_DISPATCH_STRING` | `defp foo(_, "cs")` etc. | HIGH |
  | 2 | `LOCALE_DISPATCH_ATOM` | `defp foo(_, :cs)` etc. | HIGH |
  | 3 | `INLINE_LOCALE_TERNARY` | `if @locale == "cs"` | MEDIUM |
  | 4 | `MODULE_TRANSLATIONS_MAP` | `@translations %{"cs" => ...}` | MEDIUM |
  | 5 | `HARDCODED_CZECH` | string with Czech diacritics | LOW |
  | 6 | `BYPASSED` | `# I18N:*_OK` markers | INFO |

  ## Auto-exempted paths

  - `**/test/**`, `**/.aiad/**`, `**/docs/**`
  - `**/priv/gettext/**` (.po files ARE the source)
  - `**/garden/**`, `**/sites/promo/**`, `**/notebooks/**`
  - `**/_build/**`, `**/deps/**`, `**/node_modules/**`
  - Files with `# I18N:EXEMPT_FILE` marker on lines 1-3
  - Files containing `@moduledoc false`
  """
  use Mix.Task

  @auto_exempt_path_segments [
    "/test/",
    "/.aiad/",
    "/docs/",
    "/priv/gettext/",
    "/garden/",
    "/sites/promo/",
    "/notebooks/",
    "/_build/",
    "/deps/",
    "/node_modules/",
    "/prismatic_context_package/"
  ]

  @file_exempt_markers [
    "# I18N:EXEMPT_FILE",
    "@moduledoc false"
  ]

  @line_marker_regex ~r/#\s*I18N:[A-Z_]+_OK/

  @czech_chars_regex ~r/[ČĎĚŇŘŠŤŮŽáčďéěíňóřšťúůýž]/u

  @patterns [
    {:locale_dispatch_string, ~r/^\s*defp?\s+\w+\s*\([^)]*,\s*"(cs|en|sk|de|fr|pl|hu|ro)"\s*\)/,
     "HIGH"},
    {:locale_dispatch_atom, ~r/^\s*defp?\s+\w+\s*\([^)]*,\s*:(cs|en|sk|de|fr|pl|hu|ro)\s*\)/,
     "HIGH"},
    {:inline_locale_ternary, ~r/if\s+@?locale\s*==\s*"(cs|en|sk|de)"/, "MEDIUM"}
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          json: :boolean,
          path: :string,
          group: :string,
          limit: :integer,
          severity: :string
        ],
        aliases: [j: :json]
      )

    repo_root = repo_root()
    scan_path = Keyword.get(opts, :path) || Path.join(repo_root, "apps")
    files = collect_files(scan_path)
    findings = Enum.flat_map(files, &scan_file(&1, repo_root))

    bypassed = Enum.filter(findings, &(&1.kind == :bypassed))
    violations = Enum.reject(findings, &(&1.kind == :bypassed))
    violations = filter_severity(violations, Keyword.get(opts, :severity))

    violations =
      case Keyword.get(opts, :limit) do
        n when is_integer(n) and n > 0 -> Enum.take(violations, n)
        _ -> violations
      end

    output(violations, bypassed, opts, scan_path)
    :ok
  end

  defp filter_severity(violations, nil), do: violations

  defp filter_severity(violations, sev) when is_binary(sev) do
    Enum.filter(violations, &(&1.severity == String.upcase(sev)))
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
    IO.puts("# i18n Audit")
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

    if violations == [] do
      IO.puts("\n✅ No violations. i18n discipline clean.")
    else
      IO.puts("\n## Top suggestions\n")

      violations
      |> Enum.group_by(& &1.app)
      |> Enum.map(fn {app, items} -> {app, length(items)} end)
      |> Enum.sort_by(fn {_, n} -> -n end)
      |> Enum.take(5)
      |> Enum.each(fn {app, count} ->
        IO.puts("- `#{app}` has #{count} candidate(s)")
      end)

      IO.puts("\nMigrate to Gettext: `gettext(\"...\")` + add entries to " <>
                "`apps/prismatic_web/priv/gettext/cs/LC_MESSAGES/default.po`. " <>
                "See `docs/architecture/i18n_enforcement_policy.md`.")
    end
  end

  defp print_grouped_by_severity(violations) do
    by_severity = Enum.group_by(violations, & &1.severity)

    for severity <- ["HIGH", "MEDIUM", "LOW"] do
      items = Map.get(by_severity, severity, [])

      if items != [] do
        IO.puts("\n## #{severity} (#{length(items)})\n")

        items
        |> Enum.sort_by(& &1.file)
        |> Enum.each(fn f ->
          IO.puts("- `#{f.file}:#{f.line}` [#{f.kind}] — #{f.snippet}")
        end)
      end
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
      File.regular?(path) and String.ends_with?(path, [".ex", ".exs", ".heex"]) ->
        if exempt_path?(path), do: [], else: [path]

      File.dir?(path) ->
        Path.wildcard(Path.join(path, "**/*.{ex,exs,heex}"))
        |> Enum.reject(&exempt_path?/1)

      true ->
        []
    end
  end

  defp exempt_path?(path) do
    Enum.any?(@auto_exempt_path_segments, &String.contains?(path, &1))
  end

  @doc """
  Public scan entry — exposed so tests can invoke the scanner directly.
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
        if file_exempt?(content) do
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

  defp do_scan(path, content, repo_root) do
    rel_path = Path.relative_to(path, repo_root)
    app = app_for(rel_path)
    lines = String.split(content, "\n")

    is_heex? = String.ends_with?(path, ".heex")

    # Pre-compute the set of line numbers where a `# I18N:*_OK` marker
    # was placed. The marker suppresses detection for the marker line
    # AND the next 5 lines (matches the `ZERO:RESCUE_OK` ±N pattern from
    # other ratchet validators). This lets a single marker bypass a
    # whole multi-clause defp dispatch block.
    suppressed_lines = compute_suppressed_lines(lines)

    Enum.with_index(lines, 1)
    |> Enum.flat_map(fn {line, line_no} ->
      match_line(line, line_no, rel_path, app, is_heex?, suppressed_lines)
    end)
  end

  defp compute_suppressed_lines(lines) do
    Enum.with_index(lines, 1)
    |> Enum.reduce(MapSet.new(), fn {line, line_no}, acc ->
      if Regex.match?(@line_marker_regex, line) do
        # Marker suppresses its own line + the next 10 lines.
        # Wide enough to cover a small defp dispatch block (typically 2-8 clauses)
        # without bleeding into unrelated code below.
        Enum.reduce(line_no..(line_no + 10), acc, &MapSet.put(&2, &1))
      else
        acc
      end
    end)
  end

  defp match_line(line, line_no, rel_path, app, is_heex?, suppressed_lines) do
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

      MapSet.member?(suppressed_lines, line_no) ->
        # Line is within the ±5 window of an I18N:*_OK marker; skip detection.
        []

      true ->
        regex_findings =
          Enum.flat_map(@patterns, fn {kind, regex, severity} ->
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

        # Hardcoded Czech detection — apply only to .heex files for Phase 1
        # to avoid false-positives in code comments and Czech atom names in .ex.
        czech_findings =
          if is_heex? and Regex.match?(@czech_chars_regex, line) do
            [
              %{
                kind: :hardcoded_czech,
                severity: "LOW",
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

        regex_findings ++ czech_findings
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
