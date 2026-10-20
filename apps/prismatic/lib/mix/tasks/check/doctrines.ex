# TACH:EXEMPT - Enforcement infrastructure, not business logic
# DOCS:NO_DOC_OK - Mix.Task run/1 is standard OTP callback
# DOCS:NO_SPEC_OK - Mix.Task callback
defmodule Mix.Tasks.Check.Doctrines do
  # Canonical list lives in Prismatic.NCLB.Inventory.Pillars, a plain library
  # module, so runtime consumers do not depend on a Mix task being loaded. It is
  # bound before the docs because the pillar count and list in @moduledoc and
  # @shortdoc are derived from it: hand-written, they said 17 while 20 ran.
  @all_pillars Prismatic.NCLB.Inventory.Pillars.wired()

  @moduledoc """
  Canonical doctrine enforcement — single source of truth for all
  #{length(@all_pillars)} implemented pillars.

  Used by pre-commit hooks, CI pipeline, and `just validate-all-doctrines`.
  Replaces bash-based grep enforcement with AST-aware Elixir analysis.

  ## Usage

      mix check.doctrines                    # All pillars, all files
      mix check.doctrines --changed          # Only git-staged files (pre-commit)
      mix check.doctrines --pillar zero      # Single pillar
      mix check.doctrines --pillar zero,seal # Multiple pillars
      mix check.doctrines --fix              # Auto-fix where possible
      mix check.doctrines --format json      # JSON output for CI
      mix check.doctrines --pillar nllb --with-graph  # NLLB + reference-graph integrity (starts Repo, CI/full-scan only — not for pre-commit's --changed fast path)

  ## Pillars

  #{Enum.map_join(@all_pillars, ", ", &String.upcase(Atom.to_string(&1)))}

  ## Exit Codes

  - 0: All checks passed
  - 1: Violations found
  """

  use Mix.Task

  @shortdoc "Enforce all #{length(@all_pillars)} doctrine pillars (canonical source of truth)"

  alias Mix.Tasks.Check.Doctrines.{
    Deps,
    Docs,
    Helpers,
    Nmnd,
    Orch,
    Otel,
    Perf,
    Rdme,
    Seal,
    Tach,
    Zero
  }

  @doc """
  Returns the canonical list of all implemented doctrine pillars.

  This is the single source of truth for pillar names across the platform.
  Used by PlatformTruth, HealthScore, and enforcement infrastructure.

  Delegates to `Prismatic.NCLB.Inventory.Pillars.wired/0`.

  Note: pillars declared in documentation without a static enforcement module
  (3NL, CZE, BURL, CDUP, SCTX, FAST) are not in this list. They are enumerated
  by `Prismatic.NCLB.Inventory.Pillars.documented_unwired/0`.

  ## Examples

      iex> pillars = Mix.Tasks.Check.Doctrines.all_pillars()
      iex> pillars == Prismatic.NCLB.Inventory.Pillars.wired()
      true
      iex> :zero in pillars
      true
      iex> :nmsc in pillars
      true
      iex> :orch in pillars
      true
      iex> :team in pillars
      true

  """
  @spec all_pillars() :: [atom()]
  def all_pillars, do: @all_pillars

  @pillar_modules %{
    zero: Zero,
    perf: Perf,
    seal: Seal,
    deps: Deps,
    docs: Docs,
    otel: Otel,
    rdme: Rdme,
    tach: Tach,
    nmnd: Nmnd,
    nmsc: Mix.Tasks.Check.Doctrines.Nmsc,
    nwb: Mix.Tasks.Check.Doctrines.Nwb,
    fllm: Mix.Tasks.Check.Doctrines.Fllm,
    m5m: Mix.Tasks.Check.Doctrines.M5m,
    nclb: Mix.Tasks.Check.Doctrines.Nclb,
    nllb: Mix.Tasks.Check.Doctrines.Nllb,
    gitl: Mix.Tasks.Check.Doctrines.Gitl,
    know: Mix.Tasks.Check.Doctrines.Know,
    hygiene: Mix.Tasks.Check.Doctrines.Hygiene,
    orch: Orch,
    team: Mix.Tasks.Check.Doctrines.Team
  }

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          changed: :boolean,
          pillar: :string,
          fix: :boolean,
          format: :string,
          verbose: :boolean,
          with_graph: :boolean
        ],
        aliases: [c: :changed, p: :pillar, f: :fix, v: :verbose]
      )

    # No staged change is exempt from the pillars (#2055). The comment-only skip
    # that ten pillars consulted never matched a real comment edit; the only
    # changes it ever skipped were binary and mode-only ones, so it was removed
    # together with its per-run staged-diff precompute.
    # Pillars first: an unknown name fails before any file is collected.
    pillars = parse_pillars(opts)
    files = collect_files(opts)

    if opts[:verbose] do
      Mix.shell().info("Checking #{length(pillars)} pillar(s) across #{length(files)} file(s)")
    end

    results =
      pillars
      |> Enum.map(fn pillar ->
        module = Map.fetch!(@pillar_modules, pillar)
        {pillar, module.check(files, opts)}
      end)

    passed = Enum.filter(results, fn {_, r} -> r == :ok end)
    failed = Enum.reject(results, fn {_, r} -> r == :ok end)

    case opts[:format] do
      "json" -> output_json(results)
      _ -> output_text(passed, failed, opts)
    end

    if failed != [] do
      Mix.raise("Doctrine enforcement failed: #{length(failed)}/#{length(results)} pillar(s)")
    end
  end

  defp collect_files(opts) do
    if opts[:changed] do
      Helpers.staged_files()
    else
      Helpers.all_lib_files()
    end
  end

  # Unknown names used to be dropped silently. `--pillar mloc` (documented, never
  # wired) or a typo then left an empty set, and the run printed "All 0 doctrine
  # pillars passed." and exited 0 without checking anything.
  @spec parse_pillars(keyword()) :: [atom()]
  defp parse_pillars(opts) do
    case opts[:pillar] do
      nil ->
        @all_pillars

      pillar_str ->
        known = Map.new(@all_pillars, &{Atom.to_string(&1), &1})

        requested =
          pillar_str
          |> String.split(",")
          |> Enum.map(&(&1 |> String.trim() |> String.downcase()))
          |> Enum.reject(&(&1 == ""))

        case Enum.reject(requested, &Map.has_key?(known, &1)) do
          [] when requested == [] ->
            Mix.raise("--pillar names no pillar. Known pillars: #{known_list()}")

          [] ->
            requested |> Enum.map(&Map.fetch!(known, &1)) |> Enum.uniq()

          unknown ->
            Mix.raise(
              "Unknown pillar(s): #{Enum.join(unknown, ", ")}. Known pillars: #{known_list()}"
            )
        end
    end
  end

  defp known_list, do: Enum.map_join(@all_pillars, ",", &Atom.to_string/1)

  defp output_text(passed, failed, opts) do
    for {pillar, :ok} <- passed do
      if opts[:verbose], do: Mix.shell().info("  #{pillar}: PASS")
    end

    for {pillar, {:violations, violations}} <- failed do
      Mix.shell().error(
        "\n#{String.upcase(to_string(pillar))}: #{length(violations)} violation(s)"
      )

      Enum.each(violations, fn %{file: file, check: check, message: msg} ->
        Mix.shell().error("  #{file} [#{check}] #{msg}")
      end)
    end

    total_violations = Enum.sum(for {_, {:violations, v}} <- failed, do: length(v))

    if failed == [] do
      Mix.shell().info("All #{length(passed)} doctrine pillars passed.")
    else
      Mix.shell().error(
        "\n#{length(passed)} passed, #{length(failed)} failed (#{total_violations} total violations)"
      )
    end
  end

  defp output_json(results) do
    data =
      Enum.map(results, fn
        {pillar, :ok} ->
          %{pillar: pillar, status: "pass", violations: []}

        {pillar, {:violations, violations}} ->
          %{pillar: pillar, status: "fail", violations: violations}
      end)

    # Stdout: bare data list (preserves backwards compatibility for CI parsers).
    Mix.shell().info(Jason.encode!(data, pretty: true))

    # Persistence: enriched envelope with summary aggregate, suitable for
    # dashboards and historical trending via git log of the snapshot file.
    persist_audit_snapshot(data)
  end

  @spec persist_audit_snapshot([map()]) :: :ok
  defp persist_audit_snapshot(data) do
    audit_dir = Path.join([File.cwd!(), ".claude", "audit", "doctrines"])
    File.mkdir_p!(audit_dir)

    envelope = build_audit_envelope(data)
    snapshot_path = Path.join(audit_dir, "latest.json")
    File.write!(snapshot_path, Jason.encode!(envelope, pretty: true))
    :ok
  rescue
    e in File.Error ->
      require Logger
      Logger.warning("persist_audit_snapshot failed: #{Exception.message(e)}")
      :ok
  end

  @doc """
  Build an enriched audit envelope around the per-pillar `data` produced
  by `output_json/1`. Used by `persist_audit_snapshot/1` for the
  on-disk snapshot at `.claude/audit/doctrines/latest.json`.

  The envelope adds a summary aggregate (totals + per-pillar violation
  counts) and an ISO 8601 `generated_at` timestamp. Stdout output is
  unchanged — the bare `data` list — so existing CI parsers keep working.
  """
  @spec build_audit_envelope([map()]) :: map()
  def build_audit_envelope(data) do
    per_pillar_counts =
      Map.new(data, fn entry ->
        {entry.pillar, length(entry.violations)}
      end)

    total_violations = per_pillar_counts |> Map.values() |> Enum.sum()

    {passed, failed} =
      Enum.reduce(data, {0, 0}, fn
        %{status: "pass"}, {p, f} -> {p + 1, f}
        %{status: "fail"}, {p, f} -> {p, f + 1}
        _, acc -> acc
      end)

    %{
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      summary: %{
        total_pillars: passed + failed,
        passed: passed,
        failed: failed,
        total_violations: total_violations,
        per_pillar_violations: per_pillar_counts
      },
      results: data
    }
  end
end
