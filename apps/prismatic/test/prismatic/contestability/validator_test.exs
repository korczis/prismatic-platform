defmodule Prismatic.Contestability.ValidatorTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias Prismatic.Contestability.{DecisionArtifact, Validator}

  @valid_attrs %{
    claim: "Entity is low-risk",
    confidence: 0.7,
    uncertainty: "3 of 5 sources checked; 2 sources timed out",
    evidence_lineage: [
      %{source: "ares", ref: "ICO:12345678", retrieved_at: ~U[2026-03-27 10:00:00Z]},
      %{source: "justice", ref: "CASE:99887766", retrieved_at: ~U[2026-03-27 10:01:00Z]}
    ],
    dissent: [
      %{position: "Could be medium-risk given incomplete sources", source: "completeness_check"}
    ],
    alternative_hypotheses: ["Medium-risk with monitoring recommended"],
    accountability: %{producer: "risk-intelligence-commander", version: "2.0.0"},
    decision_context: %{case_id: "case-001"}
  }

  defp make_artifact(overrides \\ %{}) do
    attrs = Map.merge(@valid_attrs, overrides)
    {:ok, artifact} = DecisionArtifact.new(attrs)
    artifact
  end

  describe "validate/1 — clean artifact" do
    test "returns empty list for valid artifact" do
      artifact = make_artifact()
      assert Validator.validate(artifact) == []
    end

    test "valid?/1 returns true for clean artifact" do
      assert Validator.valid?(make_artifact())
    end
  end

  describe "validate/1 — missing dissent (Appeal Impossibility)" do
    test "detects empty dissent list" do
      artifact = make_artifact(%{dissent: []})
      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v ->
               v.check == "empty_dissent" and v.failure_mode == :appeal_impossibility
             end)
    end

    test "detects hollow dissent (empty position)" do
      artifact = make_artifact(%{dissent: [%{position: "", source: "fake"}]})
      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v ->
               v.check == "hollow_dissent" and v.failure_mode == :appeal_impossibility
             end)
    end

    test "detects dissent with nil position" do
      artifact = make_artifact(%{dissent: [%{position: nil, source: "check"}]})
      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v -> v.check == "hollow_dissent" end)
    end
  end

  describe "validate/1 — missing evidence (Opaque Score Authority)" do
    test "detects empty evidence lineage" do
      artifact = make_artifact(%{evidence_lineage: []})
      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v ->
               v.check == "empty_evidence_lineage" and v.failure_mode == :opaque_score_authority
             end)
    end

    test "detects evidence with missing source" do
      artifact =
        make_artifact(%{
          evidence_lineage: [%{source: "", ref: "ref-1", retrieved_at: ~U[2026-01-01 00:00:00Z]}]
        })

      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v -> v.check == "incomplete_evidence_ref" end)
    end

    test "detects evidence with missing ref" do
      artifact =
        make_artifact(%{
          evidence_lineage: [%{source: "ares", ref: nil, retrieved_at: ~U[2026-01-01 00:00:00Z]}]
        })

      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v -> v.check == "incomplete_evidence_ref" end)
    end
  end

  describe "validate/1 — missing accountability (Responsibility Dilution)" do
    test "detects anonymous producer" do
      artifact = make_artifact(%{accountability: %{producer: "", version: "1.0"}})
      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v ->
               v.check == "anonymous_producer" and v.failure_mode == :responsibility_dilution
             end)
    end

    test "detects nil producer" do
      artifact = make_artifact(%{accountability: %{producer: nil, version: "1.0"}})
      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v -> v.check == "anonymous_producer" end)
    end
  end

  describe "validate/1 — zero uncertainty (False Neutrality)" do
    test "detects empty uncertainty string" do
      artifact = make_artifact(%{uncertainty: ""})
      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v ->
               v.check == "zero_uncertainty" and v.failure_mode == :false_neutrality
             end)
    end

    test "detects whitespace-only uncertainty" do
      artifact = make_artifact(%{uncertainty: "   "})
      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v -> v.check == "zero_uncertainty" end)
    end
  end

  describe "validate/1 — overconfidence (Proxy Target Corruption)" do
    test "detects >0.95 confidence with <3 evidence sources" do
      artifact = make_artifact(%{confidence: 0.97})
      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v ->
               v.check == "overconfident_thin_evidence" and
                 v.failure_mode == :proxy_target_corruption
             end)
    end

    test "detects >0.9 confidence with single evidence source" do
      artifact =
        make_artifact(%{
          confidence: 0.92,
          evidence_lineage: [
            %{source: "only_one", ref: "ref", retrieved_at: ~U[2026-01-01 00:00:00Z]}
          ]
        })

      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v ->
               v.check == "overconfident_minimal_evidence" and
                 v.failure_mode == :proxy_target_corruption
             end)
    end

    test "allows high confidence with sufficient evidence" do
      artifact =
        make_artifact(%{
          confidence: 0.96,
          evidence_lineage: [
            %{source: "a", ref: "1", retrieved_at: ~U[2026-01-01 00:00:00Z]},
            %{source: "b", ref: "2", retrieved_at: ~U[2026-01-01 00:00:00Z]},
            %{source: "c", ref: "3", retrieved_at: ~U[2026-01-01 00:00:00Z]}
          ]
        })

      violations = Validator.validate(artifact)
      refute Enum.any?(violations, fn v -> v.failure_mode == :proxy_target_corruption end)
    end

    test "detects confidence out of range" do
      artifact = make_artifact(%{confidence: 1.5})
      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v -> v.check == "confidence_out_of_range" end)
    end

    test "detects negative confidence" do
      artifact = make_artifact(%{confidence: -0.1})
      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v -> v.check == "confidence_out_of_range" end)
    end
  end

  describe "validate/1 — no alternatives (Feedback Loop Poisoning)" do
    test "detects no alternatives with high confidence" do
      artifact = make_artifact(%{alternative_hypotheses: [], confidence: 0.85})
      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v ->
               v.check == "no_alternatives_high_confidence" and
                 v.failure_mode == :feedback_loop_poisoning
             end)
    end

    test "allows empty alternatives with low confidence" do
      artifact = make_artifact(%{alternative_hypotheses: [], confidence: 0.5})
      violations = Validator.validate(artifact)

      refute Enum.any?(violations, fn v -> v.failure_mode == :feedback_loop_poisoning end)
    end
  end

  describe "validate/1 — collapsed reasoning (Audit Without Contestability)" do
    test "detects rubber-stamp decision" do
      artifact =
        make_artifact(%{
          dissent: [],
          alternative_hypotheses: [],
          evidence_lineage: [%{source: "a", ref: "1", retrieved_at: ~U[2026-01-01 00:00:00Z]}]
        })

      violations = Validator.validate(artifact)

      assert Enum.any?(violations, fn v ->
               v.check == "collapsed_reasoning" and
                 v.failure_mode == :audit_without_contestability
             end)
    end

    test "does not flag when dissent exists" do
      artifact =
        make_artifact(%{
          alternative_hypotheses: [],
          evidence_lineage: [%{source: "a", ref: "1", retrieved_at: ~U[2026-01-01 00:00:00Z]}]
        })

      violations = Validator.validate(artifact)
      refute Enum.any?(violations, fn v -> v.check == "collapsed_reasoning" end)
    end
  end

  describe "validate/1 — all checks run" do
    test "reports multiple violations simultaneously" do
      artifact =
        make_artifact(%{
          dissent: [],
          evidence_lineage: [],
          accountability: %{producer: "", version: ""},
          uncertainty: "",
          confidence: 0.99,
          alternative_hypotheses: []
        })

      violations = Validator.validate(artifact)

      failure_modes = Enum.map(violations, & &1.failure_mode) |> Enum.uniq()

      assert :appeal_impossibility in failure_modes
      assert :opaque_score_authority in failure_modes
      assert :responsibility_dilution in failure_modes
      assert :false_neutrality in failure_modes
    end

    test "every violation has required structure" do
      artifact = make_artifact(%{dissent: [], evidence_lineage: [], uncertainty: ""})
      violations = Validator.validate(artifact)

      for v <- violations do
        assert is_binary(v.check)
        assert is_atom(v.failure_mode)
        assert is_binary(v.message)
        assert v.severity in [:critical, :warning]
      end
    end
  end

  describe "valid?/1" do
    test "returns false for invalid artifact" do
      refute Validator.valid?(make_artifact(%{dissent: []}))
    end
  end
end
