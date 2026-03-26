defmodule Prismatic.Singularity.LessonsLearnedTest do
  use ExUnit.Case, async: false

  alias Prismatic.Singularity.LessonsLearned

  describe "record/4" do
    test "records a lesson" do
      assert :ok =
               LessonsLearned.record("TestModule:test_error", :restart_process, :success, %{
                 duration_ms: 100
               })

      # Allow async cast to complete
      Process.sleep(50)
    end
  end

  describe "for_pattern/1" do
    test "returns lessons for a specific pattern" do
      pattern_key = "TestModule:pattern_test_#{System.unique_integer([:positive])}"
      LessonsLearned.record(pattern_key, :restart_process, :success, %{})
      LessonsLearned.record(pattern_key, :restart_process, :failure, %{})
      Process.sleep(100)

      {:ok, lessons} = LessonsLearned.for_pattern(pattern_key)
      assert length(lessons) == 2
      assert Enum.all?(lessons, &(&1.pattern_key == pattern_key))
    end

    test "returns empty list for unknown pattern" do
      {:ok, lessons} =
        LessonsLearned.for_pattern(
          "nonexistent_pattern_xyz_#{System.unique_integer([:positive])}"
        )

      assert lessons == []
    end
  end

  describe "list/1" do
    test "returns all recent lessons" do
      {:ok, lessons} = LessonsLearned.list(minutes: 60)
      assert is_list(lessons)
    end
  end

  describe "summary/0" do
    test "returns summary statistics" do
      {:ok, summary} = LessonsLearned.summary()

      assert Map.has_key?(summary, :total_lessons)
      assert Map.has_key?(summary, :successes)
      assert Map.has_key?(summary, :failures)
      assert Map.has_key?(summary, :unique_patterns)
      assert Map.has_key?(summary, :success_rate)
    end
  end

  describe "recommendations/0" do
    test "returns recommendations list" do
      {:ok, recs} = LessonsLearned.recommendations()
      assert is_list(recs)
    end

    test "flags patterns needing new strategy" do
      pattern_key = "FailingModule:always_fails_#{System.unique_integer([:positive])}"

      # Record multiple failures
      for _ <- 1..5 do
        LessonsLearned.record(pattern_key, :restart_process, :failure, %{})
      end

      Process.sleep(150)

      {:ok, recs} = LessonsLearned.recommendations()

      failing_recs = Enum.filter(recs, &(&1.pattern_key == pattern_key))
      assert length(failing_recs) > 0
      assert hd(failing_recs).type == :needs_new_strategy
      assert hd(failing_recs).priority == :high
    end
  end

  describe "pre_deploy_risks/0" do
    test "returns risk list" do
      {:ok, risks} = LessonsLearned.pre_deploy_risks()
      assert is_list(risks)
    end
  end
end
