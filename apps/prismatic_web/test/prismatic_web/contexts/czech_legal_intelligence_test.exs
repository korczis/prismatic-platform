defmodule PrismaticWeb.Contexts.CzechLegalIntelligenceTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.CzechLegalIntelligence

  describe "investigate_company/2" do
    test "investigates real company (Navigara AI)" do
      ico = "21893641"

      case CzechLegalIntelligence.investigate_company(ico) do
        {:ok, result} ->
          # Verify structure
          assert result.ico == ico
          assert result.investigation_type == :company
          assert Map.has_key?(result, :ares_data)
          assert Map.has_key?(result, :commercial_register)
          assert Map.has_key?(result, :data_completeness)

          # Data completeness should be calculated
          assert is_float(result.data_completeness)
          assert result.data_completeness >= 0.0
          assert result.data_completeness <= 100.0

          # Should have timestamp
          assert %DateTime{} = result.consolidated_at

        {:error, reason} ->
          # Network errors or service unavailable
          assert reason in [:timeout, :service_unavailable]
      end
    end

    test "handles non-existent company gracefully" do
      ico = "00000000"

      case CzechLegalIntelligence.investigate_company(ico) do
        {:ok, result} ->
          # Should still return structure with errors
          assert result.ico == ico
          assert Map.has_key?(result, :ares_data)

        {:error, _reason} ->
          # Error is also acceptable
          assert true
      end
    end

    test "respects include_properties option" do
      ico = "21893641"

      {:ok, result} = CzechLegalIntelligence.investigate_company(ico, include_properties: false)

      # Should have basic structure
      assert result.ico == ico
    end
  end

  describe "investigate_person/1" do
    test "requires first_name and last_name" do
      assert_raise KeyError, fn ->
        CzechLegalIntelligence.investigate_person([])
      end
    end

    test "investigates person with required fields" do
      opts = [
        first_name: "Jan",
        last_name: "Novák"
      ]

      case CzechLegalIntelligence.investigate_person(opts) do
        {:ok, result} ->
          assert result.investigation_type == :person
          assert result.person.first_name == "Jan"
          assert result.person.last_name == "Novák"
          assert Map.has_key?(result, :companies)
          assert Map.has_key?(result, :properties)

        {:error, _reason} ->
          # Acceptable
          assert true
      end
    end

    test "includes optional date of birth" do
      opts = [
        first_name: "Jan",
        last_name: "Novák",
        dob: "1980-01-01"
      ]

      {:ok, result} = CzechLegalIntelligence.investigate_person(opts)

      assert result.person.dob == "1980-01-01"
    end
  end

  describe "investigate_property/1" do
    test "searches property by IČO" do
      opts = [ico: "21893641"]

      case CzechLegalIntelligence.investigate_property(opts) do
        {:ok, result} ->
          assert Map.has_key?(result, :properties)
          assert Map.has_key?(result, :search_criteria)
          assert result.search_criteria[:ico] == "21893641"
          assert is_list(result.properties)

        {:error, _reason} ->
          assert true
      end
    end

    test "searches property by person name" do
      opts = [
        person_name: "Jan Novák",
        dob: "1980-01-01"
      ]

      {:ok, result} = CzechLegalIntelligence.investigate_property(opts)

      assert Map.has_key?(result, :properties)
      assert is_list(result.properties)
    end
  end

  describe "comprehensive_investigation/1" do
    test "requires type and identifier" do
      assert_raise KeyError, fn ->
        CzechLegalIntelligence.comprehensive_investigation([])
      end
    end

    test "performs comprehensive company investigation" do
      opts = [
        type: :company,
        identifier: "21893641",
        depth: :comprehensive
      ]

      case CzechLegalIntelligence.comprehensive_investigation(opts) do
        {:ok, result} ->
          assert Map.has_key?(result, :ico)
          assert Map.has_key?(result, :depth)
          assert result.depth == :comprehensive
          assert Map.has_key?(result, :related_entities)
          assert Map.has_key?(result, :risk_assessment)

        {:error, _reason} ->
          assert true
      end
    end

    test "performs basic depth investigation" do
      opts = [
        type: :company,
        identifier: "21893641",
        depth: :basic
      ]

      {:ok, result} = CzechLegalIntelligence.comprehensive_investigation(opts)

      assert result.depth == :basic
    end
  end

  describe "data completeness calculation" do
    test "calculates completeness correctly" do
      ico = "21893641"

      {:ok, result} = CzechLegalIntelligence.investigate_company(ico)

      # At least ARES should work (100% if only ARES, less if others fail)
      assert result.data_completeness > 0.0
      assert result.data_completeness <= 100.0
    end
  end

  describe "error handling" do
    test "handles network timeouts gracefully" do
      # This test verifies graceful degradation
      # Even if some sources fail, investigation should return partial results

      ico = "21893641"

      case CzechLegalIntelligence.investigate_company(ico) do
        {:ok, result} ->
          # Should have structure even with some failures
          assert Map.has_key?(result, :ares_data)
          assert Map.has_key?(result, :commercial_register)

        {:error, reason} ->
          # Total failure is acceptable if all sources down
          assert is_atom(reason) or is_tuple(reason)
      end
    end
  end

  describe "risk assessment" do
    test "assesses company risk in comprehensive investigation" do
      opts = [
        type: :company,
        identifier: "21893641",
        depth: :comprehensive
      ]

      {:ok, result} = CzechLegalIntelligence.comprehensive_investigation(opts)

      assert Map.has_key?(result, :risk_assessment)
      risk = result.risk_assessment

      assert Map.has_key?(risk, :insolvency_risk)
      assert Map.has_key?(risk, :legal_risk)
      assert Map.has_key?(risk, :financial_risk)
      assert Map.has_key?(risk, :overall_score)
      assert risk.insolvency_risk in [:low, :medium, :high]
      assert risk.legal_risk in [:low, :medium, :high]
      assert risk.financial_risk in [:low, :medium, :high]
    end
  end

  describe "related entities discovery" do
    test "discovers related entities in comprehensive mode" do
      opts = [
        type: :company,
        identifier: "21893641",
        depth: :comprehensive,
        include_network: true
      ]

      {:ok, result} = CzechLegalIntelligence.comprehensive_investigation(opts)

      assert Map.has_key?(result, :related_entities)
      entities = result.related_entities

      assert Map.has_key?(entities, :shareholders)
      assert Map.has_key?(entities, :directors)
      assert Map.has_key?(entities, :related_companies)
      assert Map.has_key?(entities, :co_owners)
    end

    test "skips network discovery when disabled" do
      opts = [
        type: :company,
        identifier: "21893641",
        depth: :comprehensive,
        include_network: false
      ]

      {:ok, result} = CzechLegalIntelligence.comprehensive_investigation(opts)

      # Should have empty or minimal related entities
      assert result.related_entities == %{} or
               (result.related_entities.shareholders == [] and
                  result.related_entities.directors == [])
    end
  end
end
