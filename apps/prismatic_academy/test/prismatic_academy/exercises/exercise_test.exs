defmodule PrismaticAcademy.Exercises.ExerciseTest do
  use ExUnit.Case, async: true

  alias PrismaticAcademy.Exercises.Exercise

  describe "new/1" do
    test "creates exercise with required fields" do
      exercise =
        Exercise.new(%{
          id: "test-ex-1",
          case_slug: "test-case",
          title: "Test Exercise",
          exercise_type: :osint_query
        })

      assert %Exercise{} = exercise
      assert exercise.id == "test-ex-1"
      assert exercise.case_slug == "test-case"
      assert exercise.title == "Test Exercise"
      assert exercise.exercise_type == :osint_query
    end

    test "applies default values for optional fields" do
      exercise =
        Exercise.new(%{
          id: "test-ex-2",
          case_slug: "test-case",
          title: "Test",
          exercise_type: :evidence_analysis
        })

      assert exercise.description == ""
      assert exercise.instructions == ""
      assert exercise.difficulty == :intermediate
      assert exercise.estimated_minutes == 10
      assert exercise.order == 0
      assert exercise.tools == []
      assert exercise.initial_data == %{}
      assert exercise.validation_criteria == %{}
      assert exercise.hints == []
      assert exercise.max_attempts == 3
      assert exercise.points == 10
      assert exercise.tags == []
    end

    test "accepts all optional fields" do
      exercise =
        Exercise.new(%{
          id: "test-ex-3",
          case_slug: "test-case",
          title: "Full Exercise",
          exercise_type: :risk_scoring,
          description: "A full exercise",
          instructions: "Do the thing",
          difficulty: :advanced,
          estimated_minutes: 30,
          order: 5,
          tools: ["tool_a", "tool_b"],
          initial_data: %{key: "value"},
          validation_criteria: %{required_fields: ["answer"]},
          hints: ["Hint 1", "Hint 2"],
          max_attempts: 5,
          points: 50,
          tags: ["tag1", "tag2"]
        })

      assert exercise.description == "A full exercise"
      assert exercise.instructions == "Do the thing"
      assert exercise.difficulty == :advanced
      assert exercise.estimated_minutes == 30
      assert exercise.order == 5
      assert exercise.tools == ["tool_a", "tool_b"]
      assert exercise.initial_data == %{key: "value"}
      assert exercise.validation_criteria == %{required_fields: ["answer"]}
      assert exercise.hints == ["Hint 1", "Hint 2"]
      assert exercise.max_attempts == 5
      assert exercise.points == 50
      assert exercise.tags == ["tag1", "tag2"]
    end

    test "raises on missing required fields" do
      assert_raise KeyError, fn ->
        Exercise.new(%{id: "test", case_slug: "test"})
      end
    end
  end

  describe "validate_submission/2" do
    test "passes when all required fields present" do
      exercise =
        Exercise.new(%{
          id: "ex-1",
          case_slug: "test",
          title: "Test",
          exercise_type: :evidence_analysis,
          validation_criteria: %{required_fields: ["confidence", "source"]},
          points: 20
        })

      submission = %{"confidence" => 0.8, "source" => "whois"}
      {:ok, result} = Exercise.validate_submission(exercise, submission)

      assert result.passed == true
      assert result.score_ratio == 1.0
      assert result.earned_points == 20
      assert result.max_points == 20
    end

    test "fails when required fields missing" do
      exercise =
        Exercise.new(%{
          id: "ex-2",
          case_slug: "test",
          title: "Test",
          exercise_type: :evidence_analysis,
          validation_criteria: %{required_fields: ["confidence", "source", "conclusion"]},
          points: 30
        })

      submission = %{"confidence" => 0.8}
      {:ok, result} = Exercise.validate_submission(exercise, submission)

      assert result.passed == false
      assert result.score_ratio < 1.0
    end

    test "checks minimum confidence threshold" do
      exercise =
        Exercise.new(%{
          id: "ex-3",
          case_slug: "test",
          title: "Test",
          exercise_type: :osint_query,
          validation_criteria: %{min_confidence: 0.5},
          points: 10
        })

      # Below threshold
      {:ok, result_low} = Exercise.validate_submission(exercise, %{"confidence" => 0.3})
      assert result_low.passed == false

      # Above threshold
      {:ok, result_high} = Exercise.validate_submission(exercise, %{"confidence" => 0.7})
      assert result_high.passed == true
    end

    test "checks minimum sources" do
      exercise =
        Exercise.new(%{
          id: "ex-4",
          case_slug: "test",
          title: "Test",
          exercise_type: :signal_correlation,
          validation_criteria: %{min_sources: 3},
          points: 10
        })

      {:ok, result_few} =
        Exercise.validate_submission(exercise, %{"sources" => ["a", "b"]})

      assert result_few.passed == false

      {:ok, result_enough} =
        Exercise.validate_submission(exercise, %{"sources" => ["a", "b", "c"]})

      assert result_enough.passed == true
    end

    test "checks required conclusion with minimum length" do
      exercise =
        Exercise.new(%{
          id: "ex-5",
          case_slug: "test",
          title: "Test",
          exercise_type: :evidence_analysis,
          validation_criteria: %{required_conclusion: true},
          points: 10
        })

      {:ok, result_short} =
        Exercise.validate_submission(exercise, %{"conclusion" => "Too short"})

      assert result_short.passed == false

      {:ok, result_ok} =
        Exercise.validate_submission(exercise, %{
          "conclusion" =>
            "This is a sufficiently long conclusion that meets the minimum character requirement."
        })

      assert result_ok.passed == true
    end

    test "returns submission_received for empty criteria" do
      exercise =
        Exercise.new(%{
          id: "ex-6",
          case_slug: "test",
          title: "Test",
          exercise_type: :evidence_analysis,
          validation_criteria: %{},
          points: 10
        })

      {:ok, result} = Exercise.validate_submission(exercise, %{"answer" => "anything"})
      assert result.passed == true
      assert result.score_ratio == 1.0
      assert [{"submission_received", true}] = result.checks
    end

    test "generates positive feedback on pass" do
      exercise =
        Exercise.new(%{
          id: "ex-7",
          case_slug: "test",
          title: "Great Exercise",
          exercise_type: :evidence_analysis,
          validation_criteria: %{required_fields: ["answer"]},
          points: 10
        })

      {:ok, result} = Exercise.validate_submission(exercise, %{"answer" => "correct"})
      assert result.feedback =~ "Excellent work!"
    end

    test "generates corrective feedback on partial failure" do
      exercise =
        Exercise.new(%{
          id: "ex-8",
          case_slug: "test",
          title: "Test",
          exercise_type: :evidence_analysis,
          validation_criteria: %{
            required_fields: ["answer"],
            min_confidence: 0.8
          },
          points: 10
        })

      {:ok, result} =
        Exercise.validate_submission(exercise, %{"answer" => "x", "confidence" => 0.3})

      assert result.feedback =~ "Almost there!" or result.feedback =~ "Review"
    end

    test "calculates partial credit correctly" do
      exercise =
        Exercise.new(%{
          id: "ex-9",
          case_slug: "test",
          title: "Test",
          exercise_type: :evidence_analysis,
          validation_criteria: %{
            required_fields: ["a", "b"],
            min_confidence: 0.5
          },
          points: 100
        })

      # Passes required_fields (a and b present) but fails confidence
      {:ok, result} =
        Exercise.validate_submission(exercise, %{
          "a" => "val",
          "b" => "val",
          "confidence" => 0.2
        })

      # 1 out of 2 checks pass = 50% = 50 points
      assert result.earned_points == 50
      assert result.score_ratio == 0.5
    end
  end
end
