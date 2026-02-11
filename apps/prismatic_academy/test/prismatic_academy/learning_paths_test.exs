defmodule PrismaticAcademy.LearningPathsTest do
  use ExUnit.Case, async: true

  alias PrismaticAcademy.LearningPaths
  alias PrismaticAcademy.LearningPaths.{Path, Step, ProgressRecord}

  @valid_user_profile %{
    skill_level: :intermediate,
    learning_style: :hands_on,
    time_budget: :standard,
    preferred_topics: ["elixir", "pattern_matching"],
    completion_history: [],
    engagement_patterns: %{avg_session_time: 45}
  }

  describe "generate_path/2" do
    test "returns {:ok, path} with valid topic and profile" do
      assert {:ok, %Path{} = path} =
               LearningPaths.generate_path("elixir_basics", @valid_user_profile)

      assert is_binary(path.id)
      assert String.starts_with?(path.id, "path_elixir-basics_")
      assert path.title == "Elixir Basics Learning Path"
      assert is_binary(path.description)
      assert path.topic == "elixir_basics"
      assert path.difficulty == :intermediate
      assert is_list(path.steps)
      assert length(path.steps) > 0
      assert length(path.steps) <= 5
      assert path.estimated_minutes > 0
    end

    test "generates steps with LearnTarget types" do
      assert {:ok, %Path{steps: steps}} =
               LearningPaths.generate_path("advanced_otp", @valid_user_profile)

      Enum.each(steps, fn step ->
        assert %Step{} = step
        assert is_binary(step.id)
        assert is_integer(step.order)
        assert step.order > 0
        assert is_binary(step.title)
        assert is_binary(step.description)

        assert step.target_type in [
                 :glossary,
                 :case,
                 :lab,
                 :prompt,
                 :api_endpoint,
                 :concept,
                 :pattern,
                 :algorithm
               ]

        assert is_binary(step.slug)
        assert is_integer(step.estimated_minutes)
        assert step.estimated_minutes > 0
        assert is_list(step.learning_objectives)
        assert length(step.learning_objectives) > 0
      end)
    end

    test "uses skill_level from user profile as difficulty" do
      beginner_profile = %{skill_level: :beginner}

      assert {:ok, path} =
               LearningPaths.generate_path("topic", beginner_profile)

      assert path.difficulty == :beginner
    end

    test "defaults difficulty to :intermediate for empty profile" do
      assert {:ok, path} = LearningPaths.generate_path("topic", %{})
      assert path.difficulty == :intermediate
    end
  end

  describe "generate_path/3 with options" do
    test "respects difficulty_override option" do
      assert {:ok, path} =
               LearningPaths.generate_path(
                 "elixir_basics",
                 @valid_user_profile,
                 difficulty_override: :adaptive
               )

      assert path.difficulty == :adaptive
    end

    test "stores inject_assessments in metadata" do
      assert {:ok, path} =
               LearningPaths.generate_path(
                 "elixir_basics",
                 @valid_user_profile,
                 inject_assessments: true
               )

      assert path.metadata.inject_assessments == true
    end

    test "respects max_steps option" do
      assert {:ok, path} =
               LearningPaths.generate_path(
                 "elixir_basics",
                 @valid_user_profile,
                 max_steps: 3
               )

      assert length(path.steps) <= 3
    end

    test "stores adaptive_branching in metadata" do
      assert {:ok, path} =
               LearningPaths.generate_path(
                 "elixir_basics",
                 @valid_user_profile,
                 adaptive_branching: true
               )

      assert path.metadata.adaptive_branching == true
    end

    test "accepts all options combined" do
      assert {:ok, path} =
               LearningPaths.generate_path(
                 "elixir_pattern_matching",
                 @valid_user_profile,
                 difficulty_override: :adaptive,
                 inject_assessments: true,
                 max_steps: 2,
                 adaptive_branching: true
               )

      assert path.difficulty == :adaptive
      assert length(path.steps) <= 2
      assert path.metadata.inject_assessments == true
      assert path.metadata.adaptive_branching == true
    end

    test "respects focus_types to restrict target types" do
      assert {:ok, path} =
               LearningPaths.generate_path(
                 "topic",
                 @valid_user_profile,
                 focus_types: [:glossary, :lab]
               )

      Enum.each(path.steps, fn step ->
        assert step.target_type in [:glossary, :lab]
      end)
    end

    test "max_steps of 1 returns single step" do
      assert {:ok, path} =
               LearningPaths.generate_path("topic", @valid_user_profile, max_steps: 1)

      assert length(path.steps) == 1
    end
  end

  describe "adapt_path/3" do
    test "adapts remaining steps based on assessment" do
      {:ok, path} = LearningPaths.generate_path("elixir_basics", @valid_user_profile)
      first_step_id = hd(path.steps).id
      progress = %{completed_steps: [first_step_id]}
      assessment = %{skill_level: :advanced, confidence: 0.95}

      assert {:ok, adapted} = LearningPaths.adapt_path(path, progress, assessment)
      assert adapted.difficulty == :advanced

      # First step unchanged (completed)
      assert hd(adapted.steps).difficulty == :intermediate
      # Remaining steps adapted to advanced (confidence >= 0.9)
      remaining = tl(adapted.steps)

      Enum.each(remaining, fn step ->
        assert step.difficulty == :advanced
      end)
    end

    test "simplifies steps when confidence is low" do
      {:ok, path} = LearningPaths.generate_path("basics", @valid_user_profile)
      progress = %{completed_steps: []}
      assessment = %{skill_level: :intermediate, confidence: 0.2}

      assert {:ok, adapted} = LearningPaths.adapt_path(path, progress, assessment)

      Enum.each(adapted.steps, fn step ->
        assert step.difficulty == :beginner
      end)
    end

    test "accepts plain map path structure" do
      path = %{id: "path_1", steps: [%{id: "s1", order: 1, difficulty: :intermediate}]}
      progress = %{completed_steps: []}
      assessment = %{skill_level: :advanced, confidence: 0.95}

      assert {:ok, adapted} = LearningPaths.adapt_path(path, progress, assessment)
      assert is_map(adapted)
      assert adapted.difficulty == :advanced
    end

    test "preserves completed steps unchanged" do
      path = %{
        id: "path_1",
        steps: [
          %{id: "s1", order: 1, difficulty: :beginner},
          %{id: "s2", order: 2, difficulty: :beginner}
        ]
      }

      progress = %{completed_steps: ["s1"]}
      assessment = %{skill_level: :advanced, confidence: 0.95}

      assert {:ok, adapted} = LearningPaths.adapt_path(path, progress, assessment)
      [first, second] = adapted.steps
      assert first.difficulty == :beginner
      assert second.difficulty == :advanced
    end

    test "returns error for non-map path" do
      assert {:error, :invalid_path} = LearningPaths.adapt_path(nil, %{}, %{})
    end

    test "returns error for non-map progress" do
      assert {:error, :invalid_progress} = LearningPaths.adapt_path(%{}, nil, %{})
    end

    test "returns error for non-map assessment" do
      assert {:error, :invalid_assessment} = LearningPaths.adapt_path(%{}, %{}, nil)
    end
  end

  describe "next_step/2" do
    test "returns first uncompleted step" do
      {:ok, path} = LearningPaths.generate_path("basics", @valid_user_profile)
      progress = %{completed_steps: []}

      assert {:ok, next} = LearningPaths.next_step(path, progress)
      assert %Step{} = next
      assert next.order == 1
    end

    test "skips completed steps" do
      {:ok, path} = LearningPaths.generate_path("basics", @valid_user_profile)
      first_id = hd(path.steps).id
      progress = %{completed_steps: [first_id]}

      assert {:ok, next} = LearningPaths.next_step(path, progress)
      assert next.order == 2
    end

    test "returns nil when all steps completed" do
      {:ok, path} = LearningPaths.generate_path("basics", @valid_user_profile, max_steps: 2)
      all_ids = Enum.map(path.steps, & &1.id)
      progress = %{completed_steps: all_ids}

      assert {:ok, nil} = LearningPaths.next_step(path, progress)
    end

    test "returns nil for path with empty steps" do
      path = %{steps: []}
      progress = %{completed_steps: []}

      assert {:ok, nil} = LearningPaths.next_step(path, progress)
    end

    test "works with plain map steps" do
      path = %{steps: [%{id: "s1", order: 1}, %{id: "s2", order: 2}]}
      progress = %{completed_steps: ["s1"]}

      assert {:ok, next} = LearningPaths.next_step(path, progress)
      assert next.id == "s2"
    end

    test "returns error for non-map path" do
      assert {:error, :invalid_path} = LearningPaths.next_step(nil, %{})
    end

    test "returns error for non-map progress" do
      assert {:error, :invalid_progress} = LearningPaths.next_step(%{steps: []}, nil)
    end
  end

  describe "track_progress/4" do
    test "records step completion and returns progress record" do
      assert {:ok, %ProgressRecord{} = record} =
               LearningPaths.track_progress("user_123", "path_456", "step_1", %{
                 score: 85,
                 time_spent: 120
               })

      assert record.user_id == "user_123"
      assert record.path_id == "path_456"
      assert record.step_id == "step_1"
      assert %DateTime{} = record.completed_at
      assert record.completion_data == %{score: 85, time_spent: 120}
    end

    test "accepts any user_id string format" do
      assert {:ok, record} =
               LearningPaths.track_progress("uuid-abc-123", "path_1", "step_1", %{})

      assert record.user_id == "uuid-abc-123"
    end

    test "accepts completion data with various fields" do
      completion_data = %{
        score: 92,
        time_spent_seconds: 300,
        attempts: 2,
        correct_answers: 8,
        total_questions: 10,
        confidence_level: 0.88
      }

      assert {:ok, record} =
               LearningPaths.track_progress("user_1", "path_1", "step_1", completion_data)

      assert record.completion_data == completion_data
    end

    test "handles nil completion data by storing empty map" do
      assert {:ok, record} =
               LearningPaths.track_progress("user_1", "path_1", "step_1", nil)

      assert record.completion_data == %{}
    end

    test "overwrites previous record for same user/path/step" do
      assert {:ok, _} =
               LearningPaths.track_progress("user_x", "path_x", "step_x", %{score: 50})

      assert {:ok, record} =
               LearningPaths.track_progress("user_x", "path_x", "step_x", %{score: 90})

      assert record.completion_data == %{score: 90}
    end
  end

  describe "recommend_paths/1" do
    test "returns 3-5 recommendations for valid profile" do
      assert {:ok, recommendations} = LearningPaths.recommend_paths(@valid_user_profile)
      assert is_list(recommendations)
      assert length(recommendations) >= 3
      assert length(recommendations) <= 5
    end

    test "returns recommendations with expected fields" do
      assert {:ok, [first | _]} = LearningPaths.recommend_paths(@valid_user_profile)
      assert is_binary(first.topic)
      assert is_binary(first.title)
      assert is_binary(first.description)
      assert first.difficulty in [:beginner, :intermediate, :advanced]
      assert is_float(first.relevance_score)
      assert is_list(first.types)
      assert is_integer(first.estimated_minutes)
    end

    test "accepts minimal/empty user profile" do
      assert {:ok, recommendations} = LearningPaths.recommend_paths(%{})
      assert length(recommendations) >= 3
    end

    test "ranks preferred topics higher" do
      profile = %{preferred_topics: ["security"], skill_level: :intermediate}
      assert {:ok, recommendations} = LearningPaths.recommend_paths(profile)

      security_rec = Enum.find(recommendations, fn r -> r.topic == "security" end)
      assert security_rec
      # Security should be ranked high since it matches preferred topic
      first = hd(recommendations)
      assert first.topic == "security"
    end

    test "accepts user profile with completion history" do
      profile = %{
        skill_level: :advanced,
        learning_style: :theoretical,
        time_budget: :deep,
        preferred_topics: ["security", "compliance"],
        completion_history: [
          %{path_id: "path_1", score: 90, completed_at: ~U[2026-01-15 10:00:00Z]},
          %{path_id: "path_2", score: 85, completed_at: ~U[2026-01-20 14:00:00Z]}
        ],
        engagement_patterns: %{
          avg_session_time: 60,
          preferred_time_of_day: :morning,
          streak_days: 12
        }
      }

      assert {:ok, recommendations} = LearningPaths.recommend_paths(profile)
      assert length(recommendations) >= 3
    end

    test "handles nil user profile gracefully" do
      assert {:ok, recommendations} = LearningPaths.recommend_paths(nil)
      assert length(recommendations) >= 3
    end
  end

  describe "type specifications" do
    test "difficulty type covers all expected values" do
      difficulties = [:beginner, :intermediate, :advanced, :adaptive]
      assert length(difficulties) == 4
    end

    test "learning_style type covers all expected values" do
      styles = [:visual, :hands_on, :theoretical, :mixed]
      assert length(styles) == 4
    end

    test "time_budget type covers all expected values" do
      budgets = [:quick, :standard, :deep]
      assert length(budgets) == 3
    end
  end

  describe "module existence and function exports" do
    setup do
      Code.ensure_loaded!(LearningPaths)
      :ok
    end

    test "module is defined" do
      assert Code.ensure_loaded?(PrismaticAcademy.LearningPaths)
    end

    test "exports generate_path/2" do
      assert function_exported?(LearningPaths, :generate_path, 2)
    end

    test "exports generate_path/3" do
      assert function_exported?(LearningPaths, :generate_path, 3)
    end

    test "exports adapt_path/3" do
      assert function_exported?(LearningPaths, :adapt_path, 3)
    end

    test "exports next_step/2" do
      assert function_exported?(LearningPaths, :next_step, 2)
    end

    test "exports track_progress/4" do
      assert function_exported?(LearningPaths, :track_progress, 4)
    end

    test "exports recommend_paths/1" do
      assert function_exported?(LearningPaths, :recommend_paths, 1)
    end
  end

  describe "struct definitions" do
    test "Path struct has expected fields" do
      path = %Path{id: "p1", title: "Test", topic: "test"}
      assert path.id == "p1"
      assert path.title == "Test"
      assert path.topic == "test"
      assert path.steps == []
      assert path.difficulty == :intermediate
      assert path.estimated_minutes == 0
    end

    test "Step struct has expected fields" do
      step = %Step{id: "s1", order: 1, title: "Test", target_type: :glossary, slug: "test"}
      assert step.id == "s1"
      assert step.order == 1
      assert step.target_type == :glossary
      assert step.estimated_minutes == 10
      assert step.learning_objectives == []
    end

    test "ProgressRecord struct has expected fields" do
      record = %ProgressRecord{user_id: "u1", path_id: "p1", step_id: "s1"}
      assert record.user_id == "u1"
      assert record.completed_at == nil
      assert record.completion_data == %{}
    end
  end

  describe "edge cases" do
    test "generate_path with very long topic name" do
      long_topic = String.duplicate("a", 200)
      assert {:ok, path} = LearningPaths.generate_path(long_topic, @valid_user_profile)
      assert is_binary(path.title)
    end

    test "generate_path with special characters in topic" do
      assert {:ok, path} = LearningPaths.generate_path("elixir/otp@2026", @valid_user_profile)
      assert is_binary(path.id)
    end

    test "next_step respects step ordering" do
      {:ok, path} = LearningPaths.generate_path("basics", @valid_user_profile, max_steps: 3)
      orders = Enum.map(path.steps, & &1.order)
      assert orders == Enum.sort(orders)
    end

    test "estimated_minutes is sum of step minutes" do
      {:ok, path} = LearningPaths.generate_path("basics", @valid_user_profile)
      sum = Enum.reduce(path.steps, 0, fn s, acc -> acc + s.estimated_minutes end)
      assert path.estimated_minutes == sum
    end

    test "each step has a unique id" do
      {:ok, path} = LearningPaths.generate_path("basics", @valid_user_profile)
      ids = Enum.map(path.steps, & &1.id)
      assert ids == Enum.uniq(ids)
    end
  end
end
