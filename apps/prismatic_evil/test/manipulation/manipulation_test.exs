defmodule PrismaticEvil.Manipulation.ManipulationTest do
  @moduledoc """
  Comprehensive tests for the Manipulation domain module.
  """
  use ExUnit.Case, async: true

  alias PrismaticEvil.Manipulation
  import PrismaticEvil.TestHelpers

  describe "analyze/2" do
    test "analyzes content for manipulation patterns" do
      content = %{
        raw: sample_manipulation_text(:mixed),
        tokens: []
      }

      {:ok, result} = Manipulation.analyze(content)

      assert is_map(result)
      assert Map.has_key?(result, :patterns)
      assert Map.has_key?(result, :severity)
      assert Map.has_key?(result, :confidence)
      assert result.domain == :manipulation
    end

    test "accepts depth option" do
      content = %{raw: "Test content", tokens: []}

      {:ok, surface} = Manipulation.analyze(content, depth: :surface)
      {:ok, deep} = Manipulation.analyze(content, depth: :deep)

      assert is_float(surface.confidence)
      assert is_float(deep.confidence)
      # Deep should have higher confidence
      assert deep.confidence >= surface.confidence
    end

    test "returns severity level" do
      content = %{raw: sample_manipulation_text(:scarcity_fabrication), tokens: []}

      {:ok, result} = Manipulation.analyze(content)

      assert result.severity in [:low, :medium, :high, :critical]
    end
  end

  describe "quick_scan/1" do
    test "returns indicators list" do
      content = %{
        raw: sample_manipulation_text(:mixed),
        tokens: []
      }

      {:ok, indicators} = Manipulation.quick_scan(content)

      assert is_list(indicators)
    end
  end

  describe "analyze_discourse/2" do
    test "analyzes message discourse" do
      messages = sample_message_stream(:normal)

      {:ok, analysis} = Manipulation.analyze_discourse(messages)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :patterns)
      assert Map.has_key?(analysis, :severity)
      assert Map.has_key?(analysis, :confidence)
      assert Map.has_key?(analysis, :message_count)
      assert analysis.message_count == length(messages)
    end

    test "analyzes escalation messages" do
      messages = sample_message_stream(:escalation)

      {:ok, analysis} = Manipulation.analyze_discourse(messages)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :influence_vectors)
    end

    test "analyzes coordinated messages" do
      messages = sample_message_stream(:coordinated)

      {:ok, analysis} = Manipulation.analyze_discourse(messages)

      assert is_map(analysis)
    end

    test "accepts depth option" do
      messages = sample_message_stream(:normal)

      {:ok, result} = Manipulation.analyze_discourse(messages, depth: :deep)

      assert is_map(result)
    end
  end

  describe "integration with other domains" do
    test "can be combined with cognitive warfare analysis" do
      content = %{
        raw: sample_manipulation_text(:mixed),
        tokens: []
      }

      {:ok, manip_result} = Manipulation.analyze(content)
      {:ok, cw_result} = PrismaticEvil.CognitiveWarfare.analyze(content)

      assert is_map(manip_result)
      assert is_map(cw_result)
      # Both should be able to analyze the same content
    end
  end
end
