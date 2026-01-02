defmodule PrismaticCompliance.Engine.ControlEvaluator do
  @moduledoc """
  Core engine for evaluating compliance controls against IR/PVM data.

  The ControlEvaluator is the central component that orchestrates the evaluation
  of compliance controls using evidence matchers and produces detailed findings.

  ## Architecture

  ```
  IR/PVM Results -> Evidence Extraction -> Control Matching -> Findings
  ```

  ## Evaluation Process

  1. Extract evidence from IR/PVM investigation results
  2. For each control, apply evidence matchers
  3. Calculate match scores and confidence levels
  4. Determine compliance status (compliant/partial/non_compliant/unknown)
  5. Generate detailed findings with recommendations

  ## Usage

      {:ok, results} = ControlEvaluator.evaluate(investigation_id, :nis2)
      {:ok, results} = ControlEvaluator.evaluate_control(control, evidence)

  """

  alias PrismaticCompliance.{
    Assessment,
    Mapping.EvidenceExtractor,
    Mapping.ControlMatcher,
    Schema.Framework,
    Schema.Control,
    Schema.Evidence,
    Schema.Finding
  }

  require Logger

  @type evaluation_result :: %{
          control_id: String.t(),
          status: Finding.status(),
          score: float(),
          confidence: float(),
          evidence: [Evidence.t()],
          gaps: [String.t()],
          details: map()
        }

  @type evaluation_opts :: [
          confidence_threshold: float(),
          include_low_confidence: boolean(),
          ir_context: module()
        ]

  @doc """
  Evaluates all controls in a framework against investigation results.

  This is the main entry point for compliance evaluation. It fetches
  investigation results, extracts evidence, and evaluates all controls
  in the specified framework.

  ## Options

  - `:confidence_threshold` - Minimum confidence for evidence (default: 0.7)
  - `:include_low_confidence` - Include low confidence evidence (default: false)
  - `:ir_context` - IRContext module to use (default: from config)

  ## Examples

      {:ok, assessment} = ControlEvaluator.evaluate("inv-123", :nis2)
      {:ok, assessment} = ControlEvaluator.evaluate("inv-123", :zkb, confidence_threshold: 0.8)

  """
  @spec evaluate(String.t(), atom(), evaluation_opts()) ::
          {:ok, Assessment.t()} | {:error, term()}
  def evaluate(investigation_id, framework_id, opts \\ []) do
    ir_context = get_ir_context(opts)
    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.7)

    with {:ok, framework} <- Framework.load(framework_id),
         {:ok, ir_results} <- ir_context.fetch_investigation_results(investigation_id),
         {:ok, evidence} <-
           EvidenceExtractor.extract(ir_results,
             confidence_threshold: confidence_threshold,
             include_low_confidence: Keyword.get(opts, :include_low_confidence, false)
           ),
         {:ok, findings} <- ControlMatcher.match(evidence, framework, opts) do
      assessment =
        Assessment.new(framework, findings, evidence,
          metadata: %{
            investigation_id: investigation_id,
            evaluation_timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
            evidence_count: length(evidence),
            ir_results_count: length(ir_results)
          }
        )

      Logger.info(
        "Completed compliance evaluation for #{investigation_id} against #{framework_id}: " <>
          "#{length(findings)} findings, score: #{Assessment.compliance_score(assessment)}"
      )

      {:ok, assessment}
    end
  end

  @doc """
  Evaluates a single control against a list of evidence.

  Returns a detailed evaluation result including score, confidence,
  matching evidence, and identified gaps.

  ## Examples

      {:ok, result} = ControlEvaluator.evaluate_control(control, evidence)
      result.status
      #=> :compliant

  """
  @spec evaluate_control(Control.t(), [Evidence.t()], keyword()) ::
          {:ok, evaluation_result()} | {:error, term()}
  def evaluate_control(%Control{} = control, evidence, opts \\ []) when is_list(evidence) do
    partial_threshold = Keyword.get(opts, :partial_threshold, 0.3)
    compliant_threshold = Keyword.get(opts, :compliant_threshold, 0.9)

    # Find matching evidence
    matching_evidence = Control.matching_evidence(control, evidence)

    # Calculate scores
    {match_score, avg_confidence} = calculate_scores(control, matching_evidence)

    # Determine status
    status = determine_status(match_score, partial_threshold, compliant_threshold, matching_evidence)

    # Identify gaps
    gaps = identify_control_gaps(control, evidence, matching_evidence)

    result = %{
      control_id: control.id,
      control_name: control.name,
      status: status,
      score: Float.round(match_score, 3),
      confidence: Float.round(avg_confidence, 3),
      evidence: matching_evidence,
      evidence_count: length(matching_evidence),
      gaps: gaps,
      details: %{
        automation_level: control.automation_level,
        weight: control.weight,
        evidence_types_required: control.evidence_types,
        matchers_count: length(control.evidence_matchers)
      }
    }

    {:ok, result}
  end

  @doc """
  Evaluates multiple controls and aggregates results.

  Useful for evaluating all controls within a requirement or
  a specific category of controls.

  ## Examples

      {:ok, results} = ControlEvaluator.evaluate_controls(controls, evidence)

  """
  @spec evaluate_controls([Control.t()], [Evidence.t()], keyword()) ::
          {:ok, [evaluation_result()]} | {:error, term()}
  def evaluate_controls(controls, evidence, opts \\ []) when is_list(controls) and is_list(evidence) do
    results =
      controls
      |> Task.async_stream(
        fn control ->
          {:ok, result} = evaluate_control(control, evidence, opts)
          result
        end,
        max_concurrency: System.schedulers_online(),
        timeout: 30_000
      )
      |> Enum.map(fn {:ok, result} -> result end)

    {:ok, results}
  end

  @doc """
  Runs a quick compliance check without full assessment.

  Returns a summary map with overall compliance status and key metrics.
  Useful for dashboards and quick status checks.

  ## Examples

      {:ok, summary} = ControlEvaluator.quick_check("inv-123", :nis2)
      summary.overall_status
      #=> :partial

  """
  @spec quick_check(String.t(), atom(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes quick check.

iex> PrismaticCompliance.Engine.ControlEvaluator.quick_check("id_1", "id_1", arg_1)
    result

iex> PrismaticCompliance.Engine.ControlEvaluator.quick_check("id_2", "id_2", arg_2)
    result

iex> PrismaticCompliance.Engine.ControlEvaluator.quick_check("id_3", "id_3", arg_3)
    result
  """
  def quick_check(investigation_id, framework_id, opts \\ []) do
    with {:ok, assessment} <- evaluate(investigation_id, framework_id, opts) do
      summary = %{
        investigation_id: investigation_id,
        framework: framework_id,
        overall_status: Assessment.overall_status(assessment),
        compliance_score: Assessment.compliance_score(assessment),
        compliant_count: length(Assessment.findings_by_status(assessment, :compliant)),
        partial_count: length(Assessment.findings_by_status(assessment, :partial)),
        non_compliant_count: length(Assessment.findings_by_status(assessment, :non_compliant)),
        not_assessed_count: length(Assessment.findings_by_status(assessment, :not_assessed)),
        total_requirements: length(assessment.findings),
        gaps_count: length(Assessment.all_gaps(assessment)),
        checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, summary}
    end
  end

  # Private Functions

  defp get_ir_context(opts) do
    Keyword.get(
      opts,
      :ir_context,
      Application.get_env(
        :prismatic_compliance,
        :ir_context,
        PrismaticCompliance.Behaviours.IRContext.Default
      )
    )
  end

  defp calculate_scores(%Control{weight: _weight}, []) do
    {0.0, 0.0}
  end

  defp calculate_scores(%Control{weight: weight}, matching_evidence) do
    avg_confidence =
      matching_evidence
      |> Enum.map(& &1.confidence)
      |> then(&(Enum.sum(&1) / length(&1)))

    # Score is based on weight and average confidence of matching evidence
    match_score = weight * avg_confidence

    {match_score, avg_confidence}
  end

  defp determine_status(score, partial_threshold, compliant_threshold, evidence) do
    cond do
      evidence == [] -> :not_assessed
      score >= compliant_threshold -> :compliant
      score >= partial_threshold -> :partial
      true -> :non_compliant
    end
  end

  defp identify_control_gaps(%Control{} = control, _all_evidence, matching_evidence) do
    gaps = []

    # Check for missing evidence types
    gaps =
      case matching_evidence do
        [] -> ["No evidence found matching control requirements" | gaps]
        [_ | _] -> gaps
      end

    # Check for low confidence evidence
    low_confidence =
      matching_evidence
      |> Enum.filter(&(&1.confidence < 0.7))

    gaps =
      case {low_confidence, matching_evidence} do
        {[_ | _], [_ | _]} ->
          pct = round(length(low_confidence) / length(matching_evidence) * 100)
          ["#{pct}% of matching evidence has low confidence (<0.7)" | gaps]
        _ ->
          gaps
      end

    # Check for missing evidence types
    found_types = matching_evidence |> Enum.map(& &1.evidence_type) |> Enum.uniq()
    missing_types = control.evidence_types -- found_types

    gaps =
      case {missing_types, control.evidence_types} do
        {[_ | _], [_ | _]} ->
          types_str = Enum.join(missing_types, ", ")
          ["Missing evidence types: #{types_str}" | gaps]
        _ ->
          gaps
      end

    Enum.reverse(gaps)
  end
end
