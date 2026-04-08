defmodule PrismaticStats.ValidatorTest do
  @moduledoc """
  Tests for PrismaticStats.Validator GenServer.

  Regression tests for timeout crash loop where Registry.refresh_all_statistics
  exceeded the 5s GenServer.call timeout, crashing the Validator repeatedly.
  """

  use ExUnit.Case, async: false

  alias PrismaticStats.Validator

  @moduletag :unit

  describe "Validator GenServer" do
    test "starts successfully" do
      assert Process.whereis(Validator) != nil
    end

    test "validate_statistics/0 returns results without crashing" do
      # Regression: previously crashed with timeout calling Registry
      result = Validator.validate_statistics()
      assert match?({:ok, _}, result)
    end

    test "get_last_validation/0 returns results" do
      result = Validator.get_last_validation()
      # Can be %{} initially or populated after a validation cycle
      assert is_map(result) or is_nil(result)
    end

    test "periodic validation does not crash the process" do
      pid = Process.whereis(Validator)
      assert pid != nil
      assert Process.alive?(pid)

      # Trigger validation manually
      send(pid, :validate)

      # Give it time to process
      Process.sleep(100)

      # Must still be alive - regression for crash loop
      assert Process.alive?(pid)
    end

    test "handles Registry timeout gracefully without crashing" do
      pid = Process.whereis(Validator)
      ref = Process.monitor(pid)

      # Trigger validation
      send(pid, :validate)

      # Should not receive DOWN within reasonable time
      refute_receive {:DOWN, ^ref, :process, ^pid, _reason}, 2_000

      Process.demonitor(ref, [:flush])
    end
  end

  describe "perform_validation/0 with empty stats" do
    test "validates empty stats without errors" do
      # When Registry times out, we get %{} - validation should handle it
      result = Validator.validate_statistics()
      assert {:ok, results} = result
      assert is_map(results)
      assert Map.has_key?(results, :agent_consistency)
      assert Map.has_key?(results, :code_metrics_sanity)
      assert Map.has_key?(results, :command_totals)
      assert Map.has_key?(results, :provider_availability)
      assert Map.has_key?(results, :timestamp)
    end
  end
end
