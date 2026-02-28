defmodule PrismaticAcademyTest do
  use ExUnit.Case
  doctest PrismaticAcademy

  test "list_cases returns ok tuple" do
    {:ok, cases} = PrismaticAcademy.list_cases()
    assert is_list(cases)
  end

  # Exercise API tests

  describe "list_exercises/1" do
    test "returns exercises for known case" do
      {:ok, exercises} = PrismaticAcademy.list_exercises("osint-signal-synthesis")
      assert length(exercises) == 4
    end

    test "returns empty list for unknown case" do
      {:ok, exercises} = PrismaticAcademy.list_exercises("nonexistent")
      assert exercises == []
    end
  end

  describe "get_exercise/1" do
    test "returns exercise by id" do
      {:ok, exercise} = PrismaticAcademy.get_exercise("osint-ex-1-whois")
      assert exercise.title == "WHOIS Domain Analysis"
    end

    test "returns error for unknown exercise" do
      assert {:error, :not_found} = PrismaticAcademy.get_exercise("fake")
    end
  end

  describe "total_points/1" do
    test "returns total points for osint case" do
      {:ok, points} = PrismaticAcademy.total_points("osint-signal-synthesis")
      assert points == 100
    end

    test "returns 0 for unknown case" do
      {:ok, points} = PrismaticAcademy.total_points("nonexistent")
      assert points == 0
    end
  end

  # Badge API tests

  describe "list_badges/0" do
    test "returns all badges" do
      {:ok, badges} = PrismaticAcademy.list_badges()
      assert length(badges) > 0
    end
  end

  describe "user_badges/1" do
    test "returns list for any user" do
      {:ok, badges} = PrismaticAcademy.user_badges("test-facade-user")
      assert is_list(badges)
    end
  end

  describe "check_badge_eligibility/2" do
    test "returns eligible badges" do
      progress = %{
        completed_cases: ["osint-signal-synthesis"],
        exercise_scores: %{"osint-ex-1-whois" => 15},
        total_points: 50
      }

      {:ok, eligible} = PrismaticAcademy.check_badge_eligibility("facade-user", progress)
      assert is_list(eligible)
      assert length(eligible) > 0
    end

    test "returns empty for no progress" do
      progress = %{completed_cases: [], exercise_scores: %{}, total_points: 0}
      {:ok, eligible} = PrismaticAcademy.check_badge_eligibility("no-progress", progress)
      assert eligible == []
    end
  end
end
