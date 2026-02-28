defmodule PrismaticTestVersioning.EnforcementTest do
  use ExUnit.Case, async: false

  alias PrismaticTestVersioning.Enforcement

  setup do
    # Clear enforcement state before each test
    Enforcement.clear()
    :ok
  end

  describe "record_result/3" do
    test "records passing result" do
      assert :ok = Enforcement.record_result("test-001", :pass, %{duration_ms: 100})
    end

    test "records failing result" do
      assert :ok = Enforcement.record_result("test-001", :fail, %{
        error: "assertion failed",
        duration_ms: 50
      })
    end

    test "records skipped result" do
      assert :ok = Enforcement.record_result("test-001", :skip, %{
        reason: "precondition not met"
      })
    end

    test "records error result" do
      assert :ok = Enforcement.record_result("test-001", :error, %{
        error: "timeout",
        duration_ms: 30000
      })
    end

    test "rejects invalid status" do
      assert_raise ArgumentError, ~r/Invalid status/, fn ->
        Enforcement.record_result("test-001", :invalid, %{})
      end
    end

    test "records multiple results for same fixture" do
      Enforcement.record_result("test-001", :pass, %{run: 1})
      Enforcement.record_result("test-001", :fail, %{run: 2})
      Enforcement.record_result("test-001", :pass, %{run: 3})

      results = Enforcement.get_fixture_results("test-001")
      assert length(results) == 3
    end
  end

  describe "summary/0" do
    test "returns empty summary initially" do
      {:ok, summary} = Enforcement.summary()

      assert summary.total == 0
      assert summary.passed == 0
      assert summary.failed == 0
    end

    test "returns accurate counts" do
      Enforcement.record_result("test-001", :pass, %{})
      Enforcement.record_result("test-002", :pass, %{})
      Enforcement.record_result("test-003", :fail, %{})
      Enforcement.record_result("test-004", :skip, %{})
      Enforcement.record_result("test-005", :error, %{})

      {:ok, summary} = Enforcement.summary()

      assert summary.total == 5
      assert summary.passed == 2
      assert summary.failed == 1
      assert summary.skipped == 1
      assert summary.errors == 1
    end

    test "calculates pass rate" do
      Enforcement.record_result("test-001", :pass, %{})
      Enforcement.record_result("test-002", :pass, %{})
      Enforcement.record_result("test-003", :pass, %{})
      Enforcement.record_result("test-004", :fail, %{})

      {:ok, summary} = Enforcement.summary()

      assert summary.pass_rate == 0.75
    end
  end

  describe "get_fixture_results/1" do
    test "returns results for fixture" do
      Enforcement.record_result("test-001", :pass, %{detail: "first"})
      Enforcement.record_result("test-002", :fail, %{})
      Enforcement.record_result("test-001", :pass, %{detail: "second"})

      results = Enforcement.get_fixture_results("test-001")

      assert length(results) == 2
      assert Enum.all?(results, &(&1.fixture_id == "test-001"))
    end

    test "returns empty list for non-existent fixture" do
      results = Enforcement.get_fixture_results("non-existent")

      assert results == []
    end
  end

  describe "all_passed?/0" do
    test "returns true when all pass" do
      Enforcement.record_result("test-001", :pass, %{})
      Enforcement.record_result("test-002", :pass, %{})
      Enforcement.record_result("test-003", :skip, %{})

      assert Enforcement.all_passed?() == true
    end

    test "returns false when any fail" do
      Enforcement.record_result("test-001", :pass, %{})
      Enforcement.record_result("test-002", :fail, %{})

      assert Enforcement.all_passed?() == false
    end

    test "returns false when any error" do
      Enforcement.record_result("test-001", :pass, %{})
      Enforcement.record_result("test-002", :error, %{})

      assert Enforcement.all_passed?() == false
    end
  end

  describe "get_failures/0" do
    test "returns only failures" do
      Enforcement.record_result("test-001", :pass, %{})
      Enforcement.record_result("test-002", :fail, %{reason: "timeout"})
      Enforcement.record_result("test-003", :error, %{reason: "crash"})
      Enforcement.record_result("test-004", :skip, %{})

      failures = Enforcement.get_failures()

      assert length(failures) == 2
      assert Enum.all?(failures, &(&1.status in [:fail, :error]))
    end

    test "returns empty list when no failures" do
      Enforcement.record_result("test-001", :pass, %{})
      Enforcement.record_result("test-002", :pass, %{})

      failures = Enforcement.get_failures()

      assert failures == []
    end
  end

  describe "detect_regressions/1" do
    test "returns empty list when no history" do
      Enforcement.record_result("test-001", :pass, %{})

      {:ok, regressions} = Enforcement.detect_regressions("v1")

      assert regressions == []
    end

    # Note: Full regression detection tests would require mocking history
    # or actually persisting and loading historical data
  end

  describe "clear/0" do
    test "clears all results" do
      Enforcement.record_result("test-001", :pass, %{})
      Enforcement.record_result("test-002", :fail, %{})

      Enforcement.clear()

      {:ok, summary} = Enforcement.summary()
      assert summary.total == 0
    end
  end
end
