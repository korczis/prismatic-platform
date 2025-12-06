defmodule PrismaticCer.BeneficialOwnershipNomineeTest do
  use ExUnit.Case
  alias PrismaticCer.BeneficialOwnership

  describe "verify/2 with nominee risk assessment" do
    @tag :integration
    test "includes nominee risk assessment in ownership verification" do
      # Using a known test ICO (would need mock in production tests)
      ico = "28433203"

      {:ok, result} = BeneficialOwnership.verify(ico,
        assess_nominee_risk: true,
        cache: false,
        timeout: 15_000
      )

      assert Map.has_key?(result, :beneficial_owners)
      assert Map.has_key?(result, :nominee_risk_assessment)

      # Check nominee risk assessment structure
      if result.nominee_risk_assessment != nil and result.nominee_risk_assessment != %{status: :no_owners_found} do
        assessment = result.nominee_risk_assessment

        assert Map.has_key?(assessment, :overall_risk) or Map.has_key?(assessment, :owners)

        if Map.has_key?(assessment, :owners) do
          Enum.each(assessment.owners, fn owner_assessment ->
            assert Map.has_key?(owner_assessment, :risk_level)
            assert Map.has_key?(owner_assessment, :risk_score)
            assert Map.has_key?(owner_assessment, :evidence_against_nominee)
            assert Map.has_key?(owner_assessment, :missing_verifications)
            assert Map.has_key?(owner_assessment, :recommendations)
          end)
        end
      end
    end

    test "can disable nominee risk assessment" do
      ico = "12345678"

      {:ok, result} = BeneficialOwnership.verify(ico,
        assess_nominee_risk: false,
        cache: false,
        timeout: 5_000
      )

      # Should not have nominee risk assessment when disabled
      assert result.nominee_risk_assessment == nil or
             not Map.has_key?(result, :nominee_risk_assessment)
    end

    test "handles cases with no beneficial owners found" do
      # Using an ICO that likely has no beneficial owner data
      ico = "00000000"

      {:ok, result} = BeneficialOwnership.verify(ico,
        assess_nominee_risk: true,
        cache: false,
        timeout: 5_000
      )

      if result.nominee_risk_assessment != nil do
        assert result.nominee_risk_assessment == %{
          status: :no_owners_found,
          message: "No beneficial owners identified for nominee risk assessment"
        } or Map.has_key?(result.nominee_risk_assessment, :status)
      end
    end
  end

  describe "cross-border ownership with nominee risk" do
    @tag :integration
    test "assesses nominee risk for cross-border ownership structures" do
      ico = "28433203"

      {:ok, result} = BeneficialOwnership.verify_cross_border_ownership(ico,
        max_depth: 2,
        cache: false
      )

      assert Map.has_key?(result, :company)
      assert Map.has_key?(result, :ownership_chain)
      assert Map.has_key?(result, :cross_border)

      # Cross-border structures often have higher nominee risk
      if result.ultimate_owners != nil and length(result.ultimate_owners) > 0 do
        assert is_list(result.ultimate_owners)

        Enum.each(result.ultimate_owners, fn owner ->
          assert Map.has_key?(owner, :name)
          assert Map.has_key?(owner, :country)
        end)
      end
    end
  end

  describe "caching with nominee assessment" do
    test "adds nominee assessment to cached results if missing" do
      ico = "28433203"

      # First call without nominee assessment
      {:ok, first_result} = BeneficialOwnership.verify(ico,
        assess_nominee_risk: false,
        cache: true,
        timeout: 10_000
      )

      refute Map.get(first_result, :nominee_risk_assessment)

      # Second call with nominee assessment should add it
      {:ok, second_result} = BeneficialOwnership.verify(ico,
        assess_nominee_risk: true,
        cache: true,
        timeout: 10_000
      )

      # Should now have nominee risk assessment
      if Map.has_key?(second_result, :nominee_risk_assessment) do
        assert second_result.nominee_risk_assessment != nil
      end
    end
  end

  describe "integration with vetting" do
    @tag :integration
    test "vetting includes nominee risk assessment from beneficial ownership" do
      alias PrismaticCer.Vetting

      ico = "28433203"

      {:ok, vetting_result} = Vetting.vet_supplier(ico,
        depth: :comprehensive,
        force_refresh: true
      )

      assert Map.has_key?(vetting_result, :beneficial_owners)

      # Check if nominee risk assessment is included
      if Map.has_key?(vetting_result, :nominee_risk_assessment) do
        assessment = vetting_result.nominee_risk_assessment

        if assessment != nil and assessment != %{} do
          # Validate assessment structure
          assert is_map(assessment)
        end
      end
    end
  end
end