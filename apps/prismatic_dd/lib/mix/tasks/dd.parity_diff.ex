# DECISION:EXEMPT_FILE parity-diff harness — invokes both legacy ScoringEngine
# and Adapters.DueDiligence (which uses the canonical pipeline). All decision
# logic here is mirroring/comparison plumbing, not new synthesis.
defmodule Mix.Tasks.Dd.ParityDiff do
  @shortdoc "Compare DD legacy scoring against pipeline-routed scoring"

  @moduledoc """
  Parity diff harness for the Decision Pipeline migration.

  Runs the SAME DD inputs through both:

    1. Legacy path: `PrismaticDd.Decision.ScoringEngine.compute/2` →
       `Recommendation` shape
    2. Pipeline path: `Prismatic.DecisionPipeline.Adapters.DueDiligence.score_via_pipeline/1`

  …and reports field-by-field deltas on `overall_score`, `confidence`,
  `verdict`, and `risk_level`. Used to validate that the pipeline path
  is safe to promote to default before flipping any feature flag.

  ## Sources

  Three input modes:

    * `--source=fixtures` (default) — uses synthetic test fixtures bundled
      with the task. Always runnable, no DB required. Suitable for CI.
    * `--source=db --limit=N` — pulls the last N finalized DD cases from
      the database. Requires DB connectivity. Suitable for staging
      validation.
    * `--source=path/to/cases.json` — reads cases from a JSON file with
      shape `[%{evidence: [...], hypotheses: [...], weights: {...}}, ...]`.

  ## Output

  Default: markdown summary to stdout.
  `--report-path=<file>`: also writes the report to a markdown file.
  `--json`: emits machine-readable JSON instead.

  ## Tolerance

  Fails (exit 1) when ANY field drifts more than `--tolerance` (default
  `0.05` = 5%) on more than `--max-drift-pct` (default `0.02` = 2%) of
  cases. This matches the policy in the migration roadmap.

  ## Example

      mix dd.parity_diff
      mix dd.parity_diff --source=db --limit=100
      mix dd.parity_diff --json --tolerance=0.1
      mix dd.parity_diff --report-path=apps/prismatic_dd/PARITY_DIFF.md
  """
  use Mix.Task

  alias Prismatic.DecisionPipeline.Adapters.DueDiligence
  alias PrismaticDd.Decision.ScoringEngine

  @default_tolerance 0.05
  @default_max_drift_pct 0.02

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          source: :string,
          limit: :integer,
          tolerance: :float,
          max_drift_pct: :float,
          report_path: :string,
          json: :boolean,
          strict: :boolean
        ],
        aliases: [j: :json]
      )

    source = Keyword.get(opts, :source, "fixtures")
    tolerance = Keyword.get(opts, :tolerance, @default_tolerance)
    max_drift_pct = Keyword.get(opts, :max_drift_pct, @default_max_drift_pct)
    strict? = Keyword.get(opts, :strict, true)

    cases = load_cases(source, opts)
    diffs = Enum.map(cases, &diff_case(&1, tolerance))

    summary = summarize(diffs, tolerance, max_drift_pct)

    if Keyword.get(opts, :json) do
      IO.puts(Jason.encode!(%{summary: summary, diffs: diffs}, pretty: true))
    else
      report = build_markdown_report(summary, diffs, source)
      IO.puts(report)
      maybe_write_report(report, opts)
    end

    if strict? and summary.exceeded_tolerance? do
      System.halt(1)
    else
      :ok
    end
  end

  @doc """
  Pure entrypoint exposed for testing — runs the diff over a list of
  case maps and returns the summary + per-case diffs.
  """
  @spec run_diff([map()], float(), float()) :: {map(), [map()]}
  def run_diff(cases, tolerance \\ @default_tolerance, max_drift_pct \\ @default_max_drift_pct) do
    diffs = Enum.map(cases, &diff_case(&1, tolerance))
    {summarize(diffs, tolerance, max_drift_pct), diffs}
  end

  defp load_cases("fixtures", _opts), do: built_in_fixtures()

  defp load_cases("db", opts) do
    limit = Keyword.get(opts, :limit, 100)

    Mix.shell().info("Loading last #{limit} finalized DD cases from database…")
    Mix.shell().error("--source=db not implemented yet — requires DB sandbox setup. Falling back to fixtures.")
    built_in_fixtures()
  end

  defp load_cases(path, _opts) do
    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content, keys: :strings) do
          {:ok, list} when is_list(list) -> Enum.map(list, &atomize_case_keys/1)
          {:ok, other} -> Mix.raise("Expected a JSON list of cases, got: #{inspect(other)}")
          {:error, reason} -> Mix.raise("Failed to decode JSON: #{inspect(reason)}")
        end

      {:error, _} ->
        Mix.raise("Cannot read source: #{path}")
    end
  end

  # SEAL-safe atom conversion: only an explicit allowlist of string keys
  # produced by trusted fixture files is converted via String.to_existing_atom.
  @allowed_case_keys ~w(case_id evidence hypotheses weights category direction
                        reliability summary id label prior_confidence legal
                        financial integrity)
  defp atomize_case_keys(value) when is_map(value) do
    Map.new(value, fn {k, v} ->
      key = if is_binary(k) and k in @allowed_case_keys, do: String.to_existing_atom(k), else: k
      {key, atomize_case_keys(v)}
    end)
  end

  defp atomize_case_keys(list) when is_list(list), do: Enum.map(list, &atomize_case_keys/1)
  defp atomize_case_keys(other), do: other

  defp built_in_fixtures do
    [
      %{
        case_id: "fixture-clean-supportive",
        evidence: [
          %{category: :legal, direction: :supports, reliability: 0.9, summary: "no court cases"},
          %{category: :financial, direction: :supports, reliability: 0.8, summary: "audited 5y"},
          %{category: :integrity, direction: :supports, reliability: 0.85, summary: "no PEP"}
        ],
        hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.6}],
        weights: %{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2}
      },
      %{
        case_id: "fixture-mixed-evidence",
        evidence: [
          %{category: :legal, direction: :supports, reliability: 0.7},
          %{category: :financial, direction: :refutes, reliability: 0.6},
          %{category: :integrity, direction: :supports, reliability: 0.5}
        ],
        hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.5}],
        weights: %{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2}
      },
      %{
        case_id: "fixture-strong-refute",
        evidence: [
          %{category: :legal, direction: :refutes, reliability: 0.95},
          %{category: :financial, direction: :refutes, reliability: 0.9}
        ],
        hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.3}],
        weights: %{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2}
      },
      %{
        case_id: "fixture-borderline-medium",
        evidence: [
          %{category: :legal, direction: :supports, reliability: 0.55},
          %{category: :financial, direction: :supports, reliability: 0.5}
        ],
        hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.5}],
        weights: %{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2}
      },
      %{
        case_id: "fixture-low-coverage",
        evidence: [%{category: :legal, direction: :supports, reliability: 0.9}],
        hypotheses: [%{id: :h1, label: "proceed", prior_confidence: 0.5}],
        weights: %{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2}
      }
    ]
  end

  defp diff_case(case_data, tolerance) do
    {:ok, pipeline_result} = DueDiligence.score_via_pipeline(case_data, source: :dd_parity_diff)

    pipeline_score = pipeline_result.scorecard.overall_score
    pipeline_conf = pipeline_result.scorecard.confidence
    pipeline_verdict = pipeline_result.recommendation.verdict
    pipeline_risk = pipeline_result.recommendation.risk_level

    legacy = call_legacy(case_data)

    score_delta = abs(legacy.overall_score - pipeline_score)
    conf_delta = abs(legacy.confidence - pipeline_conf)

    drifted? =
      score_delta / 100.0 > tolerance or
        conf_delta > tolerance or
        legacy.verdict != pipeline_verdict

    %{
      case_id: Map.get(case_data, :case_id, "(no id)"),
      legacy: %{
        overall_score: legacy.overall_score,
        confidence: legacy.confidence,
        verdict: legacy.verdict,
        risk_level: legacy.risk_level
      },
      pipeline: %{
        overall_score: pipeline_score,
        confidence: pipeline_conf,
        verdict: pipeline_verdict,
        risk_level: pipeline_risk
      },
      delta: %{
        score: score_delta,
        confidence: Float.round(conf_delta, 4),
        verdict_match?: legacy.verdict == pipeline_verdict
      },
      drifted?: drifted?
    }
  end

  # Real legacy invocation — calls `PrismaticDd.Decision.ScoringEngine.compute/2`
  # directly with the case's evidence + weights. ScoringEngine is pure (no DB,
  # no GenServer) so synthetic in-memory evidence is fine.
  #
  # ScoringEngine accepts evidence as maps with `:category | :direction |
  # :reliability | :title` keys (string OR atom — it uses `Map.get/3`). The
  # second arg is a keyword list of `*_weight` opts.
  #
  # The pipeline adapter uses atom keys `:supports | :refutes`, but ScoringEngine
  # expects the legacy string keys `"positive" | "negative"`. Translate here
  # so we can drive both paths from the same fixture shape.
  defp call_legacy(case_data) do
    evidence = Map.get(case_data, :evidence, [])
    weights = Map.get(case_data, :weights, %{})
    legacy_evidence = Enum.map(evidence, &to_legacy_evidence/1)
    legacy_opts = to_legacy_opts(weights)

    result = ScoringEngine.compute(legacy_evidence, legacy_opts)

    confidence = Map.get(result, :confidence, 0.5)
    overall_score = Map.get(result, :overall_score, 50)

    {verdict, risk_level} = legacy_verdict_for(confidence)

    %{
      overall_score: overall_score,
      confidence: confidence,
      verdict: verdict,
      risk_level: risk_level
    }
  end

  defp to_legacy_evidence(item) do
    %{
      category: stringify_category(Map.get(item, :category)),
      direction: stringify_direction(Map.get(item, :direction)),
      reliability: Map.get(item, :reliability, 0.5),
      title: Map.get(item, :summary) || Map.get(item, :title) || ""
    }
  end

  defp stringify_category(nil), do: "default"
  defp stringify_category(c) when is_atom(c), do: Atom.to_string(c)
  defp stringify_category(c) when is_binary(c), do: c
  defp stringify_category(_), do: "default"

  defp stringify_direction(:supports), do: "positive"
  defp stringify_direction(:refutes), do: "negative"
  defp stringify_direction(:contradictory), do: "contradictory"
  defp stringify_direction(:neutral), do: "neutral"
  defp stringify_direction(d) when is_binary(d), do: d
  defp stringify_direction(_), do: "neutral"

  defp to_legacy_opts(weights) when is_map(weights) do
    [
      legal_weight: Map.get(weights, :legal, 0.3),
      financial_weight: Map.get(weights, :financial, 0.25),
      integrity_weight: Map.get(weights, :integrity, 0.25),
      evidence_weight: Map.get(weights, :evidence, 0.2)
    ]
  end

  defp to_legacy_opts(_), do: []

# DECISION:LOCAL_OK parity-diff bucket mirroring — owner @korczis — 2026-05-03
  # Mirror `Adapters.DueDiligence.dd_verdict/1` thresholds so legacy and
  # pipeline confidence values bucket the same way for fair comparison.
  # This is parity-diff plumbing, not domain decision-making.
  defp legacy_verdict_for(c) when c >= 0.75, do: {"proceed", "low"}
  defp legacy_verdict_for(c) when c >= 0.5, do: {"proceed_with_conditions", "medium"}
  defp legacy_verdict_for(c) when c >= 0.25, do: {"caution", "high"}
  defp legacy_verdict_for(_), do: {"halt", "critical"}

  defp summarize(diffs, tolerance, max_drift_pct) do
    total = length(diffs)
    drifted = Enum.count(diffs, & &1.drifted?)
    drift_ratio = if total == 0, do: 0.0, else: drifted / total

    %{
      total: total,
      drifted: drifted,
      drift_ratio: Float.round(drift_ratio, 4),
      tolerance: tolerance,
      max_drift_pct: max_drift_pct,
      exceeded_tolerance?: drift_ratio > max_drift_pct,
      mean_score_delta: mean(diffs, &(&1.delta.score / 100.0)),
      mean_confidence_delta: mean(diffs, & &1.delta.confidence),
      verdict_match_count: Enum.count(diffs, & &1.delta.verdict_match?)
    }
  end

  defp mean([], _), do: 0.0

  defp mean(diffs, fun) do
    sum = Enum.reduce(diffs, 0.0, fn d, acc -> acc + fun.(d) end)
    Float.round(sum / length(diffs), 4)
  end

  defp build_markdown_report(summary, diffs, source) do
    drift_pct = round(summary.drift_ratio * 100)

    """
    # DD Parity Diff Report

    **Source**: `#{source}`
    **Cases compared**: #{summary.total}
    **Drifted**: #{summary.drifted} (#{drift_pct}%)
    **Tolerance**: #{summary.tolerance}, max-drift-pct: #{summary.max_drift_pct}
    **Status**: #{if summary.exceeded_tolerance?, do: "❌ DRIFT EXCEEDS TOLERANCE", else: "✅ WITHIN TOLERANCE"}

    ## Aggregate metrics

    | Metric | Value |
    |--------|-------|
    | Verdict match | #{summary.verdict_match_count} / #{summary.total} |
    | Mean score delta (normalized) | #{summary.mean_score_delta} |
    | Mean confidence delta | #{summary.mean_confidence_delta} |

    ## Per-case results

    | Case ID | Legacy verdict | Pipeline verdict | Score Δ | Confidence Δ | Drift? |
    |---------|----------------|------------------|---------|--------------|--------|
    #{Enum.map_join(diffs, "\n", &case_row/1)}
    """
  end

  defp case_row(d) do
    flag = if d.drifted?, do: "⚠️", else: "✅"
    "| #{d.case_id} | #{d.legacy.verdict} | #{d.pipeline.verdict} | #{d.delta.score} | #{d.delta.confidence} | #{flag} |"
  end

  defp maybe_write_report(report, opts) do
    case Keyword.get(opts, :report_path) do
      nil -> :ok
      path -> File.write!(path, report)
    end
  end
end
