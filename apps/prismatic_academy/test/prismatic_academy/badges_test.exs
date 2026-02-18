defmodule PrismaticAcademy.BadgesTest do
  use ExUnit.Case, async: false

  alias PrismaticAcademy.Badges

  # Clean up ETS between tests to avoid cross-test contamination
  setup do
    case :ets.whereis(:prismatic_academy_badges) do
      :undefined -> :ok
      _ref -> :ets.delete_all_objects(:prismatic_academy_badges)
    end

    :ok
  end

  describe "list_badges/0" do
    test "returns all badge definitions" do
      badges = Badges.list_badges()
      assert length(badges) > 0
      assert is_list(badges)
    end

    test "all badges have required fields" do
      badges = Badges.list_badges()

      for badge <- badges do
        assert is_binary(badge.id)
        assert is_binary(badge.name)
        assert is_binary(badge.description)
        assert badge.tier in [:bronze, :silver, :gold, :platinum]

        assert badge.category in [
                 :case_completion,
                 :exercise_mastery,
                 :skill_domain,
                 :streak,
                 :speed
               ]

        assert is_binary(badge.icon)
        assert is_map(badge.criteria)
        assert is_integer(badge.points) and badge.points > 0
      end
    end

    test "all badges have unique IDs" do
      badges = Badges.list_badges()
      ids = Enum.map(badges, & &1.id)
      assert length(ids) == length(Enum.uniq(ids))
    end
  end

  describe "get_badge/1" do
    test "returns badge by known ID" do
      {:ok, badge} = Badges.get_badge("osint-analyst-bronze")
      assert badge.name == "OSINT Analyst"
      assert badge.tier == :bronze
      assert badge.category == :case_completion
    end

    test "returns error for unknown badge" do
      assert {:error, :not_found} = Badges.get_badge("nonexistent-badge")
    end
  end

  describe "award_badge/3" do
    test "awards a badge to a user" do
      {:ok, award} = Badges.award_badge("test-user-1", "osint-analyst-bronze", %{case: "osint"})

      assert award.badge_id == "osint-analyst-bronze"
      assert award.user_id == "test-user-1"
      assert %DateTime{} = award.earned_at
      assert award.context == %{case: "osint"}
    end

    test "is idempotent - returns same award on re-award" do
      {:ok, first} = Badges.award_badge("test-user-2", "first-exercise-bronze")
      {:ok, second} = Badges.award_badge("test-user-2", "first-exercise-bronze")

      assert first.earned_at == second.earned_at
      assert first.badge_id == second.badge_id
    end

    test "returns error for nonexistent badge" do
      assert {:error, :badge_not_found} = Badges.award_badge("test-user-3", "fake-badge")
    end

    test "default context is empty map" do
      {:ok, award} = Badges.award_badge("test-user-4", "centurion-silver")
      assert award.context == %{}
    end
  end

  describe "user_badges/1" do
    test "returns empty list for user with no badges" do
      assert Badges.user_badges("no-badges-user") == []
    end

    test "returns awarded badges for a user" do
      {:ok, _} = Badges.award_badge("badge-user-1", "osint-analyst-bronze")
      {:ok, _} = Badges.award_badge("badge-user-1", "first-exercise-bronze")

      badges = Badges.user_badges("badge-user-1")
      assert length(badges) == 2
      badge_ids = Enum.map(badges, & &1.badge_id)
      assert "osint-analyst-bronze" in badge_ids
      assert "first-exercise-bronze" in badge_ids
    end

    test "returns badges sorted by earned_at descending" do
      {:ok, _} = Badges.award_badge("badge-user-2", "first-exercise-bronze")
      # Small delay to ensure different timestamps
      Process.sleep(10)
      {:ok, _} = Badges.award_badge("badge-user-2", "centurion-silver")

      badges = Badges.user_badges("badge-user-2")
      assert length(badges) == 2
      [first, second] = badges
      assert DateTime.compare(first.earned_at, second.earned_at) in [:gt, :eq]
    end

    test "does not return other users badges" do
      {:ok, _} = Badges.award_badge("user-a", "osint-analyst-bronze")
      {:ok, _} = Badges.award_badge("user-b", "first-exercise-bronze")

      user_a_badges = Badges.user_badges("user-a")
      assert length(user_a_badges) == 1
      assert hd(user_a_badges).badge_id == "osint-analyst-bronze"
    end
  end

  describe "check_eligibility/2" do
    test "returns badges user qualifies for" do
      progress = %{
        completed_cases: ["osint-signal-synthesis"],
        exercise_scores: %{"osint-ex-1-whois" => 15},
        total_points: 50
      }

      eligible = Badges.check_eligibility("eligible-user-1", progress)
      eligible_ids = Enum.map(eligible, & &1.id)

      assert "osint-analyst-bronze" in eligible_ids
      assert "first-exercise-bronze" in eligible_ids
    end

    test "excludes already-earned badges" do
      {:ok, _} = Badges.award_badge("eligible-user-2", "osint-analyst-bronze")

      progress = %{
        completed_cases: ["osint-signal-synthesis"],
        exercise_scores: %{"osint-ex-1-whois" => 15},
        total_points: 50
      }

      eligible = Badges.check_eligibility("eligible-user-2", progress)
      eligible_ids = Enum.map(eligible, & &1.id)

      refute "osint-analyst-bronze" in eligible_ids
    end

    test "returns empty list when no criteria met" do
      progress = %{
        completed_cases: [],
        exercise_scores: %{},
        total_points: 0
      }

      eligible = Badges.check_eligibility("eligible-user-3", progress)
      assert eligible == []
    end

    test "multi-domain analyst requires 2 completed cases" do
      progress = %{
        completed_cases: ["osint-signal-synthesis", "security-assessment-partial-data"],
        exercise_scores: %{},
        total_points: 0
      }

      eligible = Badges.check_eligibility("eligible-user-4", progress)
      eligible_ids = Enum.map(eligible, & &1.id)

      assert "multi-domain-analyst-silver" in eligible_ids
    end

    test "platform master requires 3 completed cases" do
      progress = %{
        completed_cases: [
          "osint-signal-synthesis",
          "security-assessment-partial-data",
          "quality-velocity-tradeoffs"
        ],
        exercise_scores: %{},
        total_points: 0
      }

      eligible = Badges.check_eligibility("eligible-user-5", progress)
      eligible_ids = Enum.map(eligible, & &1.id)

      assert "platform-master-gold" in eligible_ids
    end

    test "centurion badge requires 100 total points" do
      progress = %{
        completed_cases: [],
        exercise_scores: %{},
        total_points: 100
      }

      eligible = Badges.check_eligibility("eligible-user-6", progress)
      eligible_ids = Enum.map(eligible, & &1.id)

      assert "centurion-silver" in eligible_ids
    end
  end

  describe "auto_award/2" do
    test "awards all eligible badges" do
      progress = %{
        completed_cases: ["osint-signal-synthesis"],
        exercise_scores: %{"osint-ex-1-whois" => 15},
        total_points: 100
      }

      awarded = Badges.auto_award("auto-user-1", progress)
      assert length(awarded) > 0

      awarded_ids = Enum.map(awarded, & &1.badge_id)
      assert "osint-analyst-bronze" in awarded_ids
      assert "first-exercise-bronze" in awarded_ids
      assert "centurion-silver" in awarded_ids
    end

    test "returns empty list when no badges earned" do
      progress = %{
        completed_cases: [],
        exercise_scores: %{},
        total_points: 0
      }

      awarded = Badges.auto_award("auto-user-2", progress)
      assert awarded == []
    end

    test "does not duplicate awards on repeated calls" do
      progress = %{
        completed_cases: ["osint-signal-synthesis"],
        exercise_scores: %{},
        total_points: 0
      }

      first_awards = Badges.auto_award("auto-user-3", progress)
      assert length(first_awards) > 0

      second_awards = Badges.auto_award("auto-user-3", progress)
      assert second_awards == []
    end
  end
end
