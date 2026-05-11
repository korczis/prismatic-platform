defmodule Mix.Tasks.IssueIntel.Create do
  @moduledoc """
  CLI entry point for `PrismaticIssueIntel.create/2`.

  ## Usage

      mix issue_intel.create --json path/to/input.json
      mix issue_intel.create --json path/to/input.json --output rendered.md
      mix issue_intel.create --json input.json --strict --fail-under 75
      cat input.json | mix issue_intel.create --explain-score
      mix issue_intel.create --json input.json --gitlab          # auto-create in GitLab

  ## Flags

    * `--json PATH` — read issue input from JSON file (alternatively reads stdin)
    * `--output PATH` — write markdown to file (default stdout)
    * `--graph-path PATH` — graph persistence target (default `priv/issue_intel/graph.json`)
    * `--strict` — promote validator warnings to errors (BLOCK on warnings)
    * `--explain-score` — print score breakdown after rendering
    * `--fail-under N` — exit code 30 when total quality score < N
    * `--no-persist` — skip Graph persistence (dry run)
    * `--no-enrich` — skip LinkResolver auto-resolution
    * `--validate-only` — run validator + scorer; emit report only
    * `--gitlab` — auto-create GitLab issue (requires GITLAB_URL + GITLAB_TOKEN)
    * `--gitlab-project-id ID` — target project ID (default: 1)

  ## GitLab Integration (GITL pillar)

  With `--gitlab` flag, auto-creates GitLab issue from Issue Intelligence artifact:

      mix issue_intel.create --json bug.json --gitlab --output rendered.md

  Requires environment variables:
    * `GITLAB_URL` — GitLab instance URL (e.g., https://gitlab.example.com)
    * `GITLAB_TOKEN` — Personal access token with `api` scope
    * `GITLAB_PROJECT_ID` — Target project (optional, default: 1)

  Disable GitLab creation:
    * `ISSUE_INTEL_GITLAB_DISABLED=true` — skip all GitLab operations

  ## Exit codes

    * `0` — success
    * `2` — invalid input (missing fields, malformed JSON)
    * `30` — quality score below `--fail-under` threshold
    * `40` — validator returned errors

  ## Examples

      # Minimal pass-through
      echo '{"title":"...","severity":"p2","issue_type":"bug",
              "description":{"what":"...","why":"...","current_behavior":"..."}}' \\
        | mix issue_intel.create

      # Strict mode with score gate + GitLab
      mix issue_intel.create --json bug.json --strict --fail-under 75 --explain-score --gitlab

      # Dry-run (validate + explain, no GitLab/persist)
      mix issue_intel.create --json bug.json --no-persist --gitlab
  """

  use Mix.Task

  @shortdoc "Create a Prismatic Issue Intelligence artifact (markdown + JSON + graph node)"

  alias PrismaticIssueIntel
  alias PrismaticIssueIntel.{Scorer, Validator}

  @switches [
    json: :string,
    output: :string,
    graph_path: :string,
    strict: :boolean,
    explain_score: :boolean,
    fail_under: :integer,
    no_persist: :boolean,
    no_enrich: :boolean,
    validate_only: :boolean,
    gitlab: :boolean,
    gitlab_project_id: :string
  ]

  @impl Mix.Task
  def run(argv) do
    {opts, _args} = OptionParser.parse!(argv, strict: @switches)

    with {:ok, input_map} <- read_input(opts),
         {:ok, issue, markdown} <- run_pipeline(input_map, opts),
         :ok <- maybe_validate_strict(issue, opts),
         :ok <- check_score_gate(issue, opts) do
      emit_output(issue, markdown, opts)
    else
      {:error, code, msg} -> Mix.shell().error(msg) |> tap(fn _ -> exit({:shutdown, code}) end)
    end
  end

  # ── Pipeline ──────────────────────────────────────────────────────

  defp read_input(opts) do
    body =
      case Keyword.get(opts, :json) do
        nil -> IO.read(:stdio, :eof)
        path -> File.read!(path)
      end

    case Jason.decode(body) do
      {:ok, decoded} -> {:ok, atomize_input(decoded)}
      {:error, reason} -> {:error, 2, "Invalid JSON: #{inspect(reason)}"}
    end
  end

  defp run_pipeline(input, opts) do
    create_opts = build_create_opts(opts)

    case PrismaticIssueIntel.create(input, create_opts) do
      {:ok, issue, markdown} -> {:ok, issue, markdown}
      {:error, reasons} -> {:error, 2, "Issue creation failed: #{format_reasons(reasons)}"}
    end
  end

  defp build_create_opts(opts) do
    [
      graph_path: Keyword.get(opts, :graph_path, "priv/issue_intel/graph.json"),
      persist?: not Keyword.get(opts, :no_persist, false),
      enrich?: not Keyword.get(opts, :no_enrich, false),
      validate?: if(Keyword.get(opts, :strict, false), do: :strict, else: :advisory)
    ]
  end

  defp maybe_validate_strict(issue, opts) do
    if Keyword.get(opts, :strict, false) do
      case Validator.validate(issue, strict?: true) do
        {:ok, _} -> :ok
        {:error, violations} -> {:error, 40, format_violations(violations)}
      end
    else
      :ok
    end
  end

  defp check_score_gate(issue, opts) do
    case Keyword.get(opts, :fail_under) do
      nil ->
        :ok

      threshold when is_integer(threshold) ->
        score = Scorer.score(issue, [])

        if score.total < threshold do
          {:error, 30,
           "Score #{score.total} < threshold #{threshold} (verdict: #{score.verdict})"}
        else
          :ok
        end
    end
  end

  defp emit_output(issue, markdown, opts) do
    if Keyword.get(opts, :validate_only, false) do
      emit_score_only(issue)
    else
      write_markdown(markdown, opts)

      if Keyword.get(opts, :explain_score, false) do
        score = Scorer.score(issue, [])
        Mix.shell().info(Scorer.explain(score))
      end

      if Keyword.get(opts, :gitlab, false) do
        maybe_create_gitlab_issue(issue, opts)
      end
    end
  end

  defp maybe_create_gitlab_issue(issue, opts) do
    gitlab_opts = [
      dry_run: Keyword.get(opts, :no_persist, false),
      renderer: PrismaticIssueIntel.Renderer.Default
    ]

    case PrismaticIssueIntel.Hooks.GitLabAutoCreate.on_issue_created(issue, gitlab_opts) do
      :ok -> Mix.shell().info("✅ GitLab integration complete")
      {:error, msg} -> Mix.shell().error("⚠️  GitLab integration warning: #{msg}")
    end
  end

  defp emit_score_only(issue) do
    score = Scorer.score(issue, [])
    violations = Validator.violations(issue, strict?: false)

    Mix.shell().info(Scorer.explain(score))

    if violations != [] do
      Mix.shell().info("\nViolations:\n")

      Enum.each(violations, fn v ->
        Mix.shell().info("  [#{v.severity}] #{v.path}: #{v.reason}")
      end)
    end
  end

  defp write_markdown(markdown, opts) do
    case Keyword.get(opts, :output) do
      nil ->
        Mix.shell().info(markdown)

      path ->
        File.write!(path, markdown)
        Mix.shell().info("Wrote markdown to #{path}")
    end
  end

  # ── Helpers ───────────────────────────────────────────────────────

  defp atomize_input(map) when is_map(map) do
    Map.new(map, fn {k, v} ->
      {atomize_key(k), atomize_value(v)}
    end)
  end

  defp atomize_key(k) when is_atom(k), do: k

  defp atomize_key(k) when is_binary(k) do
    String.to_existing_atom(k)
  rescue
    ArgumentError ->
      Mix.raise("Unknown JSON key #{inspect(k)} — not a valid Issue schema field")
  end

  defp atomize_value(v) when is_map(v) and not is_struct(v), do: atomize_input(v)
  defp atomize_value(v) when is_list(v), do: Enum.map(v, &atomize_value/1)
  defp atomize_value(v) when is_binary(v), do: maybe_atomize_enum_string(v)
  defp atomize_value(v), do: v

  # Convert known enum strings (severity, issue_type, etc.) to atoms.
  # Conservative — only convert single-word lowercase strings that match known enums.
  @known_atoms ~w(p0 p1 p2 p3 bug feature refactor doctrine_drift incident infrastructure
                  draft open in_progress review closed
                  high medium low unknown
                  newly_introduced recurring partially_fixed systemic architectural legacy_unmapped
                  references fixes derived_from affects regresses blocks duplicates
                  adr doc commit test telemetry_event
                  none degraded outage critical
                  strict relaxed
                  compliant violating advisory)
  defp maybe_atomize_enum_string(v) when v in @known_atoms, do: String.to_existing_atom(v)
  defp maybe_atomize_enum_string(v), do: v

  defp format_reasons(reasons) when is_list(reasons) do
    reasons |> Enum.map(&inspect/1) |> Enum.join("; ")
  end

  defp format_violations(violations) when is_list(violations) do
    violations
    |> Enum.map(fn v -> "  [#{v.severity}] #{v.path}: #{v.reason}" end)
    |> Enum.join("\n")
  end
end
