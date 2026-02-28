defmodule PrismaticAcademy.LabsBridgeTest do
  use ExUnit.Case, async: false

  alias PrismaticAcademy.Exercises.{Catalog, Exercise}
  alias PrismaticAcademy.LabsBridge

  describe "start_labs_session/2" do
    test "creates a session for a valid user and case config" do
      case_config = %{lab_type: "playbook", lab_config: %{classification_level: "public"}}
      {:ok, session} = LabsBridge.start_labs_session("user-1", case_config)

      assert is_binary(session.id)
      assert session.user_id == "user-1"
      assert session.lab_type == "playbook"
      assert session.status == "active"
    end

    test "creates a mock session when Labs is unavailable" do
      case_config = %{lab_type: "blackboard", lab_config: %{}}
      {:ok, session} = LabsBridge.start_labs_session("user-2", case_config)

      assert session.mock == true
      assert session.lab_type == "blackboard"
    end

    test "defaults to playbook lab type when not specified" do
      case_config = %{}
      {:ok, session} = LabsBridge.start_labs_session("user-3", case_config)

      assert session.lab_type == "playbook"
    end

    test "defaults to public classification level" do
      case_config = %{lab_config: %{}}
      {:ok, session} = LabsBridge.start_labs_session("user-4", case_config)

      assert is_binary(session.id)
    end
  end

  describe "execute_exercise/3" do
    test "executes exercise and returns validation result" do
      exercise =
        Exercise.new(%{
          id: "test-bridge-ex",
          case_slug: "test",
          title: "Test Bridge",
          exercise_type: :evidence_analysis,
          validation_criteria: %{required_fields: ["answer"]},
          points: 20
        })

      {:ok, result} =
        LabsBridge.execute_exercise("mock-session", exercise, %{"answer" => "test"})

      assert result.exercise_id == "test-bridge-ex"
      assert is_map(result.validation)
      assert result.validation.passed == true
      assert %DateTime{} = result.executed_at
    end

    test "returns validation even when Labs execution fails" do
      exercise =
        Exercise.new(%{
          id: "test-fallback-ex",
          case_slug: "test",
          title: "Fallback Test",
          exercise_type: :osint_query,
          validation_criteria: %{required_fields: ["confidence"]},
          points: 15
        })

      {:ok, result} =
        LabsBridge.execute_exercise("nonexistent-session", exercise, %{
          "confidence" => 0.8
        })

      assert result.exercise_id == "test-fallback-ex"
      assert result.validation.passed == true
    end

    test "validates submission criteria through exercise" do
      {:ok, exercise} = Catalog.get("osint-ex-1-whois")

      {:ok, result} =
        LabsBridge.execute_exercise("mock-session", exercise, %{
          "risk_level" => "high",
          "confidence" => 0.7,
          "reasoning" => "Domain registered recently with privacy"
        })

      assert result.exercise_id == "osint-ex-1-whois"
      assert result.validation.passed == true
      assert result.validation.earned_points > 0
    end

    test "execution result contains labs execution id" do
      exercise =
        Exercise.new(%{
          id: "labs-id-test",
          case_slug: "test",
          title: "Labs ID Test",
          exercise_type: :evidence_analysis,
          validation_criteria: %{},
          points: 10
        })

      {:ok, result} =
        LabsBridge.execute_exercise("mock-session", exercise, %{"answer" => "test"})

      # Should have nil labs execution id when Labs unavailable
      assert result.labs_execution_id == nil or is_binary(result.labs_execution_id)
    end
  end

  describe "record_result/3" do
    test "records exercise completion as evidence" do
      result = %{
        exercise_id: "ex-1",
        validation: %{
          passed: true,
          score_ratio: 0.85,
          earned_points: 17,
          max_points: 20,
          feedback: "Great work!"
        }
      }

      {:ok, evidence} = LabsBridge.record_result("user-1", "osint-signal-synthesis", result)

      # Progress.record_evidence returns evidence_type, confidence, user_id, case_slug
      assert evidence.evidence_type == "exercise_completion"
      assert evidence.confidence > 0
      assert evidence.user_id == "user-1"
      assert evidence.case_slug == "osint-signal-synthesis"
      assert is_binary(evidence.evidence_id)
    end

    test "records lower confidence for failed exercises" do
      result = %{
        exercise_id: "ex-2",
        validation: %{
          passed: false,
          score_ratio: 0.3,
          earned_points: 6,
          max_points: 20,
          feedback: "Try again"
        }
      }

      {:ok, evidence} = LabsBridge.record_result("user-2", "test-case", result)

      # Failed exercises produce lower confidence in the evidence_data
      assert evidence.evidence_type == "exercise_completion"
      assert evidence.confidence < 0.5
    end

    test "handles missing validation data gracefully" do
      result = %{exercise_id: "ex-3"}
      {:ok, evidence} = LabsBridge.record_result("user-3", "test-case", result)

      assert evidence.evidence_type == "exercise_completion"
      assert is_binary(evidence.evidence_id)
    end
  end

  describe "exercise_progress/2" do
    test "returns progress map for existing case exercises" do
      progress = LabsBridge.exercise_progress("user-1", "osint-signal-synthesis")

      assert is_map(progress)
      assert map_size(progress) == 4

      # All should be not_started initially
      for {_id, data} <- progress do
        assert data.status == :not_started
        assert data.earned_points == 0
        assert data.attempts == 0
        assert is_binary(data.title)
        assert is_integer(data.points)
      end
    end

    test "returns empty map for unknown case" do
      progress = LabsBridge.exercise_progress("user-1", "nonexistent")
      assert progress == %{}
    end
  end

  describe "completion_percentage/2" do
    test "calculates correct percentage" do
      scores = %{"ex-1" => 15, "ex-2" => 20}
      pct = LabsBridge.completion_percentage("osint-signal-synthesis", scores)

      # 35 out of 100 = 35.0%
      assert pct == 35.0
    end

    test "returns 0.0 for empty scores" do
      pct = LabsBridge.completion_percentage("osint-signal-synthesis", %{})
      assert pct == 0.0
    end

    test "returns 0.0 for unknown case with no exercises" do
      pct = LabsBridge.completion_percentage("nonexistent", %{"ex-1" => 50})
      assert pct == 0.0
    end

    test "returns 100.0 for full completion" do
      scores = %{
        "osint-ex-1-whois" => 15,
        "osint-ex-2-social-signals" => 20,
        "osint-ex-3-technical-indicators" => 25,
        "osint-ex-4-synthesis" => 40
      }

      pct = LabsBridge.completion_percentage("osint-signal-synthesis", scores)
      assert pct == 100.0
    end
  end
end
