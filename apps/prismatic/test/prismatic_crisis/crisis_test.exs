defmodule PrismaticCrisis.CrisisTest do
  @moduledoc """
  Comprehensive tests for the PrismaticCrisis.Crisis context module.

  Covers template CRUD, exercise lifecycle, decision recording,
  progress tracking, badge awarding, replay creation, and seed
  idempotency.
  """

  use Prismatic.DataCase, async: true

  alias PrismaticCrisis.Crisis

  alias PrismaticCrisis.Schemas.{
    ScenarioTemplate,
    Exercise,
    Decision,
    UserProgress,
    UserBadge,
    Replay
  }

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp template_attrs(overrides \\ %{}) do
    Map.merge(
      %{
        slug: "test-scenario-#{System.unique_integer([:positive])}",
        name: "Test Scenario",
        category: "negotiation",
        scenario_type: "hostage_negotiation",
        difficulty: "intermediate",
        duration_minutes: 30,
        total_steps: 5,
        time_limit_seconds: 180,
        briefing: "This is a test scenario briefing for crisis simulation.",
        objectives: [%{description: "Objective A"}, %{description: "Objective B"}],
        rules: [%{description: "Rule 1"}],
        steps: %{"1" => %{prompt: "What do you do?", options: []}},
        tags: ["test"],
        is_active: true
      },
      overrides
    )
  end

  defp decision_attrs(overrides) do
    Map.merge(
      %{
        step_number: 1,
        option_id: "opt_default",
        risk_level: "low",
        consequence_type: "success",
        impact: "positive"
      },
      overrides
    )
  end

  defp create_template!(overrides \\ %{}) do
    {:ok, template} = Crisis.create_template(template_attrs(overrides))
    template
  end

  defp create_exercise!(user_id, template) do
    {:ok, exercise} = Crisis.start_exercise(user_id, template.id)
    exercise
  end

  defp unique_user_id, do: "user-#{System.unique_integer([:positive])}"

  # ---------------------------------------------------------------------------
  # Template CRUD
  # ---------------------------------------------------------------------------

  describe "create_template/1" do
    test "creates a template with valid attributes" do
      attrs = template_attrs()
      assert {:ok, %ScenarioTemplate{} = template} = Crisis.create_template(attrs)
      assert template.slug == attrs.slug
      assert template.name == "Test Scenario"
      assert template.category == "negotiation"
      assert template.scenario_type == "hostage_negotiation"
      assert template.total_steps == 5
      assert template.briefing =~ "test scenario"
      assert template.is_active == true
      assert template.difficulty == "intermediate"
      assert template.duration_minutes == 30
      assert template.time_limit_seconds == 180
    end

    test "creates a template with all required fields including DB NOT NULL columns" do
      attrs = %{
        slug: "full-#{System.unique_integer([:positive])}",
        name: "Full Template",
        category: "emergency",
        scenario_type: "natural_disaster",
        difficulty: "beginner",
        duration_minutes: 15,
        total_steps: 3,
        time_limit_seconds: 60,
        briefing: "A complete briefing.",
        objectives: [],
        rules: [],
        steps: %{}
      }

      assert {:ok, %ScenarioTemplate{} = template} = Crisis.create_template(attrs)
      assert template.is_active == true
      assert template.tags == []
      assert template.metadata == %{}
    end

    test "returns error when required fields are missing" do
      assert {:error, changeset} = Crisis.create_template(%{})
      errors = errors_on(changeset)
      assert errors[:slug]
      assert errors[:name]
      assert errors[:category]
      assert errors[:scenario_type]
      assert errors[:total_steps]
      assert errors[:briefing]
      assert errors[:steps]
    end

    test "returns error for invalid category" do
      attrs = template_attrs(%{category: "invalid_category"})
      assert {:error, changeset} = Crisis.create_template(attrs)
      assert errors_on(changeset)[:category]
    end

    test "returns error for invalid difficulty" do
      attrs = template_attrs(%{difficulty: "impossible"})
      assert {:error, changeset} = Crisis.create_template(attrs)
      assert errors_on(changeset)[:difficulty]
    end

    test "returns error for total_steps <= 0" do
      attrs = template_attrs(%{total_steps: 0})
      assert {:error, changeset} = Crisis.create_template(attrs)
      assert errors_on(changeset)[:total_steps]
    end

    test "returns error for duplicate slug" do
      slug = "duplicate-slug-#{System.unique_integer([:positive])}"
      attrs = template_attrs(%{slug: slug})
      {:ok, _} = Crisis.create_template(attrs)
      assert {:error, changeset} = Crisis.create_template(template_attrs(%{slug: slug}))
      assert errors_on(changeset)[:slug]
    end

    test "accepts all valid categories" do
      valid_categories =
        ~w(negotiation emergency psychological training law_enforcement domestic community)

      for category <- valid_categories do
        attrs = template_attrs(%{category: category})
        assert {:ok, %ScenarioTemplate{category: ^category}} = Crisis.create_template(attrs)
      end
    end

    test "accepts all valid difficulties" do
      valid_difficulties = ~w(beginner intermediate advanced expert)

      for difficulty <- valid_difficulties do
        attrs = template_attrs(%{difficulty: difficulty})
        assert {:ok, %ScenarioTemplate{difficulty: ^difficulty}} = Crisis.create_template(attrs)
      end
    end
  end

  describe "get_template!/1" do
    test "returns the template with the given id" do
      template = create_template!()
      fetched = Crisis.get_template!(template.id)
      assert fetched.id == template.id
      assert fetched.slug == template.slug
    end

    test "raises Ecto.NoResultsError for non-existent id" do
      assert_raise Ecto.NoResultsError, fn ->
        Crisis.get_template!(Ecto.UUID.generate())
      end
    end
  end

  describe "get_template_by_slug/1" do
    test "returns the template for an existing slug" do
      slug = "find-me-by-slug-#{System.unique_integer([:positive])}"
      template = create_template!(%{slug: slug})
      fetched = Crisis.get_template_by_slug(slug)
      assert fetched != nil
      assert fetched.id == template.id
      assert fetched.slug == slug
    end

    test "returns nil for a non-existent slug" do
      assert is_nil(
               Crisis.get_template_by_slug(
                 "nonexistent-slug-#{System.unique_integer([:positive])}"
               )
             )
    end
  end

  describe "update_template/2" do
    test "updates template fields" do
      template = create_template!()

      assert {:ok, updated} =
               Crisis.update_template(template, %{name: "Updated Name", difficulty: "expert"})

      assert updated.name == "Updated Name"
      assert updated.difficulty == "expert"
      assert updated.id == template.id
    end

    test "returns error for invalid update" do
      template = create_template!()
      assert {:error, changeset} = Crisis.update_template(template, %{category: "invalid"})
      assert errors_on(changeset)[:category]
    end

    test "can deactivate a template" do
      template = create_template!(%{is_active: true})
      assert {:ok, updated} = Crisis.update_template(template, %{is_active: false})
      assert updated.is_active == false
    end
  end

  describe "list_templates/1" do
    test "returns all templates ordered by name" do
      create_template!(%{name: "Zebra Scenario"})
      create_template!(%{name: "Alpha Scenario"})

      templates = Crisis.list_templates()
      names = Enum.map(templates, & &1.name)

      alpha_idx = Enum.find_index(names, &(&1 == "Alpha Scenario"))
      zebra_idx = Enum.find_index(names, &(&1 == "Zebra Scenario"))

      assert alpha_idx < zebra_idx
    end

    test "filters by category" do
      create_template!(%{category: "emergency"})
      create_template!(%{category: "negotiation"})

      results = Crisis.list_templates(category: "emergency")
      assert Enum.all?(results, &(&1.category == "emergency"))
    end

    test "filters by difficulty" do
      create_template!(%{difficulty: "expert"})
      create_template!(%{difficulty: "beginner"})

      results = Crisis.list_templates(difficulty: "expert")
      assert Enum.all?(results, &(&1.difficulty == "expert"))
    end

    test "filters by is_active" do
      create_template!(%{is_active: true})
      create_template!(%{is_active: false})

      active = Crisis.list_templates(is_active: true)
      assert Enum.all?(active, & &1.is_active)

      inactive = Crisis.list_templates(is_active: false)
      assert Enum.all?(inactive, &(not &1.is_active))
    end

    test "filters by scenario_type" do
      create_template!(%{scenario_type: "cyber_attack"})
      create_template!(%{scenario_type: "hostage_negotiation"})

      results = Crisis.list_templates(scenario_type: "cyber_attack")
      assert Enum.all?(results, &(&1.scenario_type == "cyber_attack"))
    end

    test "combines multiple filters" do
      create_template!(%{category: "emergency", difficulty: "expert", is_active: true})
      create_template!(%{category: "emergency", difficulty: "beginner", is_active: true})
      create_template!(%{category: "negotiation", difficulty: "expert", is_active: true})

      results = Crisis.list_templates(category: "emergency", difficulty: "expert")
      assert length(results) >= 1
      assert Enum.all?(results, &(&1.category == "emergency" and &1.difficulty == "expert"))
    end
  end

  # ---------------------------------------------------------------------------
  # Exercise Lifecycle
  # ---------------------------------------------------------------------------

  describe "start_exercise/2 from template" do
    test "creates an exercise linked to a template" do
      template = create_template!()
      user_id = unique_user_id()

      assert {:ok, %Exercise{} = exercise} = Crisis.start_exercise(user_id, template.id)
      assert exercise.user_id == user_id
      assert exercise.template_id == template.id
      assert exercise.scenario_type == template.scenario_type
      assert exercise.status == "active"
      assert exercise.current_step == 1
      assert exercise.score == 0.0
      assert exercise.trust_level == 50.0
      assert exercise.time_elapsed_seconds == 0
      assert exercise.started_at != nil
      # state_data has atom keys when returned directly from insert (not reloaded from DB)
      assert exercise.state_data[:briefing] == template.briefing
      assert exercise.state_data[:total_steps] == template.total_steps
    end

    test "returns error for non-existent template UUID" do
      user_id = unique_user_id()
      fake_uuid = Ecto.UUID.generate()

      assert {:error, :template_not_found} = Crisis.start_exercise(user_id, fake_uuid)
    end
  end

  describe "start_exercise/2 from scenario type string" do
    test "creates an exercise without a template link" do
      user_id = unique_user_id()

      assert {:ok, %Exercise{} = exercise} = Crisis.start_exercise(user_id, "custom_scenario")
      assert exercise.user_id == user_id
      assert exercise.template_id == nil
      assert exercise.scenario_type == "custom_scenario"
      assert exercise.status == "active"
      assert exercise.state_data == %{}
    end
  end

  describe "get_exercise!/1" do
    test "returns exercise with preloaded associations" do
      template = create_template!()
      user_id = unique_user_id()
      exercise = create_exercise!(user_id, template)

      fetched = Crisis.get_exercise!(exercise.id)
      assert fetched.id == exercise.id
      assert %ScenarioTemplate{} = fetched.template
      assert is_list(fetched.decisions)
    end

    test "raises for non-existent exercise" do
      assert_raise Ecto.NoResultsError, fn ->
        Crisis.get_exercise!(Ecto.UUID.generate())
      end
    end
  end

  describe "update_exercise/2" do
    test "updates mutable exercise fields" do
      template = create_template!()
      exercise = create_exercise!(unique_user_id(), template)

      assert {:ok, updated} =
               Crisis.update_exercise(exercise, %{
                 current_step: 3,
                 score: 42.5,
                 trust_level: 65.0,
                 time_elapsed_seconds: 120,
                 status: "paused"
               })

      assert updated.current_step == 3
      assert updated.score == 42.5
      assert updated.trust_level == 65.0
      assert updated.time_elapsed_seconds == 120
      assert updated.status == "paused"
    end

    test "rejects invalid status" do
      template = create_template!()
      exercise = create_exercise!(unique_user_id(), template)

      assert {:error, changeset} = Crisis.update_exercise(exercise, %{status: "invalid_status"})
      assert errors_on(changeset)[:status]
    end
  end

  describe "complete_exercise/1" do
    test "marks exercise as completed and returns badges" do
      template = create_template!()
      user_id = unique_user_id()
      exercise = create_exercise!(user_id, template)

      # Give the exercise a score for progress tracking
      {:ok, exercise} = Crisis.update_exercise(exercise, %{score: 75.0})

      assert {:ok, %{exercise: completed, badges: badges}} = Crisis.complete_exercise(exercise)
      assert completed.status == "completed"
      assert completed.completed_at != nil
      assert is_list(badges)
    end

    test "updates user progress on completion" do
      template = create_template!()
      user_id = unique_user_id()
      exercise = create_exercise!(user_id, template)
      {:ok, exercise} = Crisis.update_exercise(exercise, %{score: 50.0})

      {:ok, %{exercise: _completed, badges: _badges}} = Crisis.complete_exercise(exercise)

      {:ok, progress} = Crisis.get_or_create_progress(user_id)
      assert progress.completed_scenarios >= 1
      assert progress.total_points >= 50
    end
  end

  describe "list_user_exercises/2" do
    test "returns exercises for the given user" do
      template = create_template!()
      user_id = unique_user_id()
      other_user_id = unique_user_id()

      create_exercise!(user_id, template)
      create_exercise!(user_id, template)
      create_exercise!(other_user_id, template)

      results = Crisis.list_user_exercises(user_id)
      assert length(results) == 2
      assert Enum.all?(results, &(&1.user_id == user_id))
    end

    test "filters by status" do
      template = create_template!()
      user_id = unique_user_id()

      ex1 = create_exercise!(user_id, template)
      _ex2 = create_exercise!(user_id, template)

      Crisis.update_exercise(ex1, %{status: "paused"})

      paused = Crisis.list_user_exercises(user_id, status: "paused")
      assert length(paused) == 1
      assert hd(paused).status == "paused"
    end

    test "filters by scenario_type" do
      t1 = create_template!(%{scenario_type: "type_a"})
      t2 = create_template!(%{scenario_type: "type_b"})
      user_id = unique_user_id()

      create_exercise!(user_id, t1)
      create_exercise!(user_id, t2)

      results = Crisis.list_user_exercises(user_id, scenario_type: "type_a")
      assert length(results) == 1
      assert hd(results).scenario_type == "type_a"
    end

    test "respects limit option" do
      template = create_template!()
      user_id = unique_user_id()

      for _ <- 1..5, do: create_exercise!(user_id, template)

      results = Crisis.list_user_exercises(user_id, limit: 3)
      assert length(results) == 3
    end

    test "preloads template association" do
      template = create_template!()
      user_id = unique_user_id()
      create_exercise!(user_id, template)

      [exercise] = Crisis.list_user_exercises(user_id)
      assert %ScenarioTemplate{} = exercise.template
    end
  end

  describe "get_exercise_with_decisions/1" do
    test "returns exercise with decisions ordered by step_number" do
      template = create_template!()
      user_id = unique_user_id()
      exercise = create_exercise!(user_id, template)

      # Record decisions out of order
      {:ok, _} =
        Crisis.record_decision(exercise, decision_attrs(%{step_number: 3, option_id: "opt_3"}))

      {:ok, _} =
        Crisis.record_decision(exercise, decision_attrs(%{step_number: 1, option_id: "opt_1"}))

      {:ok, _} =
        Crisis.record_decision(exercise, decision_attrs(%{step_number: 2, option_id: "opt_2"}))

      fetched = Crisis.get_exercise_with_decisions(exercise.id)
      assert length(fetched.decisions) == 3
      step_numbers = Enum.map(fetched.decisions, & &1.step_number)
      assert step_numbers == [1, 2, 3]
    end
  end

  # ---------------------------------------------------------------------------
  # Decision Operations
  # ---------------------------------------------------------------------------

  describe "record_decision/2" do
    test "records a decision with full attributes" do
      template = create_template!()
      exercise = create_exercise!(unique_user_id(), template)

      attrs =
        decision_attrs(%{
          step_number: 1,
          option_id: "hn_1_calm",
          option_text: "Introduce yourself calmly and establish rapport",
          risk_level: "low",
          consequence_type: "success",
          consequence_text: "The suspect pauses and listens.",
          impact: "positive",
          score_impact: 10.0,
          trust_delta: 15.0,
          response_time_ms: 4500
        })

      assert {:ok, %Decision{} = decision} = Crisis.record_decision(exercise, attrs)
      assert decision.exercise_id == exercise.id
      assert decision.step_number == 1
      assert decision.option_id == "hn_1_calm"
      assert decision.risk_level == "low"
      assert decision.score_impact == 10.0
      assert decision.trust_delta == 15.0
      assert decision.decided_at != nil
    end

    test "auto-assigns decided_at when not provided" do
      template = create_template!()
      exercise = create_exercise!(unique_user_id(), template)

      {:ok, decision} = Crisis.record_decision(exercise, decision_attrs(%{option_id: "opt_auto"}))

      assert %DateTime{} = decision.decided_at
    end

    test "returns error when required decision fields are missing" do
      template = create_template!()
      exercise = create_exercise!(unique_user_id(), template)

      # Only exercise_id is set by record_decision; step_number and option_id still missing
      assert {:error, changeset} = Crisis.record_decision(exercise, %{})
      errors = errors_on(changeset)
      assert errors[:step_number]
      assert errors[:option_id]
    end
  end

  describe "list_decisions/1" do
    test "returns decisions ordered by step_number" do
      template = create_template!()
      exercise = create_exercise!(unique_user_id(), template)

      {:ok, _} =
        Crisis.record_decision(exercise, decision_attrs(%{step_number: 2, option_id: "opt_2"}))

      {:ok, _} =
        Crisis.record_decision(exercise, decision_attrs(%{step_number: 1, option_id: "opt_1"}))

      {:ok, _} =
        Crisis.record_decision(exercise, decision_attrs(%{step_number: 3, option_id: "opt_3"}))

      decisions = Crisis.list_decisions(exercise.id)
      assert length(decisions) == 3
      assert Enum.map(decisions, & &1.step_number) == [1, 2, 3]
    end

    test "returns empty list for exercise with no decisions" do
      template = create_template!()
      exercise = create_exercise!(unique_user_id(), template)

      assert Crisis.list_decisions(exercise.id) == []
    end
  end

  # ---------------------------------------------------------------------------
  # Progress Operations
  # ---------------------------------------------------------------------------

  describe "get_or_create_progress/1" do
    test "creates new progress for a new user" do
      user_id = unique_user_id()

      assert {:ok, %UserProgress{} = progress} = Crisis.get_or_create_progress(user_id)
      assert progress.user_id == user_id
      assert progress.total_points == 0
      assert progress.completed_scenarios == 0
      assert progress.level == 1
      assert progress.experience_points == 0
      assert progress.scenario_scores == %{}
      assert progress.scenario_attempts == %{}
    end

    test "returns existing progress on subsequent calls (idempotent)" do
      user_id = unique_user_id()

      {:ok, first} = Crisis.get_or_create_progress(user_id)
      {:ok, second} = Crisis.get_or_create_progress(user_id)

      assert first.id == second.id
    end
  end

  describe "update_progress/3" do
    test "increments completed_scenarios and adds points" do
      user_id = unique_user_id()

      {:ok, progress} = Crisis.update_progress(user_id, "hostage_negotiation", 80.0)
      assert progress.completed_scenarios == 1
      assert progress.total_points == 80
      assert progress.experience_points == 80
    end

    test "tracks best score per scenario type" do
      user_id = unique_user_id()

      {:ok, _} = Crisis.update_progress(user_id, "hostage_negotiation", 60.0)
      {:ok, progress} = Crisis.update_progress(user_id, "hostage_negotiation", 90.0)

      assert Map.get(progress.scenario_scores, "hostage_negotiation") == 90.0
    end

    test "does not overwrite higher best score with lower score" do
      user_id = unique_user_id()

      {:ok, _} = Crisis.update_progress(user_id, "hostage_negotiation", 90.0)
      {:ok, progress} = Crisis.update_progress(user_id, "hostage_negotiation", 50.0)

      assert Map.get(progress.scenario_scores, "hostage_negotiation") == 90.0
    end

    test "increments attempt count per scenario type" do
      user_id = unique_user_id()

      {:ok, _} = Crisis.update_progress(user_id, "cyber_attack", 40.0)
      {:ok, _} = Crisis.update_progress(user_id, "cyber_attack", 60.0)
      {:ok, progress} = Crisis.update_progress(user_id, "cyber_attack", 80.0)

      assert Map.get(progress.scenario_attempts, "cyber_attack") == 3
    end

    test "tracks multiple scenario types independently" do
      user_id = unique_user_id()

      {:ok, _} = Crisis.update_progress(user_id, "hostage_negotiation", 70.0)
      {:ok, progress} = Crisis.update_progress(user_id, "cyber_attack", 55.0)

      assert Map.get(progress.scenario_scores, "hostage_negotiation") == 70.0
      assert Map.get(progress.scenario_scores, "cyber_attack") == 55.0
      assert progress.completed_scenarios == 2
    end

    test "updates level based on experience points" do
      user_id = unique_user_id()

      # Level formula: trunc(sqrt(xp / 50)) + 1
      # 200 xp => trunc(sqrt(4)) + 1 = 3
      {:ok, progress} = Crisis.update_progress(user_id, "type_a", 200.0)
      assert progress.level >= 2
    end

    test "sets last_activity_at" do
      user_id = unique_user_id()

      {:ok, progress} = Crisis.update_progress(user_id, "type_a", 50.0)
      assert %DateTime{} = progress.last_activity_at
    end
  end

  describe "get_leaderboard/1" do
    test "returns users ordered by total_points descending" do
      user_a = unique_user_id()
      user_b = unique_user_id()
      user_c = unique_user_id()

      {:ok, _} = Crisis.update_progress(user_a, "type_a", 100.0)
      {:ok, _} = Crisis.update_progress(user_b, "type_a", 300.0)
      {:ok, _} = Crisis.update_progress(user_c, "type_a", 200.0)

      leaderboard = Crisis.get_leaderboard(3)
      points = Enum.map(leaderboard, & &1.total_points)

      # Should be in descending order
      assert points == Enum.sort(points, :desc)
    end

    test "respects limit parameter" do
      for _ <- 1..5 do
        {:ok, _} = Crisis.update_progress(unique_user_id(), "type_a", 50.0)
      end

      leaderboard = Crisis.get_leaderboard(2)
      assert length(leaderboard) == 2
    end
  end

  # ---------------------------------------------------------------------------
  # Badge Operations
  # ---------------------------------------------------------------------------

  describe "award_badge/3" do
    test "awards a badge to a user" do
      user_id = unique_user_id()

      assert {:ok, %UserBadge{} = badge} =
               Crisis.award_badge(user_id, "test_badge", %{
                 badge_name: "Test Badge",
                 badge_description: "A test badge",
                 badge_icon: "star",
                 points_awarded: 100
               })

      assert badge.user_id == user_id
      assert badge.badge_id == "test_badge"
      assert badge.badge_name == "Test Badge"
      assert badge.points_awarded == 100
      assert %DateTime{} = badge.earned_at
    end

    test "prevents duplicate badge awards for same user and badge_id" do
      user_id = unique_user_id()
      badge_attrs = %{badge_name: "Unique Badge"}

      {:ok, _} = Crisis.award_badge(user_id, "unique_badge", badge_attrs)
      assert {:error, changeset} = Crisis.award_badge(user_id, "unique_badge", badge_attrs)
      errors = errors_on(changeset)
      assert errors[:user_id] || errors[:badge_id]
    end

    test "allows same badge_id for different users" do
      user_a = unique_user_id()
      user_b = unique_user_id()
      badge_attrs = %{badge_name: "Shared Badge"}

      assert {:ok, _} = Crisis.award_badge(user_a, "shared_badge", badge_attrs)
      assert {:ok, _} = Crisis.award_badge(user_b, "shared_badge", badge_attrs)
    end
  end

  describe "list_user_badges/1" do
    test "returns badges for a user ordered by earned_at descending" do
      user_id = unique_user_id()

      {:ok, _} =
        Crisis.award_badge(user_id, "badge_1", %{
          badge_name: "Badge 1",
          earned_at: ~U[2026-01-01 00:00:00Z]
        })

      {:ok, _} =
        Crisis.award_badge(user_id, "badge_2", %{
          badge_name: "Badge 2",
          earned_at: ~U[2026-03-01 00:00:00Z]
        })

      {:ok, _} =
        Crisis.award_badge(user_id, "badge_3", %{
          badge_name: "Badge 3",
          earned_at: ~U[2026-02-01 00:00:00Z]
        })

      badges = Crisis.list_user_badges(user_id)
      assert length(badges) == 3

      earned_ats = Enum.map(badges, & &1.earned_at)
      assert earned_ats == Enum.sort(earned_ats, {:desc, DateTime})
    end

    test "returns empty list for user with no badges" do
      assert Crisis.list_user_badges(unique_user_id()) == []
    end

    test "does not return badges for other users" do
      user_a = unique_user_id()
      user_b = unique_user_id()

      {:ok, _} = Crisis.award_badge(user_a, "badge_a", %{badge_name: "A's Badge"})
      {:ok, _} = Crisis.award_badge(user_b, "badge_b", %{badge_name: "B's Badge"})

      badges_a = Crisis.list_user_badges(user_a)
      assert length(badges_a) == 1
      assert hd(badges_a).badge_id == "badge_a"
    end
  end

  describe "check_and_award_badges/2" do
    test "awards first_responder badge after first completion" do
      user_id = unique_user_id()
      {:ok, progress} = Crisis.update_progress(user_id, "hostage_negotiation", 50.0)

      badges = Crisis.check_and_award_badges(user_id, progress)

      badge_ids = Enum.map(badges, & &1.badge_id)
      assert "first_responder" in badge_ids
    end

    test "does not re-award already earned badges" do
      user_id = unique_user_id()
      {:ok, progress} = Crisis.update_progress(user_id, "hostage_negotiation", 50.0)

      # First check awards badges
      first_badges = Crisis.check_and_award_badges(user_id, progress)
      assert length(first_badges) > 0

      # Second check should not re-award
      second_badges = Crisis.check_and_award_badges(user_id, progress)
      first_ids = MapSet.new(first_badges, & &1.badge_id)
      second_ids = MapSet.new(second_badges, & &1.badge_id)
      assert MapSet.disjoint?(first_ids, second_ids)
    end

    test "awards perfect_score badge for score >= 95" do
      user_id = unique_user_id()
      {:ok, progress} = Crisis.update_progress(user_id, "hostage_negotiation", 96.0)

      badges = Crisis.check_and_award_badges(user_id, progress)
      badge_ids = Enum.map(badges, & &1.badge_id)
      assert "perfect_score" in badge_ids
    end

    test "awards multi_domain badge for 3+ scenario types" do
      user_id = unique_user_id()
      {:ok, _} = Crisis.update_progress(user_id, "type_a", 50.0)
      {:ok, _} = Crisis.update_progress(user_id, "type_b", 50.0)
      {:ok, progress} = Crisis.update_progress(user_id, "type_c", 50.0)

      badges = Crisis.check_and_award_badges(user_id, progress)
      badge_ids = Enum.map(badges, & &1.badge_id)
      assert "multi_domain" in badge_ids
    end
  end

  # ---------------------------------------------------------------------------
  # Replay Operations
  # ---------------------------------------------------------------------------

  describe "create_replay/2" do
    test "creates a replay with timeline and analysis" do
      template = create_template!()
      exercise = create_exercise!(unique_user_id(), template)

      {:ok, _} =
        Crisis.record_decision(
          exercise,
          decision_attrs(%{
            step_number: 1,
            option_id: "opt_1",
            risk_level: "low",
            impact: "positive",
            score_impact: 10.0,
            trust_delta: 5.0,
            response_time_ms: 3000
          })
        )

      {:ok, _} =
        Crisis.record_decision(
          exercise,
          decision_attrs(%{
            step_number: 2,
            option_id: "opt_2",
            risk_level: "medium",
            impact: "neutral",
            score_impact: 5.0,
            trust_delta: -2.0,
            response_time_ms: 5000
          })
        )

      decisions = Crisis.list_decisions(exercise.id)

      assert {:ok, %Replay{} = replay} = Crisis.create_replay(exercise.id, decisions)
      assert replay.exercise_id == exercise.id
      assert length(replay.decisions) == 2
      assert length(replay.timeline) == 2
      # analysis has atom keys when returned directly from insert (not reloaded from DB)
      assert replay.analysis[:total_decisions] == 2
      assert replay.analysis[:average_response_time_ms] == 4000
      assert replay.analysis[:total_score_impact] == 15.0
      assert replay.generated_at != nil
    end
  end

  describe "get_replay/1" do
    test "returns replay for exercise" do
      template = create_template!()
      exercise = create_exercise!(unique_user_id(), template)

      {:ok, _} =
        Crisis.record_decision(exercise, decision_attrs(%{step_number: 1, option_id: "opt_1"}))

      decisions = Crisis.list_decisions(exercise.id)
      {:ok, replay} = Crisis.create_replay(exercise.id, decisions)

      fetched = Crisis.get_replay(exercise.id)
      assert fetched.id == replay.id
    end

    test "returns nil when no replay exists" do
      assert is_nil(Crisis.get_replay(Ecto.UUID.generate()))
    end
  end

  # ---------------------------------------------------------------------------
  # Seed Templates
  # ---------------------------------------------------------------------------

  describe "seed_default_templates/0" do
    test "seeds default templates" do
      assert {:ok, templates} = Crisis.seed_default_templates()
      assert length(templates) >= 9

      slugs = Enum.map(templates, & &1.slug)
      assert "hostage-negotiation" in slugs
      assert "suicide-intervention" in slugs
      assert "active-shooter" in slugs
      assert "emergency-response" in slugs
      assert "chemical-incident" in slugs
      assert "natural-disaster" in slugs
      assert "cyber-attack" in slugs
      assert "infrastructure-failure" in slugs
      assert "public-health" in slugs
    end

    test "is idempotent - running twice does not duplicate templates" do
      {:ok, first_batch} = Crisis.seed_default_templates()
      {:ok, second_batch} = Crisis.seed_default_templates()

      first_ids = Enum.map(first_batch, & &1.id) |> Enum.sort()
      second_ids = Enum.map(second_batch, & &1.id) |> Enum.sort()

      assert first_ids == second_ids
    end

    test "seeded templates have valid attributes" do
      {:ok, templates} = Crisis.seed_default_templates()

      valid_categories =
        ~w(negotiation emergency psychological training law_enforcement domestic community)

      for template <- templates do
        assert template.slug != nil
        assert template.name != nil
        assert template.category in valid_categories
        assert template.scenario_type != nil
        assert template.total_steps > 0
        assert template.briefing != nil
        assert String.length(template.briefing) > 10
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Edge Cases
  # ---------------------------------------------------------------------------

  describe "edge cases" do
    test "start_exercise with template sets state_data from template" do
      template =
        create_template!(%{
          briefing: "Custom briefing",
          objectives: [%{description: "Custom objective"}],
          rules: [%{description: "Custom rule"}],
          total_steps: 7,
          time_limit_seconds: 600
        })

      {:ok, exercise} = Crisis.start_exercise(unique_user_id(), template.id)

      # state_data has atom keys when returned directly from insert (not reloaded from DB)
      assert exercise.state_data[:briefing] == "Custom briefing"
      assert exercise.state_data[:total_steps] == 7
      assert exercise.state_data[:time_limit_seconds] == 600
      assert length(exercise.state_data[:objectives]) == 1
      assert length(exercise.state_data[:rules]) == 1
    end

    test "multiple exercises can reference the same template" do
      template = create_template!()
      user_id = unique_user_id()

      {:ok, ex1} = Crisis.start_exercise(user_id, template.id)
      {:ok, ex2} = Crisis.start_exercise(user_id, template.id)

      assert ex1.id != ex2.id
      assert ex1.template_id == ex2.template_id
    end

    test "record_decision preserves custom decided_at" do
      template = create_template!()
      exercise = create_exercise!(unique_user_id(), template)
      custom_time = ~U[2026-01-15 10:30:00Z]

      {:ok, decision} =
        Crisis.record_decision(
          exercise,
          decision_attrs(%{option_id: "opt_custom", decided_at: custom_time})
        )

      assert decision.decided_at == custom_time
    end
  end
end
