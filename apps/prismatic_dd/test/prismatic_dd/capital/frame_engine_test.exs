defmodule PrismaticDd.Capital.FrameEngineTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Capital.Frame
  alias PrismaticDd.Capital.FrameEngine

  @base_intake %{
    transaction_type: :acquisition,
    capital_size_range: :range_10m_50m,
    jurisdiction: "Czech Republic",
    target_entity: "Acme Corp s.r.o.",
    stakeholders: ["Jan Novak", "Eva Svobodova"],
    risk_hypothesis:
      "Target entity has undisclosed liabilities from 2023 restructuring that may significantly affect valuation and deal terms",
    urgency_level: :standard,
    confidentiality_level: :standard
  }

  describe "engine_version/0" do
    test "returns a semantic version string" do
      version = FrameEngine.engine_version()
      assert is_binary(version)
      assert Regex.match?(~r/^\d+\.\d+\.\d+$/, version)
    end

    test "current version is 1.0.0" do
      assert FrameEngine.engine_version() == "1.0.0"
    end
  end

  describe "scoring_hash/0" do
    test "returns a non-empty string" do
      hash = FrameEngine.scoring_hash()
      assert is_binary(hash)
      assert byte_size(hash) > 0
    end

    test "is deterministic across calls" do
      assert FrameEngine.scoring_hash() == FrameEngine.scoring_hash()
    end
  end

  describe "scoring_parameters/0" do
    test "returns a list of tuples" do
      params = FrameEngine.scoring_parameters()
      assert is_list(params)
      assert length(params) > 0

      for {key, _value} <- params do
        assert is_binary(key)
      end
    end

    test "includes all critical scoring dimensions" do
      keys = FrameEngine.scoring_parameters() |> Enum.map(&elem(&1, 0))

      assert "engine_version" in keys
      assert "structural_base" in keys
      assert "reputational_base" in keys
      assert "recommendation_proceed_threshold" in keys
      assert "recommendation_conditional_threshold" in keys
      assert "high_risk_jurisdictions" in keys
      assert "reputational_keywords" in keys
      assert "hypothesis_min_length" in keys
      assert "severity_multipliers" in keys
      assert "min_confidence_threshold" in keys
    end
  end

  describe "version fields in generated frames" do
    test "generated frame includes engine_version" do
      frame = FrameEngine.generate("case-ver", @base_intake)
      assert frame.engine_version == FrameEngine.engine_version()
    end

    test "generated frame includes scoring_hash" do
      frame = FrameEngine.generate("case-ver", @base_intake)
      assert frame.scoring_hash == FrameEngine.scoring_hash()
    end

    test "engine_version and scoring_hash are consistent across frames" do
      frame1 = FrameEngine.generate("case-a", @base_intake)
      frame2 = FrameEngine.generate("case-b", %{@base_intake | jurisdiction: "unknown"})

      assert frame1.engine_version == frame2.engine_version
      assert frame1.scoring_hash == frame2.scoring_hash
    end
  end

  describe "determinism" do
    test "same input produces identical frame" do
      frame1 = FrameEngine.generate("case-001", @base_intake)
      frame2 = FrameEngine.generate("case-001", @base_intake)

      assert frame1.inputs_hash == frame2.inputs_hash
      assert frame1.structural_fragility_score == frame2.structural_fragility_score
      assert frame1.reputational_instability_score == frame2.reputational_instability_score
      assert frame1.recommendation == frame2.recommendation
      assert frame1.scenarios == frame2.scenarios
      assert frame1.red_flags == frame2.red_flags
      assert frame1.conflict_vector_map == frame2.conflict_vector_map
    end

    test "same input with reordered stakeholders produces identical hash" do
      intake_a = %{@base_intake | stakeholders: ["Zara", "Anna", "Mark"]}
      intake_b = %{@base_intake | stakeholders: ["Mark", "Anna", "Zara"]}

      hash_a = FrameEngine.compute_inputs_hash(intake_a)
      hash_b = FrameEngine.compute_inputs_hash(intake_b)

      assert hash_a == hash_b
    end

    test "different inputs produce different hashes" do
      hash_a = FrameEngine.compute_inputs_hash(@base_intake)
      hash_b = FrameEngine.compute_inputs_hash(%{@base_intake | target_entity: "Other Corp"})

      refute hash_a == hash_b
    end

    test "whitespace normalization does not affect hash" do
      intake_trimmed = %{@base_intake | target_entity: "Acme Corp"}
      intake_padded = %{@base_intake | target_entity: "  Acme Corp  "}

      hash_a = FrameEngine.compute_inputs_hash(intake_trimmed)
      hash_b = FrameEngine.compute_inputs_hash(intake_padded)

      assert hash_a == hash_b
    end
  end

  describe "structural_fragility_score" do
    test "always between 0 and 100" do
      for intake <- test_intakes() do
        score = FrameEngine.compute_structural_fragility(intake)
        assert score >= 0 and score <= 100, "Score #{score} out of bounds for #{inspect(intake)}"
      end
    end

    test "base case with full data starts at 30" do
      score = FrameEngine.compute_structural_fragility(@base_intake)
      assert score == 30
    end

    test "missing stakeholders adds 15" do
      intake = %{@base_intake | stakeholders: []}
      score = FrameEngine.compute_structural_fragility(intake)
      assert score == 30 + 15
    end

    test "unclear jurisdiction adds 12" do
      intake = %{@base_intake | jurisdiction: "unknown"}
      score = FrameEngine.compute_structural_fragility(intake)
      assert score == 30 + 12
    end

    test "urgent timeline adds 10" do
      intake = %{@base_intake | urgency_level: :urgent}
      score = FrameEngine.compute_structural_fragility(intake)
      assert score == 30 + 10
    end

    test "critical timeline adds 15" do
      intake = %{@base_intake | urgency_level: :critical}
      score = FrameEngine.compute_structural_fragility(intake)
      assert score == 30 + 15
    end

    test "large capital adds 10" do
      intake = %{@base_intake | capital_size_range: :over_100m}
      score = FrameEngine.compute_structural_fragility(intake)
      assert score == 30 + 10
    end

    test "other transaction type adds 8" do
      intake = %{@base_intake | transaction_type: :other}
      score = FrameEngine.compute_structural_fragility(intake)
      assert score == 30 + 8
    end

    test "short hypothesis adds 10" do
      intake = %{@base_intake | risk_hypothesis: "Short hypothesis under eighty characters."}
      score = FrameEngine.compute_structural_fragility(intake)
      assert score == 30 + 10
    end
  end

  describe "reputational_instability_score" do
    test "always between 0 and 100" do
      for intake <- test_intakes() do
        score = FrameEngine.compute_reputational_instability(intake)
        assert score >= 0 and score <= 100, "Score #{score} out of bounds"
      end
    end

    test "base case starts at 20" do
      score = FrameEngine.compute_reputational_instability(@base_intake)
      assert score == 20
    end

    test "missing stakeholders adds 20" do
      intake = %{@base_intake | stakeholders: []}
      score = FrameEngine.compute_reputational_instability(intake)
      assert score == 20 + 20
    end

    test "fraud keyword in hypothesis adds 15" do
      intake = %{
        @base_intake
        | risk_hypothesis:
            "Suspected fraud in financial reporting over three fiscal years causing material understatement of liabilities"
      }

      score = FrameEngine.compute_reputational_instability(intake)
      assert score == 20 + 15
    end

    test "multiple reputational keywords capped at 30" do
      intake = %{
        @base_intake
        | risk_hypothesis:
            "Fraud and scandal involving criminal embezzlement across multiple jurisdictions affecting investor confidence"
      }

      score = FrameEngine.compute_reputational_instability(intake)
      # base 20 + 30 (capped) = 50
      assert score == 50
    end

    test "high risk jurisdiction adds 15" do
      intake = %{@base_intake | jurisdiction: "cayman"}
      score = FrameEngine.compute_reputational_instability(intake)
      assert score == 20 + 15
    end

    test "highly restricted confidentiality adds 10" do
      intake = %{@base_intake | confidentiality_level: :highly_restricted}
      score = FrameEngine.compute_reputational_instability(intake)
      assert score == 20 + 10
    end
  end

  describe "generate/2" do
    test "returns a %Frame{} struct" do
      frame = FrameEngine.generate("case-001", @base_intake)
      assert %Frame{} = frame
    end

    test "case_id matches input" do
      frame = FrameEngine.generate("my-case-id", @base_intake)
      assert frame.case_id == "my-case-id"
    end

    test "generated_at is a DateTime" do
      frame = FrameEngine.generate("case-001", @base_intake)
      assert %DateTime{} = frame.generated_at
    end

    test "inputs_hash is a non-empty string" do
      frame = FrameEngine.generate("case-001", @base_intake)
      assert is_binary(frame.inputs_hash)
      assert frame.inputs_hash != ""
    end

    test "always produces exactly 3 scenarios" do
      for intake <- test_intakes() do
        frame = FrameEngine.generate("case-test", intake)
        assert length(frame.scenarios) == 3
      end
    end

    test "scenarios have correct types" do
      frame = FrameEngine.generate("case-001", @base_intake)
      types = Enum.map(frame.scenarios, & &1.type)
      assert :conservative in types
      assert :realistic in types
      assert :stress in types
    end

    test "recommendation is always a valid enum" do
      for intake <- test_intakes() do
        frame = FrameEngine.generate("case-test", intake)
        assert frame.recommendation in [:proceed, :proceed_with_conditions, :halt]
      end
    end

    test "low risk intake produces :proceed recommendation" do
      frame = FrameEngine.generate("case-001", @base_intake)
      # structural=30, reputational=20, avg=25 -> proceed
      assert frame.recommendation == :proceed
    end

    test "high risk intake produces :halt recommendation" do
      intake = %{
        @base_intake
        | stakeholders: [],
          jurisdiction: "cayman",
          urgency_level: :critical,
          capital_size_range: :over_100m,
          risk_hypothesis: "Fraud and scandal",
          transaction_type: :other,
          confidentiality_level: :highly_restricted
      }

      frame = FrameEngine.generate("case-high-risk", intake)
      assert frame.recommendation == :halt
    end

    test "insufficiency detected when target_entity missing" do
      intake = %{@base_intake | target_entity: ""}
      frame = FrameEngine.generate("case-insuff", intake)
      assert frame.insufficiency == true
      assert "Target entity not specified" in frame.insufficiency_reasons
    end

    test "insufficiency detected when risk_hypothesis missing" do
      intake = %{@base_intake | risk_hypothesis: ""}
      frame = FrameEngine.generate("case-insuff", intake)
      assert frame.insufficiency == true
      assert "Risk hypothesis not provided" in frame.insufficiency_reasons
    end

    test "no insufficiency when all data present" do
      frame = FrameEngine.generate("case-001", @base_intake)
      assert frame.insufficiency == false
      assert frame.insufficiency_reasons == []
    end

    test "red_flags is a list of maps with required keys" do
      intake = %{@base_intake | stakeholders: [], jurisdiction: "unknown"}
      frame = FrameEngine.generate("case-flags", intake)

      for flag <- frame.red_flags do
        assert Map.has_key?(flag, :name)
        assert Map.has_key?(flag, :severity)
        assert Map.has_key?(flag, :evidence_refs)
        assert flag.severity in [:low, :medium, :high, :critical]
        assert is_list(flag.evidence_refs)
      end
    end

    test "conflict_vector_map is a list of maps with required keys" do
      intake = %{@base_intake | stakeholders: [], urgency_level: :critical}
      frame = FrameEngine.generate("case-vectors", intake)

      for vector <- frame.conflict_vector_map do
        assert Map.has_key?(vector, :source)
        assert Map.has_key?(vector, :target)
        assert Map.has_key?(vector, :type)
        assert Map.has_key?(vector, :severity)
      end
    end

    test "capital_exposure_summary is a non-empty string" do
      frame = FrameEngine.generate("case-001", @base_intake)
      assert is_binary(frame.capital_exposure_summary)
      assert frame.capital_exposure_summary != ""
    end
  end

  describe "normalize/1" do
    test "trims jurisdiction whitespace" do
      n = FrameEngine.normalize(%{@base_intake | jurisdiction: "  Czech Republic  "})
      assert n.jurisdiction == "czech republic"
    end

    test "downcases jurisdiction" do
      n = FrameEngine.normalize(%{@base_intake | jurisdiction: "DELAWARE"})
      assert n.jurisdiction == "delaware"
    end

    test "trims target_entity" do
      n = FrameEngine.normalize(%{@base_intake | target_entity: "  Acme  "})
      assert n.target_entity == "Acme"
    end

    test "sorts stakeholders alphabetically" do
      n = FrameEngine.normalize(%{@base_intake | stakeholders: ["Zara", "Anna", "Mark"]})
      assert n.stakeholders == ["Anna", "Mark", "Zara"]
    end

    test "removes empty stakeholder entries" do
      n = FrameEngine.normalize(%{@base_intake | stakeholders: ["Valid", "", "  "]})
      assert n.stakeholders == ["Valid"]
    end
  end

  describe "telemetry includes version metadata" do
    test "frame_generated telemetry event contains engine_version and scoring_hash" do
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-version-#{inspect(ref)}",
        [:prismatic, :dd, :capital, :frame_generated],
        fn _event, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_metadata, metadata})
        end,
        nil
      )

      FrameEngine.generate("case-telemetry", @base_intake)

      assert_receive {:telemetry_metadata, metadata}, 1000
      assert metadata.engine_version == FrameEngine.engine_version()
      assert metadata.scoring_hash == FrameEngine.scoring_hash()

      :telemetry.detach("test-version-#{inspect(ref)}")
    end
  end

  # Generate a variety of intakes for property-like testing
  defp test_intakes do
    [
      @base_intake,
      %{@base_intake | stakeholders: []},
      %{@base_intake | jurisdiction: "unknown"},
      %{@base_intake | urgency_level: :critical},
      %{@base_intake | capital_size_range: :over_100m},
      %{@base_intake | transaction_type: :other},
      %{@base_intake | risk_hypothesis: "Short hyp."},
      %{@base_intake | confidentiality_level: :highly_restricted},
      %{@base_intake | jurisdiction: "cayman"},
      %{
        @base_intake
        | risk_hypothesis:
            "Suspected fraud and criminal conduct across borders over multiple years causing significant damage"
      },
      %{
        @base_intake
        | stakeholders: [],
          jurisdiction: "unknown",
          urgency_level: :critical,
          capital_size_range: :over_100m,
          transaction_type: :other,
          risk_hypothesis: "Short",
          confidentiality_level: :highly_restricted
      }
    ]
  end
end
