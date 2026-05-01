# TACH:EXEMPT - Audit/reporting infrastructure, not business logic
# DOCS:NO_DOC_OK - Mix.Task run/1 is standard OTP callback
# DOCS:NO_SPEC_OK - Mix.Task callback
defmodule Mix.Tasks.Readme.Audit do
  @moduledoc """
  Reports README.md coverage across `apps/*/lib/**` and `apps/*/test/**`.

  Companion to the RDME doctrine pillar (`mix check.doctrines --pillar rdme`).
  Where the pillar's job is to fail CI on missing required READMEs, this task's
  job is to give humans a coverage map for prioritization.

  ## Usage

      mix readme.audit                       # all apps, all trees, text output
      mix readme.audit --app prismatic       # single app
      mix readme.audit --json                # machine-readable
      mix readme.audit --json > coverage.json
      mix readme.audit --tree lib            # only lib (skip test)
      mix readme.audit --max-depth 3         # cap recursion
      mix readme.audit --worst-only          # only the 10 worst apps
      mix readme.audit --persist             # write .claude/audit/readme/latest.json

  ## Exit codes

  - 0 — always (this task is reporting-only; use `--strict` to fail on gaps)
  - 1 — with `--strict`, when total coverage < `--threshold` (default 80.0)

  ## Output

  Text mode prints a coverage table by level + worst-offender list. JSON mode
  emits the full audit structure (`Prismatic.Readme.SourceHierarchy.audit_summary/0`).
  Persist mode writes the JSON envelope to `.claude/audit/readme/latest.json` for
  dashboards and historical trending.
  """

  use Mix.Task

  alias Prismatic.Readme.SourceHierarchy

  @shortdoc "Report README.md coverage across apps/*/lib and test trees"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          app: :string,
          tree: :string,
          max_depth: :integer,
          json: :boolean,
          persist: :boolean,
          strict: :boolean,
          threshold: :float,
          worst_only: :boolean
        ],
        aliases: [a: :app, t: :tree, j: :json, p: :persist, s: :strict, w: :worst_only]
      )

    audit_opts = build_audit_opts(opts)
    {:ok, summary} = SourceHierarchy.audit_apps(audit_opts)

    if opts[:persist], do: persist(summary)

    cond do
      opts[:json] -> output_json(summary)
      opts[:worst_only] -> output_worst(summary)
      true -> output_text(summary)
    end

    if opts[:strict] do
      threshold = opts[:threshold] || 80.0

      if summary.coverage_pct < threshold do
        Mix.raise(
          "README coverage #{summary.coverage_pct}% below threshold #{threshold}%. " <>
            "Run `mix readme.scaffold` to auto-generate missing READMEs."
        )
      end
    end
  end

  defp build_audit_opts(opts) do
    base = []

    base =
      case opts[:app] do
        nil -> base
        app -> Keyword.put(base, :apps, [app])
      end

    base =
      case opts[:tree] do
        nil -> Keyword.put(base, :trees, [:lib, :test])
        "lib" -> Keyword.put(base, :trees, [:lib])
        "test" -> Keyword.put(base, :trees, [:test])
        "priv" -> Keyword.put(base, :trees, [:priv])
        "config" -> Keyword.put(base, :trees, [:config])
        "all" -> Keyword.put(base, :trees, [:lib, :test, :priv, :config])
        other -> Mix.raise("--tree must be one of lib|test|priv|config|all (got: #{other})")
      end

    case opts[:max_depth] do
      nil -> base
      d -> Keyword.put(base, :max_depth, d)
    end
  end

  defp output_text(summary) do
    Mix.shell().info("\n📖 README Coverage Audit")
    Mix.shell().info(String.duplicate("━", 60))

    Mix.shell().info(
      "Apps scanned: #{summary.apps_scanned} | " <>
        "Dirs total: #{summary.dirs_total} | " <>
        "With README: #{summary.dirs_with_readme} | " <>
        "Coverage: #{summary.coverage_pct}%"
    )

    Mix.shell().info("\n## Coverage by Level\n")
    Mix.shell().info(format_table_header())

    summary.by_level
    |> Enum.each(fn row ->
      Mix.shell().info(format_table_row(row))
    end)

    Mix.shell().info("\n## Worst 10 Apps (most missing)\n")

    summary.worst_apps
    |> Enum.with_index(1)
    |> Enum.each(fn {row, i} ->
      idx = String.pad_leading(to_string(i), 2)
      app = String.pad_trailing(row.app, 32)
      Mix.shell().info("  #{idx}. #{app} missing #{row.missing}/#{row.total}")
    end)

    Mix.shell().info("\nRun: `mix readme.scaffold --app <name>` to auto-generate templates.")
    Mix.shell().info(String.duplicate("━", 60))
  end

  defp output_worst(summary) do
    summary.worst_apps
    |> Enum.each(fn row ->
      Mix.shell().info("#{row.app}\t#{row.missing}\t#{row.total}")
    end)
  end

  defp output_json(summary) do
    Mix.shell().info(Jason.encode!(summary, pretty: true))
  end

  defp format_table_header do
    "  Tree   | Level | Total | With README | Coverage\n" <>
      "  -------+-------+-------+-------------+----------"
  end

  defp format_table_row(row) do
    tree = String.pad_trailing(to_string(row.tree), 6)
    total = String.pad_leading(to_string(row.total), 5)
    with_readme = String.pad_leading(to_string(row.with_readme), 11)
    pct = format_pct(row.coverage_pct)
    "  #{tree} | L#{row.level}    | #{total} | #{with_readme} | #{pct}"
  end

  defp format_pct(pct) when pct >= 80.0, do: "✅ #{pct}%"
  defp format_pct(pct) when pct >= 50.0, do: "⚠️  #{pct}%"
  defp format_pct(pct), do: "❌ #{pct}%"

  defp persist(summary) do
    audit_dir = Path.join([File.cwd!(), ".claude", "audit", "readme"])
    File.mkdir_p!(audit_dir)
    snapshot_path = Path.join(audit_dir, "latest.json")
    File.write!(snapshot_path, Jason.encode!(summary, pretty: true))
    Mix.shell().info("📝 Persisted: #{snapshot_path}")
  end
end
