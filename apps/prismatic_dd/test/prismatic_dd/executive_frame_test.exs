defmodule PrismaticDd.ExecutiveFrameTest do
  use ExUnit.Case

  alias PrismaticDd.ExecutiveFrame

  # No Ecto sandbox needed - ExecutiveFrame is purely computational

  describe "generate/1" do
    test "generates deterministic executive frame with basic intake" do
      intake = %{
        "deal_name" => "Test Acquisition",
        "target_company" => "Target Corp",
        "key_people" => ["John Doe", "Jane Smith"],
        "jurisdiction" => "US",
        "urgency" => :standard,
        "deal_size_usd" => 1_000_000
      }

      result = ExecutiveFrame.generate(intake)

      assert %{
               risk_rating: risk_rating,
               scenarios: scenarios,
               red_flags: red_flags,
               next_steps: next_steps
             } = result

      # Verify risk rating structure
      assert %{
               label: label,
               score: score,
               rationale: rationale
             } = risk_rating

      assert is_binary(label)
      assert is_integer(score)
      assert is_binary(rationale)

      # Verify scenarios structure
      assert is_list(scenarios)
      assert scenarios != []

      Enum.each(scenarios, fn scenario ->
        assert %{
                 title: title,
                 probability_hint: probability_hint,
                 bullets: bullets
               } = scenario

        assert is_binary(title)
        assert is_binary(probability_hint)
        assert is_list(bullets)
        assert Enum.all?(bullets, &is_binary/1)
      end)

      # Verify red flags structure
      assert is_list(red_flags)

      Enum.each(red_flags, fn red_flag ->
        assert %{
                 name: name,
                 severity: severity,
                 evidence: evidence
               } = red_flag

        assert is_binary(name)
        assert severity in [:low, :medium, :high, :critical]
        assert is_binary(evidence)
      end)

      # Verify next steps structure
      assert is_list(next_steps)
      assert next_steps != []

      Enum.each(next_steps, fn next_step ->
        assert %{
                 action: action,
                 owner: owner,
                 why: why
               } = next_step

        assert is_binary(action)
        assert is_binary(owner)
        assert is_binary(why)
      end)
    end

    test "generates same output for identical inputs (deterministic)" do
      intake = %{
        "deal_name" => "Consistent Test",
        "target_company" => "Stable Corp",
        "key_people" => ["Alice"],
        "jurisdiction" => "UK",
        "urgency" => :standard
      }

      result1 = ExecutiveFrame.generate(intake)
      result2 = ExecutiveFrame.generate(intake)

      assert result1 == result2
    end

    test "handles empty intake gracefully" do
      result = ExecutiveFrame.generate(%{})

      assert %{
               risk_rating: %{score: score},
               scenarios: scenarios,
               red_flags: red_flags,
               next_steps: next_steps
             } = result

      assert is_integer(score)
      assert is_list(scenarios)
      assert is_list(red_flags)
      assert is_list(next_steps)
    end

    test "handles nil values in intake" do
      intake = %{
        "deal_name" => nil,
        "target_company" => "Test Corp",
        "key_people" => nil,
        "jurisdiction" => nil,
        "urgency" => nil
      }

      result = ExecutiveFrame.generate(intake)
      assert %{risk_rating: %{score: score}} = result
      assert is_integer(score)
    end

    test "generates three scenarios" do
      intake = %{
        "deal_name" => "Scenario Test",
        "target_entity" => "Test Entity",
        "jurisdiction" => "CZ"
      }

      result = ExecutiveFrame.generate(intake)
      assert length(result.scenarios) == 3
      titles = Enum.map(result.scenarios, & &1.title)
      assert "Base Case" in titles
      assert "Upside Case" in titles
      assert "Downside Case" in titles
    end

    test "generates red flags only for active risk factors" do
      good_intake = %{
        "key_people" => ["Alice"],
        "jurisdiction" => "US",
        "urgency" => :standard,
        "deal_type" => :acquisition,
        "risk_hypothesis" => "This is a detailed risk hypothesis that is longer than 80 characters to avoid penalty."
      }

      result = ExecutiveFrame.generate(good_intake)
      assert result.red_flags == []
    end

    test "generates appropriate red flags for risk factors" do
      risky_intake = %{
        "key_people" => [],
        "jurisdiction" => "unknown",
        "urgency" => :urgent,
        "risk_hypothesis" => "Short"
      }

      result = ExecutiveFrame.generate(risky_intake)
      flag_names = Enum.map(result.red_flags, & &1.name)
      assert "Unidentified Key Personnel" in flag_names
      assert "Unclear Jurisdiction" in flag_names
      assert "Compressed Timeline" in flag_names
      assert "Insufficient Risk Hypothesis" in flag_names
    end

    test "generates deal-type-specific next steps for acquisition" do
      result = ExecutiveFrame.generate(%{"deal_type" => :acquisition})
      # 3 base steps + 2 acquisition-specific
      assert length(result.next_steps) == 5
      actions = Enum.map(result.next_steps, & &1.action)
      assert Enum.any?(actions, &String.contains?(&1, "financial statements"))
    end

    test "generates deal-type-specific next steps for investment" do
      result = ExecutiveFrame.generate(%{"deal_type" => :investment})
      # 3 base steps + 2 investment-specific
      assert length(result.next_steps) == 5
      actions = Enum.map(result.next_steps, & &1.action)
      assert Enum.any?(actions, &String.contains?(&1, "cap table"))
    end

    test "generates deal-type-specific next steps for partnership" do
      result = ExecutiveFrame.generate(%{"deal_type" => :partnership})
      # 3 base steps + 2 partnership-specific
      assert length(result.next_steps) == 5
      actions = Enum.map(result.next_steps, & &1.action)
      assert Enum.any?(actions, &String.contains?(&1, "partnership scope"))
    end

    test "generates default next steps for other deal type" do
      result = ExecutiveFrame.generate(%{"deal_type" => :other})
      # 3 base + 1 "other"
      assert length(result.next_steps) == 4
    end

    test "risk rating rationale describes active factors" do
      intake = %{
        "key_people" => [],
        "jurisdiction" => "unknown"
      }

      result = ExecutiveFrame.generate(intake)
      assert String.contains?(result.risk_rating.rationale, "Key personnel")
      assert String.contains?(result.risk_rating.rationale, "Jurisdiction unclear")
    end

    test "risk rating rationale describes no factors when none active" do
      intake = %{
        "key_people" => ["Alice"],
        "jurisdiction" => "US",
        "urgency" => :standard,
        "deal_type" => :acquisition,
        "risk_hypothesis" => "This is a detailed risk hypothesis that is longer than 80 characters to avoid penalty."
      }

      result = ExecutiveFrame.generate(intake)

      assert result.risk_rating.rationale ==
               "Base risk score with no additional risk factors identified."
    end
  end

  describe "compute_score/1" do
    test "computes base score with full good intake" do
      intake = %{
        "key_people" => ["John Doe"],
        "jurisdiction" => "US",
        "urgency" => :standard,
        "deal_size_range" => :range_1m_10m,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses.",
        "deal_type" => :acquisition
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 50
    end

    test "adds 10 for missing key_people (empty list)" do
      intake = %{
        "key_people" => [],
        "jurisdiction" => "US",
        "urgency" => :standard,
        "deal_type" => :acquisition,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 60
    end

    test "adds 10 for missing key_people (nil)" do
      intake = %{
        "key_people" => nil,
        "jurisdiction" => "US",
        "urgency" => :standard,
        "deal_type" => :acquisition,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 60
    end

    test "adds 10 for missing key_people (empty string)" do
      intake = %{
        "key_people" => "",
        "jurisdiction" => "US",
        "urgency" => :standard,
        "deal_type" => :acquisition,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 60
    end

    test "adds 10 for unknown jurisdiction" do
      intake = %{
        "key_people" => ["John Doe"],
        "jurisdiction" => "unknown",
        "urgency" => :standard,
        "deal_type" => :acquisition,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 60
    end

    test "adds 10 for empty jurisdiction" do
      intake = %{
        "key_people" => ["John Doe"],
        "jurisdiction" => "",
        "urgency" => :standard,
        "deal_type" => :acquisition,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 60
    end

    test "adds 10 for n/a jurisdiction" do
      intake = %{
        "key_people" => ["John Doe"],
        "jurisdiction" => "N/A",
        "urgency" => :standard,
        "deal_type" => :acquisition,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 60
    end

    test "adds 10 for tbd jurisdiction" do
      intake = %{
        "key_people" => ["John Doe"],
        "jurisdiction" => "TBD",
        "urgency" => :standard,
        "deal_type" => :acquisition,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 60
    end

    test "adds 10 for urgent priority" do
      intake = %{
        "key_people" => ["John Doe"],
        "jurisdiction" => "US",
        "urgency" => :urgent,
        "deal_type" => :acquisition,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 60
    end

    test "adds 5 for large deal (over 50M)" do
      intake = %{
        "key_people" => ["John Doe"],
        "jurisdiction" => "US",
        "urgency" => :standard,
        "deal_size_range" => :over_50m,
        "deal_type" => :acquisition,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 55
    end

    test "adds 10 for short risk hypothesis" do
      intake = %{
        "key_people" => ["John Doe"],
        "jurisdiction" => "US",
        "urgency" => :standard,
        "deal_type" => :acquisition,
        "risk_hypothesis" => "Short hypothesis"
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 60
    end

    test "adds 5 for other deal type" do
      intake = %{
        "key_people" => ["John Doe"],
        "jurisdiction" => "US",
        "urgency" => :standard,
        "deal_type" => :other,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 55
    end

    test "compounds multiple risk factors" do
      intake = %{
        "key_people" => [],
        "jurisdiction" => "unknown",
        "urgency" => :urgent,
        "deal_size_range" => :over_50m,
        "risk_hypothesis" => "Short",
        "deal_type" => :other
      }

      score = ExecutiveFrame.compute_score(intake)
      # 50 + 10 + 10 + 10 + 5 + 10 + 5 = 100
      assert score == 100
    end

    test "handles missing fields with correct penalties" do
      score = ExecutiveFrame.compute_score(%{})
      assert is_integer(score)
      # Empty intake: missing people (+10), unclear jurisdiction (+10),
      # short hypothesis (+10), other deal type (+5) = 50 + 35 = 85
      assert score == 85
    end

    test "enforces max bound at 100" do
      intake_max = %{
        "key_people" => [],
        "jurisdiction" => "unknown",
        "urgency" => :urgent,
        "deal_size_range" => :over_50m,
        "risk_hypothesis" => "",
        "deal_type" => :other
      }

      score_max = ExecutiveFrame.compute_score(intake_max)
      assert score_max <= 100
      assert score_max >= 0
    end

    test "does not trigger urgency with string value" do
      intake = %{
        "key_people" => ["John Doe"],
        "jurisdiction" => "US",
        "urgency" => "urgent",
        "deal_type" => :acquisition,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 50
    end

    test "does not trigger large deal with string value" do
      intake = %{
        "key_people" => ["John Doe"],
        "jurisdiction" => "US",
        "urgency" => :standard,
        "deal_size_range" => "over_50m",
        "deal_type" => :acquisition,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 50
    end

    test "supports atom keys in intake" do
      intake = %{
        key_people: ["John Doe"],
        jurisdiction: "US",
        urgency: :urgent,
        deal_type: :acquisition,
        risk_hypothesis:
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      assert score == 60
    end

    test "default deal_type triggers other penalty when missing" do
      intake = %{
        "key_people" => ["John Doe"],
        "jurisdiction" => "US",
        "urgency" => :standard,
        "risk_hypothesis" =>
          "This is a detailed risk hypothesis that is longer than 80 characters to avoid the penalty for short hypotheses."
      }

      score = ExecutiveFrame.compute_score(intake)
      # 50 + 5 (no deal_type → default :other) = 55
      assert score == 55
    end
  end

  describe "score_label/1" do
    test "returns A for scores 0-20" do
      assert ExecutiveFrame.score_label(0) == "A"
      assert ExecutiveFrame.score_label(10) == "A"
      assert ExecutiveFrame.score_label(20) == "A"
    end

    test "returns B for scores 21-40" do
      assert ExecutiveFrame.score_label(21) == "B"
      assert ExecutiveFrame.score_label(30) == "B"
      assert ExecutiveFrame.score_label(40) == "B"
    end

    test "returns C for scores 41-60" do
      assert ExecutiveFrame.score_label(41) == "C"
      assert ExecutiveFrame.score_label(50) == "C"
      assert ExecutiveFrame.score_label(60) == "C"
    end

    test "returns D for scores 61-80" do
      assert ExecutiveFrame.score_label(61) == "D"
      assert ExecutiveFrame.score_label(70) == "D"
      assert ExecutiveFrame.score_label(80) == "D"
    end

    test "returns F for scores above 80" do
      assert ExecutiveFrame.score_label(81) == "F"
      assert ExecutiveFrame.score_label(90) == "F"
      assert ExecutiveFrame.score_label(100) == "F"
    end
  end

  describe "score_description/1" do
    test "returns Low Risk for scores 0-20" do
      assert ExecutiveFrame.score_description(0) == "Low Risk"
      assert ExecutiveFrame.score_description(10) == "Low Risk"
      assert ExecutiveFrame.score_description(20) == "Low Risk"
    end

    test "returns Moderate Risk for scores 21-40" do
      assert ExecutiveFrame.score_description(21) == "Moderate Risk"
      assert ExecutiveFrame.score_description(30) == "Moderate Risk"
      assert ExecutiveFrame.score_description(40) == "Moderate Risk"
    end

    test "returns Elevated Risk for scores 41-60" do
      assert ExecutiveFrame.score_description(41) == "Elevated Risk"
      assert ExecutiveFrame.score_description(50) == "Elevated Risk"
      assert ExecutiveFrame.score_description(60) == "Elevated Risk"
    end

    test "returns High Risk for scores 61-80" do
      assert ExecutiveFrame.score_description(61) == "High Risk"
      assert ExecutiveFrame.score_description(70) == "High Risk"
      assert ExecutiveFrame.score_description(80) == "High Risk"
    end

    test "returns Critical Risk for scores above 80" do
      assert ExecutiveFrame.score_description(81) == "Critical Risk"
      assert ExecutiveFrame.score_description(90) == "Critical Risk"
      assert ExecutiveFrame.score_description(100) == "Critical Risk"
    end
  end

  describe "edge cases and robustness" do
    test "handles very large deal sizes" do
      intake = %{
        "deal_size_usd" => 1_000_000_000_000,
        "target_company" => "Large Corp"
      }

      result = ExecutiveFrame.generate(intake)
      assert %{risk_rating: %{score: score}} = result
      assert is_integer(score)
    end

    test "handles negative deal sizes" do
      intake = %{
        "deal_size_usd" => -1000,
        "target_company" => "Negative Corp"
      }

      result = ExecutiveFrame.generate(intake)
      assert %{risk_rating: %{score: score}} = result
      assert is_integer(score)
    end

    test "handles complex data structures in intake" do
      intake = %{
        "deal_name" => "Complex Deal",
        "metadata" => %{
          "nested" => %{"deep" => "value"},
          "list" => [1, 2, 3]
        },
        "key_people" => ["Person 1", "Person 2"]
      }

      result = ExecutiveFrame.generate(intake)
      assert %{risk_rating: %{score: score}} = result
      assert is_integer(score)
    end

    test "handles string keys vs atom keys" do
      string_intake = %{
        "deal_name" => "String Keys",
        "urgency" => :urgent
      }

      atom_intake = %{
        deal_name: "Atom Keys",
        urgency: :urgent
      }

      result1 = ExecutiveFrame.generate(string_intake)
      result2 = ExecutiveFrame.generate(atom_intake)

      assert %{risk_rating: %{score: score1}} = result1
      assert %{risk_rating: %{score: score2}} = result2
      assert is_integer(score1)
      assert is_integer(score2)
    end

    test "risk rating contains correct label for base score" do
      intake = %{
        "key_people" => ["Alice"],
        "jurisdiction" => "US",
        "urgency" => :standard,
        "deal_type" => :acquisition,
        "risk_hypothesis" => "This is a detailed risk hypothesis that is longer than 80 characters to avoid penalty."
      }

      result = ExecutiveFrame.generate(intake)
      assert result.risk_rating.score == 50
      assert result.risk_rating.label == "C"
    end
  end
end
