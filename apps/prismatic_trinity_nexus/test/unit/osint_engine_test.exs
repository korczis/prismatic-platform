defmodule PrismaticTrinityNexus.OSINTEngineTest do
  use ExUnit.Case, async: false

  alias PrismaticTrinityNexus.OSINTEngine

  import PrismaticTrinityNexus.TestHelpers

  describe "start_aggregation/1" do
    test "starts aggregation for valid investigation" do
      investigation = build_investigation(target: "osint-test.com", type: :domain)

      result = OSINTEngine.start_aggregation(investigation)
      assert result == :ok

      # Clean up
      OSINTEngine.stop_aggregation(investigation)
    end

    test "starts aggregation for email investigation" do
      investigation = build_investigation(
        target: "user@test.com",
        type: :email,
        sources: ["haveibeenpwned", "hunter_io"]
      )

      result = OSINTEngine.start_aggregation(investigation)
      assert result == :ok

      OSINTEngine.stop_aggregation(investigation)
    end
  end

  describe "stop_aggregation/1" do
    test "stops aggregation for investigation" do
      investigation = build_investigation(target: "stop-test.com")
      :ok = OSINTEngine.start_aggregation(investigation)

      result = OSINTEngine.stop_aggregation(investigation)
      assert result == :ok
    end
  end

  describe "get_source_status/1" do
    test "returns source status for active investigation" do
      investigation = build_investigation(target: "status-test.com")
      :ok = OSINTEngine.start_aggregation(investigation)

      status = OSINTEngine.get_source_status(investigation.id)
      assert is_list(status)

      OSINTEngine.stop_aggregation(investigation)
    end

    test "returns empty for unknown investigation" do
      status = OSINTEngine.get_source_status("unknown-id")
      assert is_list(status)
      assert status == []
    end
  end

  describe "subscribe_results/1" do
    test "subscribes to investigation results" do
      result = OSINTEngine.subscribe_results("sub-test-id")
      assert result == :ok
    end
  end
end
