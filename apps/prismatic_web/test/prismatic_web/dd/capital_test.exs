defmodule PrismaticWeb.DD.CapitalTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.Capital.CapitalCase
  alias PrismaticWeb.DD.Capital.CapitalEffectiveFrame
  alias PrismaticWeb.DD.Capital.CapitalFrame
  alias PrismaticWeb.DD.Capital.CapitalIntake
  alias PrismaticWeb.DD.Capital.CapitalOverride
  alias PrismaticWeb.DD.Capital.EvidenceRef
  alias PrismaticWeb.DD.Capital.VisibilityScope

  describe "EvidenceRef" do
    test "new/3 creates valid evidence reference" do
      assert {:ok, ref} = EvidenceRef.new(:dd_case, "case123", "intake_form")
      assert ref.source_kind == :dd_case
      assert ref.source_id == "case123"
      assert ref.ref == "intake_form"
      assert %DateTime{} = ref.captured_at
    end

    test "new/3 validates source_kind" do
      assert {:error, "Invalid source_kind"} = EvidenceRef.new(:invalid, "id", "ref")
    end

    test "new/3 validates parameters types" do
      assert {:error, "Invalid evidence reference parameters"} = EvidenceRef.new(:dd_case, 123, "ref")
    end
  end

  describe "VisibilityScope" do
    test "validate/1 accepts valid scopes" do
      assert :ok = VisibilityScope.validate(:public)
      assert :ok = VisibilityScope.validate({:case, "case123"})
      assert :ok = VisibilityScope.validate(:internal)
    end

    test "validate/1 rejects invalid scopes" do
      assert {:error, "Invalid visibility scope"} = VisibilityScope.validate(:invalid)
      assert {:error, "Invalid visibility scope"} = VisibilityScope.validate({:case, 123})
    end
  end

  describe "CapitalIntake" do
    test "changeset/2 validates required fields" do
      changeset = CapitalIntake.changeset(%{})

      refute changeset.valid?
      assert changeset.errors[:deal_type]
      assert changeset.errors[:deal_size_range]
      assert changeset.errors[:jurisdiction]
      assert changeset.errors[:target_entity]
      assert changeset.errors[:risk_hypothesis]
      assert changeset.errors[:urgency_level]
      assert changeset.errors[:contact_email]
      assert changeset.errors[:consent_checkbox]
    end

    test "changeset/2 validates email format" do
      params = valid_intake_params()

      changeset = CapitalIntake.changeset(Map.put(params, :contact_email, "invalid-email"))
      refute changeset.valid?
      assert changeset.errors[:contact_email]
    end

    test "changeset/2 validates risk hypothesis minimum length" do
      params = valid_intake_params()

      changeset = CapitalIntake.changeset(Map.put(params, :risk_hypothesis, "too short"))
      refute changeset.valid?
      assert changeset.errors[:risk_hypothesis]
    end

    test "changeset/2 validates key people presence" do
      params = valid_intake_params()

      changeset = CapitalIntake.changeset(Map.put(params, :key_people, []))
      refute changeset.valid?
      assert changeset.errors[:key_people]
    end

    test "changeset/2 validates key people names minimum length" do
      params = valid_intake_params()

      changeset = CapitalIntake.changeset(Map.put(params, :key_people, ["a"]))
      refute changeset.valid?
      assert changeset.errors[:key_people]
    end

    test "changeset/2 validates deal type enum" do
      params = valid_intake_params()

      changeset = CapitalIntake.changeset(Map.put(params, :deal_type, :invalid))
      refute changeset.valid?
      assert changeset.errors[:deal_type]
    end

    test "changeset/2 validates consent checkbox acceptance" do
      params = valid_intake_params()

      changeset = CapitalIntake.changeset(Map.put(params, :consent_checkbox, false))
      refute changeset.valid?
      assert changeset.errors[:consent_checkbox]
    end

    test "changeset/2 accepts valid data" do
      params = valid_intake_params()

      changeset = CapitalIntake.changeset(params)
      assert changeset.valid?
    end

    defp valid_intake_params do
      %{
        deal_type: :acquisition,
        deal_size_range: :range_10_50m,
        jurisdiction: "Czech Republic",
        target_entity: "Test Company s.r.o.",
        key_people: ["Jan Novák", "Marie Svobodová"],
        risk_hypothesis:
          "This acquisition poses potential integration risks due to different corporate cultures and overlapping product lines. Key concerns include customer retention post-acquisition and potential conflicts between management teams.",
        urgency_level: :medium,
        contact_email: "test@example.com",
        consent_checkbox: true
      }
    end
  end

  describe "CapitalCase" do
    test "new/2 creates capital case with generated ID" do
      {:ok, evidence_ref} = EvidenceRef.new(:dd_case, "test", "intake")

      intake = %CapitalIntake{
        deal_type: :acquisition,
        deal_size_range: :range_10_50m,
        jurisdiction: "Czech Republic",
        target_entity: "Test Company",
        key_people: ["Test Person"],
        risk_hypothesis: "Test risk hypothesis that meets minimum length requirements for validation.",
        urgency_level: :medium,
        contact_email: "test@example.com",
        consent_checkbox: true,
        evidence_ref: evidence_ref
      }

      case = CapitalCase.new(intake, :public)

      assert String.starts_with?(case.id, "cap_")
      assert case.intake == intake
      assert case.status == :new
      assert case.visibility_scope == :public
      assert %DateTime{} = case.inserted_at
      assert %DateTime{} = case.updated_at
      refute case.override_applied
    end

    test "update_status/2 updates status and timestamp" do
      {:ok, evidence_ref} = EvidenceRef.new(:dd_case, "test", "intake")

      intake = %CapitalIntake{
        deal_type: :acquisition,
        deal_size_range: :range_10_50m,
        jurisdiction: "Czech Republic",
        target_entity: "Test Company",
        key_people: ["Test Person"],
        risk_hypothesis: "Test risk hypothesis that meets minimum length requirements for validation.",
        urgency_level: :medium,
        contact_email: "test@example.com",
        consent_checkbox: true,
        evidence_ref: evidence_ref
      }

      case = CapitalCase.new(intake, :public)
      original_timestamp = case.updated_at

      # Ensure timestamp difference
      :timer.sleep(10)

      updated_case = CapitalCase.update_status(case, :active)

      assert updated_case.status == :active
      assert DateTime.after?(updated_case.updated_at, original_timestamp)
    end
  end

  describe "CapitalFrame" do
    test "risk_grade/1 returns correct grades" do
      assert CapitalFrame.risk_grade(0) == :A
      assert CapitalFrame.risk_grade(10) == :A
      assert CapitalFrame.risk_grade(20) == :A

      assert CapitalFrame.risk_grade(21) == :B
      assert CapitalFrame.risk_grade(30) == :B
      assert CapitalFrame.risk_grade(40) == :B

      assert CapitalFrame.risk_grade(41) == :C
      assert CapitalFrame.risk_grade(50) == :C
      assert CapitalFrame.risk_grade(60) == :C

      assert CapitalFrame.risk_grade(61) == :D
      assert CapitalFrame.risk_grade(70) == :D
      assert CapitalFrame.risk_grade(80) == :D

      assert CapitalFrame.risk_grade(81) == :F
      assert CapitalFrame.risk_grade(90) == :F
      assert CapitalFrame.risk_grade(100) == :F
    end
  end

  describe "CapitalOverride" do
    test "changeset/2 validates required fields" do
      changeset = CapitalOverride.changeset(%{})

      refute changeset.valid?
      assert changeset.errors[:case_id]
      assert changeset.errors[:created_by]
      assert changeset.errors[:rationale]
      assert changeset.errors[:changes]
    end

    test "changeset/2 validates rationale minimum length" do
      params = %{
        case_id: "case123",
        created_by: "operator",
        rationale: "short",
        changes: [%{field_path: "test", from: "a", to: "b", reason: "test"}]
      }

      changeset = CapitalOverride.changeset(params)
      refute changeset.valid?
      assert changeset.errors[:rationale]
    end

    test "changeset/2 validates changes presence" do
      params = %{
        case_id: "case123",
        created_by: "operator",
        rationale: "This is a valid rationale that meets minimum length requirements.",
        changes: []
      }

      changeset = CapitalOverride.changeset(params)
      refute changeset.valid?
      assert changeset.errors[:changes]
    end

    test "changeset/2 validates signature requirements when signed" do
      params = %{
        case_id: "case123",
        created_by: "operator",
        rationale: "This is a valid rationale that meets minimum length requirements.",
        changes: [%{field_path: "test", from: "a", to: "b", reason: "test"}],
        signed: true
      }

      changeset = CapitalOverride.changeset(params)
      refute changeset.valid?
      assert changeset.errors[:signed_at]
      assert changeset.errors[:signature_ref]
      assert changeset.errors[:resulting_recommendation]
    end

    test "changeset/2 accepts valid signed override" do
      params = %{
        case_id: "case123",
        created_by: "operator",
        rationale: "This is a valid rationale that meets minimum length requirements.",
        changes: [%{field_path: "recommendation", from: "proceed", to: "halt", reason: "Additional risk identified"}],
        signed: true,
        signed_at: DateTime.utc_now(),
        signature_ref: "operator_signature",
        resulting_recommendation: :halt
      }

      changeset = CapitalOverride.changeset(params)
      assert changeset.valid?
    end

    test "new/4 creates override with generated ID" do
      changes = [%{field_path: "recommendation", from: "proceed", to: "halt", reason: "Risk identified"}]

      override = CapitalOverride.new("case123", "operator", "Valid rationale", changes)

      assert String.starts_with?(override.override_id, "ovr_")
      assert override.case_id == "case123"
      assert override.created_by == "operator"
      assert override.rationale == "Valid rationale"
      assert override.changes == changes
      assert %DateTime{} = override.created_at
      refute override.signed
    end
  end

  describe "CapitalEffectiveFrame" do
    test "resolve/2 returns base frame when no overrides" do
      frame = create_test_frame()

      effective = CapitalEffectiveFrame.resolve(frame, [])

      assert effective.base_frame == frame
      assert effective.latest_signed_override == nil
      refute effective.override_applied
      assert effective.override_id == nil
    end

    test "resolve/2 ignores unsigned overrides" do
      frame = create_test_frame()
      unsigned_override = create_test_override(signed: false)

      effective = CapitalEffectiveFrame.resolve(frame, [unsigned_override])

      assert effective.base_frame == frame
      assert effective.latest_signed_override == nil
      refute effective.override_applied
      assert effective.override_id == nil
    end

    test "resolve/2 applies latest signed override" do
      frame = create_test_frame()

      older_override = create_test_override(signed: true)
      :timer.sleep(10)
      newer_override = create_test_override(signed: true)

      effective = CapitalEffectiveFrame.resolve(frame, [older_override, newer_override])

      assert effective.base_frame == frame
      assert effective.latest_signed_override == newer_override
      assert effective.override_applied
      assert effective.override_id == newer_override.override_id
    end

    defp create_test_frame do
      %CapitalFrame{
        case_id: "test_case",
        generated_at: DateTime.utc_now(),
        inputs_hash: "test_hash",
        structural_fragility_score: 50,
        reputational_instability_score: 45,
        conflict_vector_map: %{},
        scenarios: [
          %{type: :conservative, title: "Conservative", bullets: ["Test"], probability_hint: "60%"},
          %{type: :realistic, title: "Realistic", bullets: ["Test"], probability_hint: "40%"},
          %{type: :stress, title: "Stress", bullets: ["Test"], probability_hint: "20%"}
        ],
        red_flags: [],
        recommendation: :proceed,
        insufficiency: false,
        insufficiency_reasons: []
      }
    end

    defp create_test_override(opts \\ []) do
      signed = Keyword.get(opts, :signed, false)

      override_id = "ovr_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)

      "test_case"
      |> CapitalOverride.new(
        "test_operator",
        "Test rationale for override that meets minimum length requirements.",
        [%{field_path: "recommendation", from: "proceed", to: "halt", reason: "Test change"}]
      )
      |> Map.merge(%{
        override_id: override_id,
        signed: signed,
        signed_at: if(signed, do: DateTime.utc_now()),
        signature_ref: if(signed, do: "test_signature"),
        resulting_recommendation: if(signed, do: :halt)
      })
    end
  end
end
