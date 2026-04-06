defmodule PrismaticCrisisIntelligence.IntelligenceStreamTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Tests for PrismaticCrisisIntelligence.IntelligenceStream.

  Tests the struct definition and module-level constants without starting
  the GenServer (which depends on external registries).
  """

  alias PrismaticCrisisIntelligence.IntelligenceStream

  describe "struct" do
    test "creates struct with default nil fields" do
      stream = %IntelligenceStream{}

      assert is_nil(stream.stream_id)
      assert is_nil(stream.active_sources)
      assert is_nil(stream.feed_patterns)
      assert is_nil(stream.threat_indicators)
      assert is_nil(stream.pattern_buffer)
      assert is_nil(stream.crisis_thresholds)
    end

    test "creates struct with provided values" do
      stream = %IntelligenceStream{
        stream_id: "test-stream",
        active_sources: ["source-1", "source-2"],
        threat_indicators: %{level: :low}
      }

      assert stream.stream_id == "test-stream"
      assert length(stream.active_sources) == 2
      assert stream.threat_indicators.level == :low
    end
  end

  describe "module definition" do
    test "exports expected public functions" do
      assert function_exported?(IntelligenceStream, :start_link, 1)
      assert function_exported?(IntelligenceStream, :subscribe, 1)
      assert function_exported?(IntelligenceStream, :trigger_scan, 1)
      assert function_exported?(IntelligenceStream, :trigger_scan, 2)
      assert function_exported?(IntelligenceStream, :get_status, 0)
      assert function_exported?(IntelligenceStream, :get_threat_indicators, 0)
    end
  end
end
