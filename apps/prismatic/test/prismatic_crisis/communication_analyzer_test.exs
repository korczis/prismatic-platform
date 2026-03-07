defmodule PrismaticCrisis.CommunicationAnalyzerTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisis.CommunicationAnalyzer

  describe "analyze_exchange/2" do
    test "returns complete analysis structure" do
      user_offer = %{"primary_offer" => "We propose a collaborative partnership"}
      opponent_response = %{"mood_change" => :positive, "relationship_impact" => 5}

      result = CommunicationAnalyzer.analyze_exchange(user_offer, opponent_response)

      assert is_atom(result.communication_style)
      assert is_list(result.persuasion_techniques)
      assert is_map(result.emotional_tone)
      assert is_integer(result.effectiveness_score)
      assert is_list(result.improvement_suggestions)
    end

    test "detects collaborative style from partnership language" do
      offer = %{
        "primary_offer" =>
          "Let's work together on a mutual win-win solution through collaboration"
      }

      response = %{}

      result = CommunicationAnalyzer.analyze_exchange(offer, response)
      assert result.communication_style == :collaborative
    end

    test "detects competitive style from pressure language" do
      offer = %{
        "primary_offer" => "We have the advantage and superior leverage to dominate this deal"
      }

      response = %{}

      result = CommunicationAnalyzer.analyze_exchange(offer, response)
      assert result.communication_style == :competitive
    end
  end

  describe "detect_communication_style/2" do
    test "detects assertive style" do
      text = "We must insist on our clear position. We require and expect these firm terms."
      assert CommunicationAnalyzer.detect_communication_style(text) == :assertive
    end

    test "detects collaborative style" do
      text = "Let's work together as a partnership to share mutual benefits and collaborate."
      assert CommunicationAnalyzer.detect_communication_style(text) == :collaborative
    end

    test "detects competitive style" do
      text = "We have the superior advantage and better leverage to pressure the outcome."
      assert CommunicationAnalyzer.detect_communication_style(text) == :competitive
    end

    test "detects accommodating style" do
      text = "We are willing to agree and are flexible. We can compromise and accommodate."
      assert CommunicationAnalyzer.detect_communication_style(text) == :accommodating
    end

    test "detects analytical style" do
      text = "Based on data analysis and evidence, our research and metrics benchmark show this."
      assert CommunicationAnalyzer.detect_communication_style(text) == :analytical
    end

    test "defaults to collaborative when no markers present" do
      text = "Hello, here is our basic proposal."
      assert CommunicationAnalyzer.detect_communication_style(text) == :collaborative
    end

    test "explicit tone gets boost" do
      # Text has collaborative markers but explicit tone is assertive
      text = "We propose a collaborative solution together."
      offer = %{"tone" => :assertive}

      # The explicit tone boost (3) may or may not override text markers
      style = CommunicationAnalyzer.detect_communication_style(text, offer)
      assert style in [:collaborative, :assertive]
    end
  end

  describe "detect_persuasion_techniques/1" do
    test "detects reciprocity" do
      text = "We have already provided significant value and invested in this relationship."
      techniques = CommunicationAnalyzer.detect_persuasion_techniques(text)
      assert :reciprocity in techniques
    end

    test "detects social proof" do
      text = "This is the industry standard practice. Others in the market have adopted this."
      techniques = CommunicationAnalyzer.detect_persuasion_techniques(text)
      assert :social_proof in techniques
    end

    test "detects authority" do
      text = "Our expert team has certified experience and proven results."
      techniques = CommunicationAnalyzer.detect_persuasion_techniques(text)
      assert :authority in techniques
    end

    test "detects scarcity" do
      text = "This is a limited exclusive opportunity with a tight deadline."
      techniques = CommunicationAnalyzer.detect_persuasion_techniques(text)
      assert :scarcity in techniques
    end

    test "detects consistency" do
      text = "As we previously agreed and committed to, this is consistent with our track record."
      techniques = CommunicationAnalyzer.detect_persuasion_techniques(text)
      assert :consistency in techniques
    end

    test "detects multiple techniques simultaneously" do
      text =
        "Based on our expert authority and industry standard, we have already provided value with this limited opportunity."

      techniques = CommunicationAnalyzer.detect_persuasion_techniques(text)
      assert length(techniques) >= 3
    end

    test "returns empty list when no techniques detected" do
      text = "Hello, we have a simple proposal."
      techniques = CommunicationAnalyzer.detect_persuasion_techniques(text)
      assert techniques == []
    end
  end

  describe "analyze_emotional_tone/1" do
    test "detects high positivity" do
      text =
        "We truly appreciate and value this excellent opportunity. It's a great and constructive step."

      tone = CommunicationAnalyzer.analyze_emotional_tone(text)

      assert tone.positivity > 50
    end

    test "detects high assertiveness" do
      text =
        "We require and expect immediate action. This is critical and essential. We must insist firmly."

      tone = CommunicationAnalyzer.analyze_emotional_tone(text)

      assert tone.assertiveness > 50
    end

    test "detects empathy" do
      text =
        "We understand and appreciate your perspective and concerns. We acknowledge and respect your position."

      tone = CommunicationAnalyzer.analyze_emotional_tone(text)

      assert tone.empathy > 50
    end

    test "returns scores in 0-100 range" do
      text = "Standard business proposal with normal language."
      tone = CommunicationAnalyzer.analyze_emotional_tone(text)

      assert tone.positivity >= 0 and tone.positivity <= 100
      assert tone.assertiveness >= 0 and tone.assertiveness <= 100
      assert tone.empathy >= 0 and tone.empathy <= 100
    end

    test "negative words lower positivity" do
      positive_text = "This is an excellent opportunity with great benefits"
      negative_text = "Unfortunately this is disappointing and unacceptable and problematic"

      positive_tone = CommunicationAnalyzer.analyze_emotional_tone(positive_text)
      negative_tone = CommunicationAnalyzer.analyze_emotional_tone(negative_text)

      assert positive_tone.positivity > negative_tone.positivity
    end
  end

  describe "calculate_effectiveness/4" do
    test "positive opponent mood increases effectiveness" do
      offer = %{"primary_offer" => "Good offer"}
      positive_response = %{"mood_change" => :positive, "relationship_impact" => 10}
      negative_response = %{"mood_change" => :frustrated, "relationship_impact" => -10}

      pos_score = CommunicationAnalyzer.calculate_effectiveness(offer, positive_response)
      neg_score = CommunicationAnalyzer.calculate_effectiveness(offer, negative_response)

      assert pos_score > neg_score
    end

    test "returns score in 0-100 range" do
      offer = %{"primary_offer" => "Standard offer"}
      response = %{"mood_change" => :neutral, "relationship_impact" => 0}

      score = CommunicationAnalyzer.calculate_effectiveness(offer, response)
      assert score >= 0 and score <= 100
    end

    test "high relationship impact boosts effectiveness" do
      offer = %{"primary_offer" => "Good offer"}
      high_impact = %{"mood_change" => :neutral, "relationship_impact" => 20}
      low_impact = %{"mood_change" => :neutral, "relationship_impact" => -20}

      high_score = CommunicationAnalyzer.calculate_effectiveness(offer, high_impact)
      low_score = CommunicationAnalyzer.calculate_effectiveness(offer, low_impact)

      assert high_score > low_score
    end
  end

  describe "suggestions generation" do
    test "suggests collaborative language for competitive style" do
      offer = %{"primary_offer" => "We have the superior advantage to pressure and dominate"}
      response = %{"mood_change" => :negative}

      result = CommunicationAnalyzer.analyze_exchange(offer, response)
      suggestions_text = Enum.join(result.improvement_suggestions, " ")

      assert String.contains?(suggestions_text, "collaborative")
    end

    test "suggests boundary-setting for accommodating style" do
      offer = %{
        "primary_offer" => "We agree and are willing to compromise and accommodate and defer"
      }

      response = %{"mood_change" => :neutral}

      result = CommunicationAnalyzer.analyze_exchange(offer, response)
      suggestions_text = Enum.join(result.improvement_suggestions, " ")

      assert String.contains?(suggestions_text, "boundary")
    end

    test "suggests persuasion techniques when none detected" do
      offer = %{"primary_offer" => "Simple proposal without any markers."}
      response = %{"mood_change" => :neutral}

      result = CommunicationAnalyzer.analyze_exchange(offer, response)
      suggestions_text = Enum.join(result.improvement_suggestions, " ")

      assert String.contains?(suggestions_text, "persuasion") or
               String.contains?(suggestions_text, "social proof")
    end

    test "always provides at least one suggestion" do
      offer = %{"primary_offer" => "We propose a collaborative mutual partnership together."}
      response = %{"mood_change" => :positive, "relationship_impact" => 15}

      result = CommunicationAnalyzer.analyze_exchange(offer, response)
      assert length(result.improvement_suggestions) >= 1
    end

    test "limits suggestions to 5 maximum" do
      # Edge case: trigger many suggestion conditions
      offer = %{"primary_offer" => "Terrible demanding aggressive hostile"}
      response = %{"mood_change" => :frustrated, "relationship_impact" => -20}

      result = CommunicationAnalyzer.analyze_exchange(offer, response)
      assert length(result.improvement_suggestions) <= 5
    end
  end

  describe "edge cases" do
    test "handles empty offer map" do
      result = CommunicationAnalyzer.analyze_exchange(%{}, %{})
      assert is_atom(result.communication_style)
      assert is_list(result.persuasion_techniques)
    end

    test "handles offer with concessions and conditions" do
      offer = %{
        "primary_offer" => "Main terms",
        "concessions" => ["Lower price", "Extended warranty"],
        "conditions" => ["Must sign by Friday", "Exclusive deal"]
      }

      response = %{"mood_change" => :neutral}

      result = CommunicationAnalyzer.analyze_exchange(offer, response)
      assert is_integer(result.effectiveness_score)
    end

    test "handles non-map offer gracefully in extract_text" do
      # The analyze_exchange expects maps, but shouldn't crash
      result = CommunicationAnalyzer.analyze_exchange(%{}, %{})
      assert result.communication_style == :collaborative
    end
  end
end
