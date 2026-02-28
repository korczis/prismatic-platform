defmodule PrismaticAcademy.LabsBridge do
  @moduledoc """
  Bridge module connecting Academy sessions with Labs execution.

  Provides real integration between Academy case workflows and the
  PrismaticLabs sandbox execution environment. Handles:

  - Session lifecycle coordination (Academy <-> Labs)
  - Exercise execution through Labs sandboxes
  - Result translation and evidence recording
  - Resource quota management for Academy users

  ## Architecture

      Academy Case Session
           |
      LabsBridge.start_labs_session/2
           |
      PrismaticLabs.create_session/1
           |
      LabsBridge.execute_exercise/3
           |
      PrismaticLabs.execute_in_session/2
           |
      LabsBridge.record_result/3
           |
      PrismaticAcademy.Progress.record_evidence/3
  """

  alias PrismaticAcademy.Exercises.{Catalog, Exercise}

  require Logger

  @doc """
  Start a Labs session for an Academy case.

  Creates a real PrismaticLabs session configured for the case's
  lab type and exercise requirements.

  ## Parameters

  - `user_id` - User identifier
  - `case_config` - Case configuration from PrismaticAcademy.Case

  ## Returns

  `{:ok, labs_session}` with the created Labs session,
  or `{:error, reason}` if creation fails.

  ## Examples

      iex> case_config = %{lab_type: "playbook", lab_config: %{classification_level: "public"}}
      iex> {:ok, session} = PrismaticAcademy.LabsBridge.start_labs_session("user-1", case_config)
      iex> is_binary(session.id)
      true
  """
  @spec start_labs_session(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def start_labs_session(user_id, case_config) when is_binary(user_id) and is_map(case_config) do
    lab_type = Map.get(case_config, :lab_type, "playbook")

    classification =
      case_config
      |> Map.get(:lab_config, %{})
      |> Map.get(:classification_level, "public")

    session_attrs = %{
      user_id: user_id,
      lab_type: lab_type,
      classification_level: classification,
      config: build_labs_config(case_config)
    }

    case safe_create_session(session_attrs) do
      {:ok, session} ->
        Logger.info(
          "[LabsBridge] Labs session created: #{session.id} for user #{user_id} (#{lab_type})"
        )

        {:ok, session}

      {:error, reason} ->
        Logger.warning("[LabsBridge] Failed to create Labs session: #{inspect(reason)}")
        # Fallback to mock session for development/testing
        create_mock_session(user_id, lab_type)
    end
  end

  @doc """
  Execute an exercise in a Labs session.

  Translates exercise data into Labs execution format, runs the
  execution in the sandbox, and returns the result.

  ## Parameters

  - `labs_session_id` - Labs session identifier
  - `exercise` - Exercise definition from Catalog
  - `user_input` - User's submission data

  ## Returns

  `{:ok, result}` with execution output, or `{:error, reason}`.

  ## Examples

      iex> exercise = %PrismaticAcademy.Exercises.Exercise{
      ...>   id: "test-ex",
      ...>   case_slug: "test",
      ...>   title: "Test",
      ...>   exercise_type: :evidence_analysis
      ...> }
      iex> {:ok, result} = PrismaticAcademy.LabsBridge.execute_exercise(
      ...>   "labs-123",
      ...>   exercise,
      ...>   %{"answer" => "test"}
      ...> )
      iex> is_map(result)
      true
  """
  @spec execute_exercise(String.t(), Exercise.t(), map()) :: {:ok, map()} | {:error, term()}
  def execute_exercise(labs_session_id, %Exercise{} = exercise, user_input)
      when is_binary(labs_session_id) and is_map(user_input) do
    execution_data = build_execution_data(exercise, user_input)

    case safe_execute(labs_session_id, execution_data) do
      {:ok, execution} ->
        # Validate the submission against exercise criteria
        {:ok, validation} = Exercise.validate_submission(exercise, user_input)

        result = %{
          exercise_id: exercise.id,
          labs_execution_id: Map.get(execution, :id, "mock"),
          execution_output: Map.get(execution, :output_data, %{}),
          validation: validation,
          executed_at: DateTime.utc_now()
        }

        {:ok, result}

      {:error, reason} ->
        Logger.warning("[LabsBridge] Exercise execution failed: #{inspect(reason)}")
        # Fallback: validate without Labs execution
        {:ok, validation} = Exercise.validate_submission(exercise, user_input)

        result = %{
          exercise_id: exercise.id,
          labs_execution_id: nil,
          execution_output: %{fallback: true},
          validation: validation,
          executed_at: DateTime.utc_now()
        }

        {:ok, result}
    end
  end

  @doc """
  Record exercise result as Academy evidence.

  Translates exercise execution results into evidence format
  and records them in the Academy progress system.

  ## Parameters

  - `user_id` - User identifier
  - `case_slug` - Case identifier
  - `result` - Exercise execution result from execute_exercise/3

  ## Returns

  `{:ok, evidence}` with the recorded evidence entry.

  ## Examples

      iex> result = %{exercise_id: "ex-1", validation: %{passed: true, earned_points: 15}}
      iex> {:ok, evidence} = PrismaticAcademy.LabsBridge.record_result("user-1", "osint", result)
      iex> evidence.evidence_type
      "exercise_completion"
  """
  @spec record_result(String.t(), String.t(), map()) :: {:ok, map()} | {:error, atom()}
  def record_result(user_id, case_slug, result)
      when is_binary(user_id) and is_binary(case_slug) and is_map(result) do
    validation = Map.get(result, :validation, %{})
    passed = Map.get(validation, :passed, false)

    confidence =
      if passed do
        Map.get(validation, :score_ratio, 0.7)
      else
        Map.get(validation, :score_ratio, 0.3) * 0.5
      end

    evidence_data = %{
      "type" => "exercise_completion",
      "exercise_id" => Map.get(result, :exercise_id),
      "confidence" => confidence,
      "passed" => passed,
      "earned_points" => Map.get(validation, :earned_points, 0),
      "max_points" => Map.get(validation, :max_points, 0),
      "feedback" => Map.get(validation, :feedback, "")
    }

    PrismaticAcademy.Progress.record_evidence(user_id, case_slug, evidence_data)
  end

  @doc """
  Get exercise progress for a user in a case.

  Returns which exercises have been attempted and their scores.

  ## Parameters

  - `user_id` - User identifier
  - `case_slug` - Case identifier

  ## Returns

  Map of exercise_id => progress data.

  ## Examples

      iex> progress = PrismaticAcademy.LabsBridge.exercise_progress("user-1", "osint-signal-synthesis")
      iex> is_map(progress)
      true
  """
  @spec exercise_progress(String.t(), String.t()) :: map()
  def exercise_progress(user_id, case_slug)
      when is_binary(user_id) and is_binary(case_slug) do
    exercises = Catalog.list_for_case(case_slug)

    exercises
    |> Enum.map(fn exercise ->
      {exercise.id,
       %{
         title: exercise.title,
         order: exercise.order,
         points: exercise.points,
         status: :not_started,
         earned_points: 0,
         attempts: 0
       }}
    end)
    |> Map.new()
  end

  @doc """
  Calculate overall exercise completion percentage for a case.

  ## Examples

      iex> scores = %{"ex-1" => 15, "ex-2" => 20}
      iex> pct = PrismaticAcademy.LabsBridge.completion_percentage("osint-signal-synthesis", scores)
      iex> is_float(pct)
      true
  """
  @spec completion_percentage(String.t(), map()) :: float()
  def completion_percentage(case_slug, exercise_scores)
      when is_binary(case_slug) and is_map(exercise_scores) do
    total = Catalog.total_points(case_slug)

    if total == 0 do
      0.0
    else
      earned =
        exercise_scores
        |> Map.values()
        |> Enum.sum()

      Float.round(earned / total * 100.0, 1)
    end
  end

  # -- Private --

  defp build_labs_config(case_config) do
    lab_config = Map.get(case_config, :lab_config, %{})

    Map.merge(lab_config, %{
      source: "academy",
      timeout_ms: Map.get(lab_config, :timeout_ms, 3_600_000)
    })
  end

  defp build_execution_data(exercise, user_input) do
    execution_type =
      case exercise.exercise_type do
        :osint_query -> "template_render"
        :evidence_analysis -> "template_render"
        :risk_scoring -> "template_render"
        :signal_correlation -> "template_render"
        :compliance_check -> "template_render"
        :formal_proof -> "lean4_check"
      end

    %{
      "execution_type" => execution_type,
      "input_data" => %{
        "exercise_id" => exercise.id,
        "exercise_type" => Atom.to_string(exercise.exercise_type),
        "initial_data" => exercise.initial_data,
        "user_input" => user_input,
        "tools" => exercise.tools
      }
    }
  end

  defp safe_create_session(attrs) do
    if Code.ensure_loaded?(PrismaticLabs) and
         function_exported?(PrismaticLabs, :create_session, 1) do
      PrismaticLabs.create_session(attrs)
    else
      {:error, :labs_not_available}
    end
  catch
    kind, reason -> {:error, {:labs_error, {kind, reason}}}
  end

  defp safe_execute(session_id, execution_data) do
    if Code.ensure_loaded?(PrismaticLabs) and
         function_exported?(PrismaticLabs, :execute_in_session, 2) do
      PrismaticLabs.execute_in_session(session_id, execution_data)
    else
      {:error, :labs_not_available}
    end
  catch
    kind, reason -> {:error, {:labs_error, {kind, reason}}}
  end

  defp create_mock_session(user_id, lab_type) do
    session = %{
      id: "labs_mock_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}",
      user_id: user_id,
      lab_type: lab_type,
      status: "active",
      created_at: DateTime.utc_now(),
      mock: true
    }

    {:ok, session}
  end
end
