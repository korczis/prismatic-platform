defmodule Sparkline.Analysis.CounterfactualSanitizerTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.CounterfactualSanitizer

  describe "sanitize_counterfactual/1" do
    test "removes percentage claims from content" do
      item = %{
        "content" => "Improve engagement by 25% with this technique",
        "explanation" => "Could increase reach by 30%"
      }

      sanitized = CounterfactualSanitizer.sanitize_counterfactual(item)

      assert sanitized["content"] == "Improve engagement with this technique"
      assert sanitized["explanation"] == "could increase reach"
    end

    test "removes plus percentage patterns" do
      item = %{
        "content" => "Get +15% more engagement",
        "explanation" => "Boost by +42.5% improvement"
      }

      sanitized = CounterfactualSanitizer.sanitize_counterfactual(item)

      refute String.contains?(sanitized["content"], "%")
      refute String.contains?(sanitized["explanation"], "%")
      refute String.contains?(sanitized["content"], "+15")
      refute String.contains?(sanitized["explanation"], "+42.5")
    end

    test "replaces psychometric language in signal sources" do
      item = %{
        "signal_source" => "trait_profile.openness",
        "signal_key" => "conscientiousness"
      }

      sanitized = CounterfactualSanitizer.sanitize_counterfactual(item)

      assert sanitized["signal_source"] == "content_signals.originality"
      assert sanitized["signal_key"] == "organization"
    end

    test "replaces Big Five traits with neutral terms" do
      item = %{
        "signal_source" => "trait_profile.neuroticism",
        "signal_key" => "extraversion"
      }

      sanitized = CounterfactualSanitizer.sanitize_counterfactual(item)

      assert sanitized["signal_source"] == "content_signals.stability"
      assert sanitized["signal_key"] == "energy"
    end

    test "handles nested maps correctly" do
      item = %{
        "content" => "Improve by 25%",
        "nested" => %{
          "explanation" => "30% better performance",
          "details" => %{
            "improvement" => "Gain 45% more reach"
          }
        }
      }

      sanitized = CounterfactualSanitizer.sanitize_counterfactual(item)

      refute String.contains?(sanitized["content"], "%")
      refute String.contains?(sanitized["nested"]["explanation"], "%")
      refute String.contains?(sanitized["nested"]["details"]["improvement"], "%")
    end
  end

  describe "sanitize_all/1" do
    test "sanitizes multiple items" do
      items = [
        %{"content" => "Improve by 25%", "signal_source" => "trait_profile.openness"},
        %{"explanation" => "Get +30% engagement", "signal_key" => "neuroticism"},
        %{"content" => "Boost reach by 15%", "signal_source" => "conscientiousness"}
      ]

      sanitized = CounterfactualSanitizer.sanitize_all(items)

      Enum.each(sanitized, fn item ->
        refute String.contains?(item["content"] || "", "%")
        refute String.contains?(item["explanation"] || "", "%")
        refute String.contains?(item["signal_source"] || "", "trait_profile")
        refute String.contains?(item["signal_source"] || "", "openness")
        refute String.contains?(item["signal_source"] || "", "conscientiousness")
        refute String.contains?(item["signal_key"] || "", "neuroticism")
      end)
    end
  end

  describe "validate_signal_namespace/1" do
    test "validates correct namespaces" do
      assert CounterfactualSanitizer.validate_signal_namespace("content_signals.style.creativity")

      assert CounterfactualSanitizer.validate_signal_namespace(
               "content_signals.structure.organization"
             )

      assert CounterfactualSanitizer.validate_signal_namespace(
               "content_signals.expression.energy"
             )

      assert CounterfactualSanitizer.validate_signal_namespace(
               "platform_intelligence.decision_gates.x"
             )
    end

    test "rejects invalid namespaces" do
      refute CounterfactualSanitizer.validate_signal_namespace("trait_profile.openness")
      refute CounterfactualSanitizer.validate_signal_namespace("random.namespace")
      refute CounterfactualSanitizer.validate_signal_namespace("personality.extraversion")
    end
  end
end
