defmodule Prismatic.Singularity.RemediationRegistryTest do
  use ExUnit.Case, async: false

  alias Prismatic.Singularity.RemediationRegistry

  describe "stats/0" do
    test "returns remediation statistics" do
      {:ok, stats} = RemediationRegistry.stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :registered_fixes)
      assert Map.has_key?(stats, :total_executions)
      assert Map.has_key?(stats, :success_rate)
      assert is_number(stats.success_rate)
    end
  end

  describe "register_fix/4 and list_fixes/0" do
    test "registers and lists a fix" do
      pattern = "TestModule:remed_test_#{System.unique_integer([:positive])}"
      :ok = RemediationRegistry.register_fix(pattern, :log_and_monitor, %{}, "test fix")

      {:ok, fixes} = RemediationRegistry.list_fixes()
      assert is_list(fixes)

      found = Enum.find(fixes, fn f -> f.pattern_key == pattern end)
      assert found != nil
      assert found.action == :log_and_monitor
      assert found.executions == 0
    end
  end

  describe "unregister_fix/1" do
    test "removes a registered fix" do
      pattern = "TestModule:unreg_test_#{System.unique_integer([:positive])}"
      :ok = RemediationRegistry.register_fix(pattern, :log_and_monitor)
      :ok = RemediationRegistry.unregister_fix(pattern)

      {:ok, fixes} = RemediationRegistry.list_fixes()
      refute Enum.any?(fixes, fn f -> f.pattern_key == pattern end)
    end
  end

  describe "lookup/1" do
    test "finds a registered fix" do
      pattern = "TestModule:lookup_test_#{System.unique_integer([:positive])}"
      :ok = RemediationRegistry.register_fix(pattern, :restart_process, %{process_name: :test})

      {:ok, fix} = RemediationRegistry.lookup(pattern)
      assert fix.pattern_key == pattern
      assert fix.action == :restart_process
    end

    test "returns not_found for unknown patterns" do
      assert {:error, :not_found} = RemediationRegistry.lookup("nonexistent:xyz")
    end
  end
end

defmodule Prismatic.Singularity.LessonsLearnedTest do
  use ExUnit.Case, async: false

  alias Prismatic.Singularity.LessonsLearned

  describe "record/4 and list/0" do
    test "records and lists a lesson" do
      pattern = "TestModule:lesson_#{System.unique_integer([:positive])}"
      :ok = LessonsLearned.record(pattern, :log_and_monitor, :success, %{test: true})

      # record/4 is async (cast), wait for processing
      Process.sleep(200)

      {:ok, lessons} = LessonsLearned.list()
      assert is_list(lessons)

      found = Enum.find(lessons, fn l -> l.pattern_key == pattern end)
      assert found != nil
      assert found.action == :log_and_monitor
      assert found.status == :success
    end
  end

  describe "for_pattern/1" do
    test "returns lessons for a specific pattern" do
      pattern = "TestModule:forpat_#{System.unique_integer([:positive])}"
      :ok = LessonsLearned.record(pattern, :restart_process, :success)
      :ok = LessonsLearned.record(pattern, :restart_process, :failure)

      # record/4 is async (cast), wait for processing
      Process.sleep(200)

      {:ok, lessons} = LessonsLearned.for_pattern(pattern)
      assert length(lessons) == 2
    end

    test "returns empty list for unknown patterns" do
      {:ok, lessons} =
        LessonsLearned.for_pattern("nonexistent:xyz_#{System.unique_integer([:positive])}")

      assert lessons == []
    end
  end

  describe "recommendations/0" do
    test "returns a list of recommendations" do
      {:ok, recs} = LessonsLearned.recommendations()
      assert is_list(recs)
    end
  end
end
