defmodule PrismaticCompliance.Mapping.ControlMatcher do
  @moduledoc """
  Matches evidence against framework controls to produce compliance findings.

  The ControlMatcher evaluates each requirement's controls against the available
  evidence to determine compliance status and generate findings.

  ## Matching Process

  1. For each requirement in the framework:
     a. Evaluate each control against evidence
     b. Calculate match scores
     c. Determine compliance status
     d. Generate finding with supporting evidence

  ## Status Determination

  - `:compliant` - All required controls satisfied (score >= 0.9)
  - `:partial` - Some controls satisfied (0.3 <= score < 0.9)
  - `:non_compliant` - No controls satisfied (score < 0.3)
  - `:not_assessed` - No relevant evidence found

  ## Options

  - `:partial_threshold` - Score threshold for partial compliance (default: 0.3)
  - `:compliant_threshold` - Score threshold for full compliance (default: 0.9)
  - `:include_partial` - Include partial matches in findings (default: true)

  """

  alias PrismaticCompliance.Schema.{Framework, Requirement, Control, Evidence, Finding}

  require Logger

  @default_partial_threshold 0.3
  @default_compliant_threshold 0.9

  @doc """
  Matches evidence against all controls in a framework.

  Returns findings for each requirement based on evidence matching.

  ## Options

  - `:partial_threshold` - Threshold for partial compliance (default: 0.3)
  - `:compliant_threshold` - Threshold for full compliance (default: 0.9)
  - `:include_partial` - Include partial findings (default: true)

  ## Examples

      {:ok, findings} = ControlMatcher.match(evidence, framework)

  """
  @spec match([Evidence.t()], Framework.t(), keyword()) ::
          {:ok, [Finding.t()]} | {:error, term()}
  def match(evidence, %Framework{requirements: requirements} = framework, opts \\ []) do
    Logger.debug("Matching #{length(evidence)} evidence items against #{length(requirements)} requirements")

    findings =
      requirements
      |> Enum.map(&match_requirement(&1, evidence, opts))

    Logger.debug("Generated #{length(findings)} findings for framework #{framework.id}")

    {:ok, findings}
  end

  @doc """
  Matches evidence against a single requirement.

  ## Examples

      finding = ControlMatcher.match_requirement(requirement, evidence)

  """
  @spec match_requirement(Requirement.t(), [Evidence.t()], keyword()) :: Finding.t()
  @doc """
  Executes match requirement.

iex> PrismaticCompliance.Mapping.ControlMatcher.match_requirement(match_1, "id_1", arg_1)
    result

iex> PrismaticCompliance.Mapping.ControlMatcher.match_requirement(match_2, "id_2", arg_2)
    result

iex> PrismaticCompliance.Mapping.ControlMatcher.match_requirement(match_3, "id_3", arg_3)
    result
  """
  def match_requirement(%Requirement{} = requirement, evidence, opts \\ []) do
    partial_threshold = Keyword.get(opts, :partial_threshold, @default_partial_threshold)
    compliant_threshold = Keyword.get(opts, :compliant_threshold, @default_compliant_threshold)

    # Find matching evidence for each control
    control_matches =
      requirement.controls
      |> Enum.map(fn control ->
        matching = Control.matching_evidence(control, evidence)
        score = case matching do
          [] -> 0.0
          [_ | _] -> calculate_match_score(control, matching)
        end
        {control, matching, score}
      end)

    # Calculate overall requirement score
    overall_score = calculate_requirement_score(control_matches)

    # Collect all supporting evidence
    supporting_evidence =
      control_matches
      |> Enum.flat_map(fn {_control, matches, _score} -> matches end)
      |> Enum.uniq_by(& &1.id)

    # Determine status and create finding
    create_finding(requirement, overall_score, supporting_evidence, partial_threshold, compliant_threshold)
  end

  @doc """
  Evaluates a single control against evidence.

  Returns the match score and matching evidence items.

  ## Examples

      {score, evidence} = ControlMatcher.evaluate_control(control, evidence)

  """
  @spec evaluate_control(Control.t(), [Evidence.t()]) :: {float(), [Evidence.t()]}
  @doc """
  Executes evaluate control.

iex> PrismaticCompliance.Mapping.ControlMatcher.evaluate_control(match_1, "id_1")
    result

iex> PrismaticCompliance.Mapping.ControlMatcher.evaluate_control(match_2, "id_2")
    result

iex> PrismaticCompliance.Mapping.ControlMatcher.evaluate_control(match_3, "id_3")
    result
  """
  def evaluate_control(%Control{} = control, evidence) do
    matching = Control.matching_evidence(control, evidence)

    score =
      case matching do
        [] -> 0.0
        [_ | _] -> calculate_match_score(control, matching)
      end

    {score, matching}
  end

  @doc """
  Returns detailed match information for debugging/reporting.

  ## Examples

      details = ControlMatcher.match_details(requirement, evidence)
      %{
        requirement_id: "NIS2-SEC-001",
        controls: [
          %{control_id: "C1", score: 0.95, evidence_count: 2},
          ...
        ],
        overall_score: 0.87
      }

  """
  @spec match_details(Requirement.t(), [Evidence.t()]) :: map()
  @doc """
  Executes match details.

iex> PrismaticCompliance.Mapping.ControlMatcher.match_details(match_1, "id_1")
    result

iex> PrismaticCompliance.Mapping.ControlMatcher.match_details(match_2, "id_2")
    result

iex> PrismaticCompliance.Mapping.ControlMatcher.match_details(match_3, "id_3")
    result
  """
  def match_details(%Requirement{} = requirement, evidence) do
    control_details =
      requirement.controls
      |> Enum.map(fn control ->
        {score, matching} = evaluate_control(control, evidence)

        %{
          control_id: control.id,
          control_name: control.name,
          score: Float.round(score, 2),
          evidence_count: length(matching),
          evidence_ids: Enum.map(matching, & &1.id),
          automation_level: control.automation_level
        }
      end)

    overall = calculate_requirement_score(
      Enum.map(control_details, fn d -> {nil, [], d.score} end)
    )

    %{
      requirement_id: requirement.id,
      requirement_name: requirement.name,
      category: requirement.category,
      priority: requirement.priority,
      controls: control_details,
      overall_score: Float.round(overall, 2),
      total_evidence: length(Enum.uniq_by(
        Enum.flat_map(control_details, & &1.evidence_ids),
        & &1
      ))
    }
  end

  # Private Functions

  defp calculate_match_score(%Control{weight: weight}, matching_evidence) do
    # Weight by confidence of matching evidence
    avg_confidence =
      matching_evidence
      |> Enum.map(& &1.confidence)
      |> then(fn confs ->
        case confs do
          [] -> 0.0
          [_ | _] -> Enum.sum(confs) / length(confs)
        end
      end)

    # Apply control weight and evidence confidence
    weight * avg_confidence
  end

  defp calculate_requirement_score(control_matches) do
    case control_matches do
      [] ->
        0.0

      [_ | _] ->
        total_weight =
          control_matches
          |> Enum.map(fn {control, _evidence, _score} ->
            if control, do: control.weight, else: 1.0
          end)
          |> Enum.sum()

        weighted_score =
          control_matches
          |> Enum.map(fn {control, _evidence, score} ->
            weight = if control, do: control.weight, else: 1.0
            score * weight
          end)
          |> Enum.sum()

        if total_weight > 0, do: weighted_score / total_weight, else: 0.0
    end
  end

  defp create_finding(requirement, score, evidence, partial_threshold, compliant_threshold) do
    cond do
      evidence == [] ->
        Finding.not_assessed(requirement.id,
          requirement_name: requirement.name,
          reason: "No relevant evidence found"
        )

      score >= compliant_threshold ->
        Finding.compliant(requirement.id, evidence,
          requirement_name: requirement.name,
          confidence: score,
          metadata: %{priority: requirement.priority}
        )

      score >= partial_threshold ->
        Finding.partial(requirement.id, evidence,
          requirement_name: requirement.name,
          confidence: score,
          gaps: identify_gaps(requirement, evidence),
          recommendations: generate_recommendations(requirement, evidence),
          metadata: %{priority: requirement.priority}
        )

      true ->
        Finding.non_compliant(requirement.id,
          requirement_name: requirement.name,
          confidence: 1.0 - score,
          gaps: identify_gaps(requirement, evidence),
          recommendations: generate_recommendations(requirement, evidence),
          metadata: %{priority: requirement.priority}
        )
    end
  end

  defp identify_gaps(%Requirement{controls: controls}, evidence) do
    unsatisfied =
      controls
      |> Enum.reject(&Control.satisfied_by?(&1, evidence))

    Enum.map(unsatisfied, fn control ->
      "Missing evidence for: #{control.name}"
    end)
  end

  defp generate_recommendations(%Requirement{} = requirement, evidence) do
    unsatisfied =
      requirement.controls
      |> Enum.reject(&Control.satisfied_by?(&1, evidence))

    base_recommendations =
      Enum.map(unsatisfied, fn control ->
        "Provide evidence for: #{control.name}"
      end)

    # Add priority-based recommendation
    priority_rec =
      case requirement.priority do
        :critical -> ["CRITICAL: Address #{requirement.name} immediately"]
        :high -> ["HIGH PRIORITY: Address #{requirement.name} soon"]
        _ -> []
      end

    priority_rec ++ base_recommendations
  end
end
