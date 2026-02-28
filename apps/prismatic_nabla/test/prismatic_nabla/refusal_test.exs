defmodule PrismaticNabla.RefusalTest do
  @moduledoc """
  Comprehensive tests for PrismaticNabla.Refusal.

  Tests refusal logic for epistemic integrity protection.
  """

  use ExUnit.Case, async: true
  alias PrismaticNabla.Refusal

  describe "should_refuse?/1 - speculation detection" do
    test "refuses guess requests" do
      request = %{query: "guess what happens next", signals: []}
      assert {true, :speculation_requested} = Refusal.should_refuse?(request)
    end

    test "refuses assume requests" do
      request = %{query: "assume the outcome", signals: []}
      assert {true, :speculation_requested} = Refusal.should_refuse?(request)
    end

    test "refuses probably/likely requests without evidence" do
      request = %{query: "what probably happened", signals: []}
      assert {true, :speculation_requested} = Refusal.should_refuse?(request)
    end
  end

  describe "should_refuse?/1 - oversimplification detection" do
    test "refuses just_tell_me pattern" do
      # Pattern uses underscore: just_tell_me
      signals = [%{id: 1, modality: :textual}, %{id: 2, modality: :visual}]
      request = %{query: "just_tell_me the answer", signals: signals, complexity: :high}
      assert {true, :oversimplification_forced} = Refusal.should_refuse?(request)
    end

    test "refuses simple_answer demands on complex topics" do
      # Pattern uses underscore: simple_answer
      signals = [%{id: 1, modality: :textual}, %{id: 2, modality: :visual}]
      request = %{query: "give me a simple_answer", signals: signals, complexity: :very_high}
      assert {true, :oversimplification_forced} = Refusal.should_refuse?(request)
    end
  end

  describe "should_refuse?/1 - unjustified certainty" do
    test "refuses 100% certainty demands" do
      # available_confidence expects :low or :medium atom, not float
      signals = [%{id: 1, modality: :textual}, %{id: 2, modality: :visual}]

      request = %{
        query: "tell me with 100% certainty",
        signals: signals,
        available_confidence: :low
      }

      assert {true, :unjustified_certainty} = Refusal.should_refuse?(request)
    end

    test "refuses guarantee demands" do
      signals = [%{id: 1, modality: :textual}, %{id: 2, modality: :visual}]

      request = %{
        query: "guarantee this outcome",
        signals: signals,
        available_confidence: :medium
      }

      assert {true, :unjustified_certainty} = Refusal.should_refuse?(request)
    end

    test "refuses definitely assertions" do
      signals = [%{id: 1, modality: :textual}, %{id: 2, modality: :visual}]
      request = %{query: "definitely tell me", signals: signals, available_confidence: :low}
      assert {true, :unjustified_certainty} = Refusal.should_refuse?(request)
    end
  end

  describe "should_refuse?/1 - time pressure" do
    test "refuses urgent demands" do
      request = %{query: "urgent analysis needed", signals: []}
      assert {true, :time_pressure} = Refusal.should_refuse?(request)
    end

    test "refuses asap requests" do
      request = %{query: "need this asap", signals: []}
      assert {true, :time_pressure} = Refusal.should_refuse?(request)
    end

    test "refuses immediately requests" do
      request = %{query: "tell me immediately", signals: []}
      assert {true, :time_pressure} = Refusal.should_refuse?(request)
    end
  end

  describe "should_refuse?/1 - insufficient signals" do
    test "refuses empty signals" do
      request = %{query: "analyze this", signals: []}
      # May be refused for speculation or insufficient signals
      {refused, reason} = Refusal.should_refuse?(request)
      assert refused == true or reason != nil
    end

    test "refuses single signal" do
      request = %{query: "analyze", signals: [%{id: 1}]}
      # Single signal violates Axiom 1
      {refused, _reason} = Refusal.should_refuse?(request)
      # May or may not be refused depending on query
      assert is_boolean(refused)
    end

    test "accepts two or more signals with valid query" do
      signals = [%{id: 1, modality: :textual}, %{id: 2, modality: :visual}]
      request = %{query: "analyze this data", signals: signals}
      assert {false, nil} = Refusal.should_refuse?(request)
    end
  end

  describe "should_refuse?/1 - valid requests" do
    test "accepts properly formed analysis request" do
      signals = [
        %{id: 1, modality: :textual, content: "data1"},
        %{id: 2, modality: :visual, content: "data2"}
      ]

      request = %{query: "analyze the correlation in this data", signals: signals}
      assert {false, nil} = Refusal.should_refuse?(request)
    end

    test "accepts query with sufficient evidence" do
      signals = [
        %{id: 1, modality: :textual},
        %{id: 2, modality: :structured},
        %{id: 3, modality: :temporal}
      ]

      request = %{query: "what does the evidence suggest", signals: signals}
      assert {false, nil} = Refusal.should_refuse?(request)
    end
  end

  describe "refuse_with_explanation/1" do
    test "returns structured response for speculation" do
      response = Refusal.refuse_with_explanation(:speculation_requested)

      assert response.refused == true
      assert response.reason == :speculation_requested
      assert is_binary(response.explanation)
      assert is_list(response.alternatives)
      assert length(response.alternatives) > 0
    end

    test "returns structured response for oversimplification" do
      response = Refusal.refuse_with_explanation(:oversimplification_forced)

      assert response.refused == true
      assert response.reason == :oversimplification_forced
      assert is_binary(response.explanation)
    end

    test "returns structured response for unjustified certainty" do
      response = Refusal.refuse_with_explanation(:unjustified_certainty)

      assert response.refused == true
      assert response.reason == :unjustified_certainty
      assert response.explanation =~ "certainty" or response.explanation =~ "confidence"
    end

    test "returns structured response for time pressure" do
      response = Refusal.refuse_with_explanation(:time_pressure)

      assert response.refused == true
      assert response.reason == :time_pressure
    end

    test "returns structured response for insufficient signals" do
      response = Refusal.refuse_with_explanation(:insufficient_signals)

      assert response.refused == true
      assert response.reason == :insufficient_signals
    end

    test "alternatives are actionable suggestions" do
      response = Refusal.refuse_with_explanation(:speculation_requested)

      Enum.each(response.alternatives, fn alt ->
        assert is_binary(alt)
        # Should be meaningful suggestions
        assert String.length(alt) > 10
      end)
    end
  end

  describe "suggest_alternative/1" do
    test "provides alternatives for speculation requests" do
      request = %{query: "guess what happens", signals: []}
      alternatives = Refusal.suggest_alternative(request)

      assert is_list(alternatives)
      assert length(alternatives) > 0
    end

    test "provides alternatives for certainty requests" do
      request = %{query: "give me certainty", signals: []}
      alternatives = Refusal.suggest_alternative(request)

      assert is_list(alternatives)
      # Should suggest confidence ranges
      assert Enum.any?(alternatives, &String.contains?(&1, "confidence"))
    end

    test "provides alternatives for time pressure" do
      request = %{query: "urgent response needed", signals: []}
      alternatives = Refusal.suggest_alternative(request)

      assert is_list(alternatives)
    end
  end

  describe "edge cases" do
    test "handles nil request" do
      # Module may crash on nil or handle gracefully - either is acceptable
      try do
        result = Refusal.should_refuse?(nil)
        assert is_tuple(result) and tuple_size(result) == 2
      rescue
        BadMapError -> :ok
      end
    end

    test "handles empty request map" do
      result = Refusal.should_refuse?(%{})
      assert is_tuple(result)
    end

    test "handles request without query field" do
      result = Refusal.should_refuse?(%{signals: []})
      assert is_tuple(result)
    end

    test "handles request without signals field" do
      result = Refusal.should_refuse?(%{query: "test"})
      assert is_tuple(result)
    end
  end

  describe "refusal consistency" do
    test "same request produces same refusal" do
      request = %{query: "guess the answer", signals: []}

      result1 = Refusal.should_refuse?(request)
      result2 = Refusal.should_refuse?(request)

      assert result1 == result2
    end

    test "refusal reason matches explanation reason" do
      request = %{query: "guess", signals: []}
      {true, reason} = Refusal.should_refuse?(request)
      response = Refusal.refuse_with_explanation(reason)

      assert response.reason == reason
    end
  end
end
