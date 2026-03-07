defmodule PrismaticCrisis.PsychProfilerTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisis.PsychProfiler

  describe "update_opponent_assessment/2" do
    test "returns profile with all five dimensions" do
      response = %{"text" => "We need to discuss the data analysis before making a decision"}
      profile = PsychProfiler.update_opponent_assessment(%{}, response)

      assert Map.has_key?(profile, :stress_level)
      assert Map.has_key?(profile, :decision_making_style)
      assert Map.has_key?(profile, :negotiation_experience)
      assert Map.has_key?(profile, :hot_buttons)
      assert Map.has_key?(profile, :motivation_factors)
    end

    test "merges new assessment into existing profile" do
      existing = %{custom_field: "preserved", hot_buttons: ["time pressure"]}
      response = %{"text" => "This is unfair and biased!"}

      profile = PsychProfiler.update_opponent_assessment(existing, response)

      assert profile.custom_field == "preserved"
      assert "fairness concerns" in profile.hot_buttons
      assert "time pressure" in profile.hot_buttons
    end

    test "handles empty response map" do
      profile = PsychProfiler.update_opponent_assessment(%{}, %{})

      assert profile.stress_level in [:low, :moderate, :high, :very_high]

      assert profile.decision_making_style in [
               :analytical,
               :intuitive,
               :consensus_seeking,
               :decisive
             ]
    end
  end

  describe "detect_stress_level/2" do
    test "detects low stress from calm language" do
      text =
        "We appreciate your reasonable and thoughtful approach. Let's consider this balanced proposal."

      assert PsychProfiler.detect_stress_level(text) == :low
    end

    test "detects moderate stress from concerned language" do
      text =
        "We are concerned about the difficult timeline. This is quite challenging for our team."

      level = PsychProfiler.detect_stress_level(text)
      assert level in [:moderate, :high]
    end

    test "detects high stress from aggressive language" do
      text =
        "This is impossible! The terms are unacceptable and outrageous! We demand immediate changes!"

      level = PsychProfiler.detect_stress_level(text)
      assert level in [:high, :very_high]
    end

    test "frustrated mood amplifies stress detection" do
      text = "We are concerned about this."
      response_frustrated = %{mood_change: :frustrated}
      response_positive = %{mood_change: :positive}

      stressed = PsychProfiler.detect_stress_level(text, response_frustrated)
      calm = PsychProfiler.detect_stress_level(text, response_positive)

      stress_rank = %{low: 0, moderate: 1, high: 2, very_high: 3}
      assert Map.get(stress_rank, stressed) >= Map.get(stress_rank, calm)
    end

    test "short curt responses indicate higher stress" do
      short = "No."

      long =
        "No, we don't think that's a reasonable and thoughtful approach. Let's consider alternatives."

      short_level = PsychProfiler.detect_stress_level(short)
      long_level = PsychProfiler.detect_stress_level(long)

      stress_rank = %{low: 0, moderate: 1, high: 2, very_high: 3}
      assert Map.get(stress_rank, short_level) >= Map.get(stress_rank, long_level)
    end

    test "exclamation marks increase stress score" do
      calm = "We disagree with this proposal."
      excited = "We disagree with this proposal!!!"

      calm_level = PsychProfiler.detect_stress_level(calm)
      excited_level = PsychProfiler.detect_stress_level(excited)

      stress_rank = %{low: 0, moderate: 1, high: 2, very_high: 3}
      assert Map.get(stress_rank, excited_level) >= Map.get(stress_rank, calm_level)
    end
  end

  describe "analyze_decision_style/2" do
    test "detects analytical style from data-driven language" do
      text =
        "According to our data analysis and evidence, the research statistics show a clear benchmark."

      assert PsychProfiler.analyze_decision_style(text) == :analytical
    end

    test "detects intuitive style from feeling-based language" do
      text =
        "I feel and sense that this seems like the right approach. I believe it appears promising."

      assert PsychProfiler.analyze_decision_style(text) == :intuitive
    end

    test "detects consensus-seeking style" do
      text =
        "We need to discuss this with the team and stakeholders. The committee should consult everyone."

      assert PsychProfiler.analyze_decision_style(text) == :consensus_seeking
    end

    test "detects decisive style from definitive language" do
      text =
        "We have decided this is final. It's done and settled. Our position is confirmed and determined."

      assert PsychProfiler.analyze_decision_style(text) == :decisive
    end

    test "falls back to length heuristic when no markers present" do
      short = "OK fine."
      assert PsychProfiler.analyze_decision_style(short) == :decisive

      long = String.duplicate("word ", 60)
      assert PsychProfiler.analyze_decision_style(long) == :analytical
    end
  end

  describe "assess_experience/2" do
    test "detects expert from specialized vocabulary" do
      text =
        "The BATNA here is clear. The ZOPA allows for anchoring that exploits asymmetric leverage."

      assert PsychProfiler.assess_experience(text) == :expert
    end

    test "detects experienced from professional vocabulary" do
      text =
        "We need to negotiate our position given the current leverage and stakeholder framework."

      assert PsychProfiler.assess_experience(text) == :experienced
    end

    test "detects novice from uncertain language" do
      text =
        "I'm not sure about this. Maybe we should perhaps try something. I guess hopefully it works."

      assert PsychProfiler.assess_experience(text) == :novice
    end

    test "defaults to intermediate for neutral language" do
      text = "Here is our proposal for your consideration."
      assert PsychProfiler.assess_experience(text) == :intermediate
    end
  end

  describe "identify_triggers/2" do
    test "detects fairness triggers" do
      text = "This deal is unfair and biased. The terms are one-sided."
      triggers = PsychProfiler.identify_triggers(text)
      assert "fairness concerns" in triggers
    end

    test "detects status triggers" do
      text = "You are trying to dismiss and ignore our authority."
      triggers = PsychProfiler.identify_triggers(text)
      assert "status threats" in triggers
    end

    test "detects time pressure triggers" do
      text = "You're rushing us with this deadline pressure. Stop wasting our time."
      triggers = PsychProfiler.identify_triggers(text)
      assert "time pressure" in triggers
    end

    test "detects financial loss triggers" do
      text =
        "This is too expensive and costly. We can't justify the budget for this overpriced solution."

      triggers = PsychProfiler.identify_triggers(text)
      assert "financial loss" in triggers
    end

    test "detects trust issues triggers" do
      text = "We can't trust you after this. You tried to deceive and mislead us."
      triggers = PsychProfiler.identify_triggers(text)
      assert "trust issues" in triggers
    end

    test "accumulates triggers from existing profile" do
      existing = %{hot_buttons: ["time pressure"]}
      text = "This is unfair and biased!"

      triggers = PsychProfiler.identify_triggers(text, existing)
      assert "time pressure" in triggers
      assert "fairness concerns" in triggers
    end

    test "deduplicates triggers" do
      existing = %{hot_buttons: ["fairness concerns"]}
      text = "This is unfair and biased!"

      triggers = PsychProfiler.identify_triggers(text, existing)
      fairness_count = Enum.count(triggers, &(&1 == "fairness concerns"))
      assert fairness_count == 1
    end

    test "limits triggers to 5" do
      existing = %{hot_buttons: ["a", "b", "c", "d"]}
      text = "This is unfair and the deadline is rushing us and it's too expensive"

      triggers = PsychProfiler.identify_triggers(text, existing)
      assert length(triggers) <= 5
    end

    test "returns empty list when no triggers detected" do
      text = "We appreciate your proposal."
      triggers = PsychProfiler.identify_triggers(text)
      assert triggers == []
    end
  end

  describe "analyze_motivations/2" do
    test "detects financial motivation" do
      text =
        "We need to see the ROI and ensure profit margins justify the cost and budget impact."

      motivations = PsychProfiler.analyze_motivations(text)
      assert "financial gain" in motivations
    end

    test "detects relationship motivation" do
      text = "We value this long-term partnership and want to build trust and rapport."
      motivations = PsychProfiler.analyze_motivations(text)
      assert "relationship preservation" in motivations
    end

    test "detects reputation motivation" do
      text = "Our brand reputation and credibility in the market are paramount."
      motivations = PsychProfiler.analyze_motivations(text)
      assert "reputation" in motivations
    end

    test "detects efficiency motivation" do
      text = "We need a fast and efficient process to optimize and streamline operations."
      motivations = PsychProfiler.analyze_motivations(text)
      assert "efficiency" in motivations
    end

    test "detects security motivation" do
      text = "We need a guarantee of stable and secure delivery with risk protection."
      motivations = PsychProfiler.analyze_motivations(text)
      assert "security and stability" in motivations
    end

    test "detects multiple motivations" do
      text =
        "We need to maximize profit while maintaining our brand reputation through an efficient streamlined process."

      motivations = PsychProfiler.analyze_motivations(text)
      assert length(motivations) >= 2
    end

    test "accumulates motivations from existing profile" do
      existing = %{motivation_factors: ["financial gain"]}
      text = "We value this long-term partnership and trust."

      motivations = PsychProfiler.analyze_motivations(text, existing)
      assert "financial gain" in motivations
      assert "relationship preservation" in motivations
    end

    test "limits motivations to 4" do
      existing = %{motivation_factors: ["financial gain", "reputation", "efficiency"]}
      text = "We need a secure guarantee and stable long-term partnership with trust."

      motivations = PsychProfiler.analyze_motivations(text, existing)
      assert length(motivations) <= 4
    end
  end

  describe "integration: multi-round profiling" do
    test "profile refines over multiple rounds" do
      profile = %{}

      # Round 1: analytical response
      response1 = %{
        "text" => "Based on our data analysis and evidence, the statistics show clear benchmarks."
      }

      profile = PsychProfiler.update_opponent_assessment(profile, response1)
      assert profile.decision_making_style == :analytical

      # Round 2: stressed response with triggers
      response2 = %{
        "text" => "This is impossible! The unfair deadline is rushing us! Too expensive!",
        "mood_change" => :frustrated
      }

      profile = PsychProfiler.update_opponent_assessment(profile, response2)
      assert profile.stress_level in [:high, :very_high]
      assert "fairness concerns" in profile.hot_buttons

      # Round 3: calmer response
      response3 = %{
        "text" =>
          "We appreciate your reasonable position. Let's consider a thoughtful balanced approach.",
        "mood_change" => :neutral
      }

      profile = PsychProfiler.update_opponent_assessment(profile, response3)
      assert profile.stress_level == :low

      # Triggers should accumulate across rounds
      assert length(profile.hot_buttons) >= 1
    end
  end

  describe "edge cases" do
    test "handles response with counter_offer map" do
      response = %{
        "counter_offer" => %{
          "primary_offer" =>
            "We need data analysis and evidence before we can proceed with this decision"
        }
      }

      profile = PsychProfiler.update_opponent_assessment(%{}, response)
      assert profile.decision_making_style == :analytical
    end

    test "handles response with string counter_offer" do
      response = %{
        "counter_offer" => "We feel this seems too expensive for our budget"
      }

      profile = PsychProfiler.update_opponent_assessment(%{}, response)
      assert is_atom(profile.stress_level)
    end

    test "handles nil response gracefully" do
      profile = PsychProfiler.update_opponent_assessment(%{}, nil)
      assert is_atom(profile.stress_level)
    end
  end
end
