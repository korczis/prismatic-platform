defmodule IR.EvidenceTest do
  @moduledoc """
  Test suite for IR.Evidence cognitive primitive.

  Validates evidence creation, validation, quality inference, and telemetry integration.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias IR.Evidence

  # === Basic Creation Tests ===

  describe "new/1" do
    test "creates valid evidence with required fields" do
      attrs = %{
        content: "API endpoint /health returned 200 OK",
        source_type: :observation,
        confidence: 0.95,
        source_id: "api_monitor"
      }

      assert {:ok, evidence} = Evidence.new(attrs)
      assert evidence.content == attrs.content
      assert evidence.source_type == :observation
      assert evidence.confidence == 0.95
      assert evidence.source_id == "api_monitor"
      # Inferred from high confidence + observation
      assert evidence.quality == :high
      assert evidence.validation_status == :pending
      assert is_binary(evidence.id)
      assert %DateTime{} = evidence.timestamp
    end

    test "fails with missing required fields" do
      attrs = %{content: "Some content"}
      assert {:error, changeset} = Evidence.new(attrs)
      assert changeset.errors[:source_type]
      assert changeset.errors[:confidence]
      assert changeset.errors[:source_id]
    end

    test "fails with confidence outside 0.0-1.0 range" do
      attrs = %{
        content: "Test content",
        source_type: :observation,
        # Invalid
        confidence: 1.5,
        source_id: "test_source"
      }

      assert {:error, changeset} = Evidence.new(attrs)
      assert changeset.errors[:confidence]
    end

    test "fails with empty content" do
      attrs = %{
        # Whitespace only
        content: "   ",
        source_type: :observation,
        confidence: 0.8,
        source_id: "test_source"
      }

      assert {:error, changeset} = Evidence.new(attrs)
      assert changeset.errors[:content]
    end

    test "fails with invalid source_id format" do
      attrs = %{
        content: "Test content",
        source_type: :observation,
        confidence: 0.8,
        # Contains space and exclamation
        source_id: "invalid source!"
      }

      assert {:error, changeset} = Evidence.new(attrs)
      assert changeset.errors[:source_id]
    end
  end

  # === Quality Inference Tests ===

  describe "infer_quality/1" do
    test "infers high quality for high-confidence observation" do
      evidence = %Evidence{confidence: 0.95, source_type: :observation}
      assert Evidence.infer_quality(evidence) == :high
    end

    test "infers high quality for high-confidence reasoning" do
      evidence = %Evidence{confidence: 0.85, source_type: :reasoning}
      assert Evidence.infer_quality(evidence) == :high
    end

    test "infers medium quality for medium-confidence agent output" do
      evidence = %Evidence{confidence: 0.75, source_type: :agent_output}
      assert Evidence.infer_quality(evidence) == :medium
    end

    test "infers unreliable quality for low confidence" do
      evidence = %Evidence{confidence: 0.2, source_type: :external}
      assert Evidence.infer_quality(evidence) == :unreliable
    end

    test "infers medium quality for borderline cases" do
      evidence = %Evidence{confidence: 0.6, source_type: :external}
      assert Evidence.infer_quality(evidence) == :medium
    end
  end

  # === Lineage and Derivation Tests ===

  describe "derive_from/2" do
    test "creates derived evidence with parent lineage" do
      parent = %Evidence{id: "parent-evidence-123"}

      attrs = %{
        content: "Analysis suggests correlation",
        source_type: :reasoning,
        confidence: 0.8,
        source_id: "analysis_engine",
        derivation_method: "correlation_analysis"
      }

      assert {:ok, derived} = Evidence.derive_from(parent, attrs)
      assert derived.parent_evidence_ids == ["parent-evidence-123"]
      assert derived.derivation_method == "correlation_analysis"
      assert derived.content == attrs.content
    end

    test "sets default derivation method if not provided" do
      parent = %Evidence{id: "parent-123"}

      attrs = %{
        content: "Derived insight",
        source_type: :reasoning,
        confidence: 0.7,
        source_id: "reasoning_engine"
      }

      assert {:ok, derived} = Evidence.derive_from(parent, attrs)
      assert derived.derivation_method == "derived"
    end

    test "rejects parent with nil id" do
      parent = %Evidence{id: nil}

      attrs = %{
        content: "Should not be created",
        source_type: :reasoning,
        confidence: 0.7,
        source_id: "reasoning_engine"
      }

      assert {:error, :parent_must_have_id} = Evidence.derive_from(parent, attrs)
    end

    test "preserves caller-supplied additional parent ids (multi-hop lineage)" do
      parent = %Evidence{id: "immediate-parent"}

      attrs = %{
        content: "Multi-hop derivation",
        source_type: :reasoning,
        confidence: 0.8,
        source_id: "reasoning_engine",
        parent_evidence_ids: ["ancestor-1", "ancestor-2"]
      }

      assert {:ok, derived} = Evidence.derive_from(parent, attrs)
      assert derived.parent_evidence_ids == ["immediate-parent", "ancestor-1", "ancestor-2"]
    end

    test "deduplicates parent id when caller already included it" do
      parent = %Evidence{id: "p1"}

      attrs = %{
        content: "Avoid duplicate parent",
        source_type: :reasoning,
        confidence: 0.8,
        source_id: "reasoning_engine",
        parent_evidence_ids: ["p1", "p2"]
      }

      assert {:ok, derived} = Evidence.derive_from(parent, attrs)
      assert derived.parent_evidence_ids == ["p1", "p2"]
    end
  end

  # === Validation Status Tests ===

  describe "update_validation_status/3" do
    test "updates validation status with metadata" do
      evidence = %Evidence{validation_status: :pending, validation_metadata: %{}}

      metadata = %{
        validator: "expert_reviewer",
        validated_at: DateTime.utc_now(),
        notes: "Verified through primary sources"
      }

      assert {:ok, updated} = Evidence.update_validation_status(evidence, :validated, metadata)
      assert updated.validation_status == :validated
      assert updated.validation_metadata[:validator] == "expert_reviewer"
      assert updated.validation_metadata[:notes] == "Verified through primary sources"
    end

    test "merges metadata with existing validation metadata" do
      existing_metadata = %{existing_field: "existing_value"}
      evidence = %Evidence{validation_metadata: existing_metadata}

      new_metadata = %{validator: "new_validator"}

      assert {:ok, updated} = Evidence.update_validation_status(evidence, :validated, new_metadata)
      assert updated.validation_metadata[:existing_field] == "existing_value"
      assert updated.validation_metadata[:validator] == "new_validator"
    end

    test "rejects invalid status atom via Ecto.Enum (does not silently mutate)" do
      evidence = %Evidence{validation_status: :pending, validation_metadata: %{}}

      assert {:error, %Ecto.Changeset{valid?: false} = cs} =
               Evidence.update_validation_status(evidence, :validatd, %{})

      assert cs.errors[:validation_status]
    end

    test "handles nil validation_metadata on existing evidence" do
      evidence = %Evidence{validation_status: :pending, validation_metadata: nil}

      assert {:ok, updated} =
               Evidence.update_validation_status(evidence, :validated, %{validator: "v1"})

      assert updated.validation_status == :validated
      assert updated.validation_metadata[:validator] == "v1"
    end
  end

  # === Utility Function Tests ===

  describe "high_confidence?/1" do
    test "returns true for high confidence evidence with good quality" do
      evidence = %Evidence{confidence: 0.9, quality: :high}
      assert Evidence.high_confidence?(evidence)

      evidence = %Evidence{confidence: 0.85, quality: :medium}
      assert Evidence.high_confidence?(evidence)
    end

    test "returns false for low confidence or poor quality" do
      evidence = %Evidence{confidence: 0.7, quality: :high}
      refute Evidence.high_confidence?(evidence)

      evidence = %Evidence{confidence: 0.9, quality: :unreliable}
      refute Evidence.high_confidence?(evidence)
    end
  end

  describe "reliable?/1" do
    test "returns true for validated evidence with good quality" do
      evidence = %Evidence{validation_status: :validated, quality: :high}
      assert Evidence.reliable?(evidence)

      evidence = %Evidence{validation_status: :validated, quality: :medium}
      assert Evidence.reliable?(evidence)
    end

    test "returns false for unvalidated or unreliable evidence" do
      evidence = %Evidence{validation_status: :pending, quality: :high}
      refute Evidence.reliable?(evidence)

      evidence = %Evidence{validation_status: :validated, quality: :unreliable}
      refute Evidence.reliable?(evidence)
    end
  end

  # === Property-Based Tests ===

  describe "property-based validation" do
    # Generators are constrained so every input is guaranteed valid — any
    # {:error, _} is a real regression, not a generator artefact, so the
    # property requires success on every iteration.
    property "every valid input produces an evidence with inferred quality consistent with confidence" do
      check all(
              content <- string(:alphanumeric, min_length: 1),
              confidence <- float(min: 0.0, max: 1.0),
              source_type <- member_of([:observation, :reasoning, :external, :agent_output]),
              source_id <- string(:alphanumeric, min_length: 1)
            ) do
        attrs = %{
          content: content,
          source_type: source_type,
          confidence: confidence,
          source_id: source_id
        }

        assert {:ok, evidence} = Evidence.new(attrs)
        assert evidence.confidence == confidence
        assert evidence.quality in [:high, :medium, :unreliable]
        # Quality-confidence consistency invariant must hold post-inference.
        if evidence.quality == :high, do: assert(evidence.confidence >= 0.8)
        if evidence.quality == :unreliable, do: assert(evidence.confidence <= 0.3)
      end
    end

    property "quality inference returns only values infer_quality/1 can produce" do
      check all(
              confidence <- float(min: 0.0, max: 1.0),
              source_type <- member_of([:observation, :reasoning, :external, :agent_output])
            ) do
        evidence = %Evidence{confidence: confidence, source_type: source_type}
        quality = Evidence.infer_quality(evidence)

        # infer_quality/1 never returns :low; assertion is tight so a future
        # regression returning :low would fail here instead of silently passing.
        assert quality in [:high, :medium, :unreliable]

        case {confidence, source_type} do
          {c, :observation} when c >= 0.9 -> assert quality == :high
          {c, :reasoning} when c >= 0.8 -> assert quality == :high
          {c, _} when c < 0.3 -> assert quality == :unreliable
          _ -> :ok
        end
      end
    end
  end
end
