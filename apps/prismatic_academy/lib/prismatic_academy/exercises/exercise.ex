defmodule PrismaticAcademy.Exercises.Exercise do
  @moduledoc """
  Interactive exercise definition for Academy learning modules.

  Exercises are hands-on activities that connect Academy case theory
  with real platform tool execution through Labs integration.

  ## Exercise Types

  - `:osint_query` - Execute OSINT queries against real adapters
  - `:evidence_analysis` - Analyze provided evidence data sets
  - `:risk_scoring` - Calculate risk scores from multi-source data
  - `:signal_correlation` - Correlate signals across sources
  - `:compliance_check` - Run compliance framework assessments
  - `:formal_proof` - Construct proofs using Lean4 labs

  ## Validation

  Each exercise defines `validation_criteria` that are checked against
  the user's submitted answer to determine pass/fail with partial credit.
  """

  @type exercise_type ::
          :osint_query
          | :evidence_analysis
          | :risk_scoring
          | :signal_correlation
          | :compliance_check
          | :formal_proof

  @type t :: %__MODULE__{
          id: String.t(),
          case_slug: String.t(),
          title: String.t(),
          description: String.t(),
          instructions: String.t(),
          exercise_type: exercise_type(),
          difficulty: :beginner | :intermediate | :advanced,
          estimated_minutes: pos_integer(),
          order: non_neg_integer(),
          tools: [String.t()],
          initial_data: map(),
          validation_criteria: map(),
          hints: [String.t()],
          max_attempts: pos_integer(),
          points: pos_integer(),
          tags: [String.t()]
        }

  @enforce_keys [:id, :case_slug, :title, :exercise_type]
  defstruct id: "",
            case_slug: "",
            title: "",
            description: "",
            instructions: "",
            exercise_type: :evidence_analysis,
            difficulty: :intermediate,
            estimated_minutes: 10,
            order: 0,
            tools: [],
            initial_data: %{},
            validation_criteria: %{},
            hints: [],
            max_attempts: 3,
            points: 10,
            tags: []

  @doc """
  Create a new Exercise.

  ## Parameters

  - `attrs` - Map of exercise attributes (id, case_slug, title, exercise_type required)

  ## Examples

      iex> exercise = PrismaticAcademy.Exercises.Exercise.new(%{
      ...>   id: "ex-1",
      ...>   case_slug: "osint-signal-synthesis",
      ...>   title: "WHOIS Analysis",
      ...>   exercise_type: :osint_query
      ...> })
      iex> exercise.id
      "ex-1"
  """
  @spec new(map()) :: t()
  def new(attrs) when is_map(attrs) do
    %__MODULE__{
      id: Map.fetch!(attrs, :id),
      case_slug: Map.fetch!(attrs, :case_slug),
      title: Map.fetch!(attrs, :title),
      exercise_type: Map.fetch!(attrs, :exercise_type),
      description: Map.get(attrs, :description, ""),
      instructions: Map.get(attrs, :instructions, ""),
      difficulty: Map.get(attrs, :difficulty, :intermediate),
      estimated_minutes: Map.get(attrs, :estimated_minutes, 10),
      order: Map.get(attrs, :order, 0),
      tools: Map.get(attrs, :tools, []),
      initial_data: Map.get(attrs, :initial_data, %{}),
      validation_criteria: Map.get(attrs, :validation_criteria, %{}),
      hints: Map.get(attrs, :hints, []),
      max_attempts: Map.get(attrs, :max_attempts, 3),
      points: Map.get(attrs, :points, 10),
      tags: Map.get(attrs, :tags, [])
    }
  end

  @doc """
  Validate a user's submission against the exercise criteria.

  Returns `{:ok, result}` with score and feedback, or `{:error, reason}`.

  ## Parameters

  - `exercise` - The exercise definition
  - `submission` - User's answer data (map)

  ## Examples

      iex> exercise = PrismaticAcademy.Exercises.Exercise.new(%{
      ...>   id: "ex-1",
      ...>   case_slug: "test",
      ...>   title: "Test",
      ...>   exercise_type: :evidence_analysis,
      ...>   validation_criteria: %{required_fields: ["confidence", "source"]}
      ...> })
      iex> {:ok, result} = PrismaticAcademy.Exercises.Exercise.validate_submission(
      ...>   exercise,
      ...>   %{"confidence" => 0.8, "source" => "whois"}
      ...> )
      iex> result.passed
      true
  """
  @spec validate_submission(t(), map()) :: {:ok, map()} | {:error, atom()}
  def validate_submission(%__MODULE__{} = exercise, submission) when is_map(submission) do
    criteria = exercise.validation_criteria
    checks = run_validation_checks(criteria, submission)
    passed_count = Enum.count(checks, fn {_name, passed} -> passed end)
    total_count = max(length(checks), 1)
    score_ratio = passed_count / total_count
    earned_points = round(exercise.points * score_ratio)

    result = %{
      exercise_id: exercise.id,
      passed: score_ratio >= 0.7,
      score_ratio: Float.round(score_ratio, 2),
      earned_points: earned_points,
      max_points: exercise.points,
      checks: checks,
      feedback: generate_feedback(checks, exercise)
    }

    {:ok, result}
  end

  # -- Private --

  defp run_validation_checks(criteria, submission) do
    checks = []

    checks =
      case Map.get(criteria, :required_fields) do
        nil ->
          checks

        fields when is_list(fields) ->
          field_check =
            Enum.all?(fields, fn field ->
              Map.has_key?(submission, field) and submission[field] != nil
            end)

          [{"required_fields_present", field_check} | checks]
      end

    checks =
      case Map.get(criteria, :min_confidence) do
        nil ->
          checks

        min_conf when is_number(min_conf) ->
          conf = Map.get(submission, "confidence", 0)
          [{"confidence_threshold_met", is_number(conf) and conf >= min_conf} | checks]
      end

    checks =
      case Map.get(criteria, :min_sources) do
        nil ->
          checks

        min_src when is_integer(min_src) ->
          sources = Map.get(submission, "sources", [])
          sources_count = if is_list(sources), do: length(sources), else: 0
          [{"minimum_sources_provided", sources_count >= min_src} | checks]
      end

    checks =
      case Map.get(criteria, :required_conclusion) do
        nil ->
          checks

        true ->
          has_conclusion =
            Map.has_key?(submission, "conclusion") and
              is_binary(submission["conclusion"]) and
              String.length(submission["conclusion"]) >= 20

          [{"conclusion_provided", has_conclusion} | checks]
      end

    if checks == [] do
      [{"submission_received", true}]
    else
      Enum.reverse(checks)
    end
  end

  defp generate_feedback(checks, exercise) do
    failed_checks =
      checks
      |> Enum.filter(fn {_name, passed} -> not passed end)
      |> Enum.map(fn {name, _passed} -> name end)

    cond do
      failed_checks == [] ->
        "Excellent work! All criteria met for '#{exercise.title}'."

      length(failed_checks) == 1 ->
        "Almost there! Check: #{Enum.join(failed_checks, ", ")}."

      true ->
        "Review these areas: #{Enum.join(failed_checks, ", ")}."
    end
  end
end
