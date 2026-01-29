defmodule PrismaticEvil.Deception.DeceptionTest do
  @moduledoc """
  Comprehensive tests for the Deception domain module.
  """
  use ExUnit.Case, async: true

  alias PrismaticEvil.Deception
  import PrismaticEvil.TestHelpers

  describe "analyze/2" do
    test "analyzes content for deception patterns" do
      content = %{
        raw: sample_manipulation_text(:gaslighting),
        tokens: []
      }

      {:ok, result} = Deception.analyze(content)

      assert is_map(result)
      assert Map.has_key?(result, :patterns)
      assert Map.has_key?(result, :severity)
      assert Map.has_key?(result, :confidence)
      assert result.domain == :deception
    end

    test "accepts depth option" do
      content = %{raw: "Test content", tokens: []}

      {:ok, surface} = Deception.analyze(content, depth: :surface)
      {:ok, deep} = Deception.analyze(content, depth: :deep)

      assert is_float(surface.confidence)
      assert is_float(deep.confidence)
      assert deep.confidence >= surface.confidence
    end

    test "returns severity level" do
      content = %{raw: sample_manipulation_text(:gaslighting), tokens: []}

      {:ok, result} = Deception.analyze(content)

      assert result.severity in [:low, :medium, :high, :critical]
    end
  end

  describe "quick_scan/1" do
    test "returns indicators list" do
      content = %{
        raw: sample_manipulation_text(:gaslighting),
        tokens: []
      }

      {:ok, indicators} = Deception.quick_scan(content)

      assert is_list(indicators)
    end
  end

  describe "analyze_gaslighting/1" do
    test "analyzes communication for gaslighting" do
      history = sample_message_stream(:normal)

      {:ok, analysis} = Deception.analyze_gaslighting(history)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :detected)
      assert Map.has_key?(analysis, :patterns)
      assert Map.has_key?(analysis, :severity)
      assert Map.has_key?(analysis, :confidence)
    end

    test "includes timeline" do
      history = sample_message_stream(:escalation)

      {:ok, analysis} = Deception.analyze_gaslighting(history)

      assert Map.has_key?(analysis, :timeline)
      assert is_list(analysis.timeline)
    end

    test "tracks message count" do
      history = sample_message_stream(:normal)

      {:ok, analysis} = Deception.analyze_gaslighting(history)

      assert Map.has_key?(analysis, :message_count)
      assert analysis.message_count == length(history)
    end

    test "returns detected boolean" do
      history = sample_message_stream(:normal)

      {:ok, analysis} = Deception.analyze_gaslighting(history)

      assert is_boolean(analysis.detected)
    end

    test "analyzes gaslighting text patterns" do
      # Create messages with gaslighting content
      gaslighting_messages = [
        %{content: "That never happened.", timestamp: DateTime.utc_now(), sender: "user1"},
        %{content: "You're imagining things.", timestamp: DateTime.add(DateTime.utc_now(), 60, :second), sender: "user1"},
        %{content: "You're too sensitive.", timestamp: DateTime.add(DateTime.utc_now(), 120, :second), sender: "user1"},
        %{content: "Everyone thinks you're overreacting.", timestamp: DateTime.add(DateTime.utc_now(), 180, :second), sender: "user1"}
      ]

      {:ok, analysis} = Deception.analyze_gaslighting(gaslighting_messages)

      assert is_map(analysis)
      assert analysis.domain == :deception
    end
  end

  describe "integration with dark epistemic" do
    test "deception affects epistemic health" do
      # Test that deception patterns can be correlated with epistemic corruption
      content = %{
        raw: sample_manipulation_text(:gaslighting),
        tokens: []
      }

      {:ok, deception_result} = Deception.analyze(content)
      {:ok, epistemic_result} = PrismaticEvil.DarkEpistemic.analyze(content)

      assert is_map(deception_result)
      assert is_map(epistemic_result)
    end
  end
end
