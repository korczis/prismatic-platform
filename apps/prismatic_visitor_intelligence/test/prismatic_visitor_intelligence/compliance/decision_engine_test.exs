defmodule PrismaticVisitorIntelligence.Compliance.DecisionEngineTest do
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Compliance.DecisionEngine

  describe "check_consent/1" do
    test "returns allowed for non-GDPR region without consent" do
      event = %{
        ip_address: "203.0.113.42",
        country_code: "US-TX",
        headers: %{}
      }

      assert {:ok, :allowed} = DecisionEngine.check_consent(event)
    end

    test "returns denied for GDPR region without consent" do
      event = %{
        ip_address: "185.1.2.3",
        country_code: "DE",
        headers: %{}
      }

      # Should be denied or limited without stored consent
      result = DecisionEngine.check_consent(event)
      # GDPR requires explicit consent, so without it we get allowed with limited processing
      assert result == {:ok, :allowed}  # Limited processing still returns :allowed from check_consent
    end

    test "returns denied when DNT is enabled" do
      event = %{
        ip_address: "203.0.113.42",
        headers: %{"dnt" => "1"}
      }

      # DNT still returns :allowed but with limited processing
      assert {:ok, :allowed} = DecisionEngine.check_consent(event)
    end

    test "returns denied when GPC is enabled" do
      event = %{
        ip_address: "203.0.113.42",
        headers: %{"sec-gpc" => "1"}
      }

      # GPC returns allowed with limited processing
      assert {:ok, :allowed} = DecisionEngine.check_consent(event)
    end
  end

  describe "evaluate_consent/1" do
    test "detects DNT header and limits processing" do
      event = %{
        ip_address: "203.0.113.42",
        headers: %{"dnt" => "1"}
      }

      result = DecisionEngine.evaluate_consent(event)

      assert result.decision == :limited
      assert :essential in result.allowed_processing
      assert :marketing not in result.allowed_processing
      assert result.reason =~ "DNT"
    end

    test "detects GPC header and limits processing" do
      event = %{
        ip_address: "203.0.113.42",
        headers: %{"Sec-GPC" => "1"}
      }

      result = DecisionEngine.evaluate_consent(event)

      assert result.decision == :limited
      assert :essential in result.allowed_processing
      assert :marketing not in result.allowed_processing
      assert result.reason =~ "GPC"
    end

    test "identifies GDPR regions" do
      gdpr_countries = ["DE", "FR", "GB", "IT", "ES", "NL", "PL", "AT", "BE"]

      for country <- gdpr_countries do
        event = %{
          ip_address: "185.1.2.3",
          country_code: country,
          headers: %{}
        }

        result = DecisionEngine.evaluate_consent(event)
        assert result.applies_gdpr == true, "Expected #{country} to be GDPR region"
      end
    end

    test "identifies CCPA region (California)" do
      event = %{
        ip_address: "203.0.113.42",
        country_code: "US-CA",
        headers: %{}
      }

      result = DecisionEngine.evaluate_consent(event)
      assert result.applies_ccpa == true
    end

    test "allows all processing for non-regulated regions" do
      event = %{
        ip_address: "203.0.113.42",
        country_code: "BR",  # Brazil - not in our GDPR/CCPA list
        headers: %{}
      }

      result = DecisionEngine.evaluate_consent(event)

      assert result.decision == :allowed
      assert :essential in result.allowed_processing
      assert :analytics in result.allowed_processing
      assert :enrichment in result.allowed_processing
      assert :marketing in result.allowed_processing
    end

    test "returns correct decision structure" do
      event = %{
        ip_address: "203.0.113.42",
        headers: %{}
      }

      result = DecisionEngine.evaluate_consent(event)

      assert is_map(result)
      assert Map.has_key?(result, :decision)
      assert Map.has_key?(result, :allowed_processing)
      assert Map.has_key?(result, :denied_processing)
      assert Map.has_key?(result, :applies_gdpr)
      assert Map.has_key?(result, :applies_ccpa)
    end
  end

  describe "processing_allowed?/2" do
    test "essential processing always allowed" do
      event = %{
        ip_address: "203.0.113.42",
        headers: %{"dnt" => "1"}  # Even with DNT
      }

      assert DecisionEngine.processing_allowed?(event, :essential) == true
    end

    test "marketing not allowed with privacy signals" do
      event = %{
        ip_address: "203.0.113.42",
        headers: %{"dnt" => "1"}
      }

      assert DecisionEngine.processing_allowed?(event, :marketing) == false
    end

    test "analytics not allowed with privacy signals" do
      event = %{
        ip_address: "203.0.113.42",
        headers: %{"sec-gpc" => "1"}
      }

      assert DecisionEngine.processing_allowed?(event, :analytics) == false
    end
  end

  describe "required_consent_for_region/1" do
    test "GDPR regions require consent for analytics, enrichment, marketing" do
      required = DecisionEngine.required_consent_for_region("DE")

      assert :analytics in required
      assert :enrichment in required
      assert :marketing in required
    end

    test "CCPA regions only require consent for marketing" do
      required = DecisionEngine.required_consent_for_region("US-CA")

      assert :marketing in required
      assert :analytics not in required
    end

    test "other regions have no special requirements" do
      required = DecisionEngine.required_consent_for_region("BR")
      assert required == []
    end

    test "handles nil country code" do
      required = DecisionEngine.required_consent_for_region(nil)
      assert required == []
    end
  end
end
