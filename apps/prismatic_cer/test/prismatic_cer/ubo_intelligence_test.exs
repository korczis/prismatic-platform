defmodule PrismaticCer.UboIntelligenceTest do
  @moduledoc """
  Test suite for UBO Intelligence module.

  Created: 2025-12-10 (Session: ARCHER SUPREME UBO Correction Mission)
  Purpose: Test UBO intelligence for akciová společnost companies,
  criminal records integration, and recommendation generation.

  Related: ARCHER SUPREME UBO correction - corporate shareholders should NOT
  be identified as UBOs per Czech AML Act 253/2008 Coll. § 4.
  """

  use ExUnit.Case, async: true

  alias PrismaticCer.UboIntelligence

  describe "analyze_ubo_intelligence/2 for akciová společnost" do
    test "returns intelligence_available: true for akciová společnost" do
      company_info = %{legal_form: %{name: "akciová společnost"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("00014915", company_info)

      assert result.intelligence_available == true
      assert result.legal_form == "akciová společnost"
    end

    test "returns limitation message for joint-stock companies" do
      company_info = %{legal_form: %{name: "akciová společnost"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("00014915", company_info)

      assert result.limitation == "Direct UBO identification not possible for joint-stock companies"
    end

    test "sets requires_recursive_vetting flag for akciová společnost" do
      company_info = %{legal_form: %{name: "akciová společnost"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("00014915", company_info)

      assert result.requires_recursive_vetting == true
    end

    test "includes next_steps for UBO identification" do
      company_info = %{legal_form: %{name: "akciová společnost"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("00014915", company_info)

      assert is_list(result.next_steps)
      assert length(result.next_steps) >= 4

      assert Enum.any?(result.next_steps, &String.contains?(&1, "Recursively vet"))
      assert Enum.any?(result.next_steps, &String.contains?(&1, "Request direct UBO disclosure"))
      assert Enum.any?(result.next_steps, &String.contains?(&1, "justice.cz"))
    end

    test "handles uppercase legal form name" do
      company_info = %{legal_form: %{name: "Akciová společnost"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("00014915", company_info)

      assert result.intelligence_available == true
      assert result.legal_form == "akciová společnost"
    end
  end

  describe "analyze_ubo_intelligence/2 for non-akciová společnost" do
    test "returns intelligence_available: false for s.r.o." do
      company_info = %{legal_form: %{name: "společnost s ručením omezeným"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("12345678", company_info)

      assert result.intelligence_available == false
      assert result.requires_intelligence == false
    end

    test "returns standard verification recommendation for other legal forms" do
      company_info = %{legal_form: %{name: "společnost s ručením omezeným"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("12345678", company_info)

      assert result.recommendation == "Standard UBO verification sufficient"
    end

    test "handles unknown legal form" do
      company_info = %{}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("12345678", company_info)

      assert result.intelligence_available == false
      assert result.legal_form == "unknown"
    end

    # #2120: Vetting judges Hlídač státu by this flag; an answer built without querying it
    # must say so, or it reads as consulted.
    test "says Hlídač státu was not consulted" do
      for company_info <- [%{legal_form: %{name: "společnost s ručením omezeným"}}, %{}] do
        {:ok, result} = UboIntelligence.analyze_ubo_intelligence("12345678", company_info)

        assert result.hlidac_statu_consulted == false
      end
    end
  end

  # Regression: legal_form arrives as a bare string, not only as a map.
  #
  # ARES returns %{code: _, name: _}, but CommercialRegister — the fallback used
  # whenever ARES has no record for the ICO — returns a plain string
  # (commercial_register_result.ex declares `field :legal_form, :string`).
  #
  # get_legal_form/1 used to start with `get_in([:legal_form, :name])`, which
  # raises FunctionClauseError in Access.get/3 on a binary. Every fixture in this
  # file used the map shape, so the crash never showed up here; it surfaced in
  # the CER deployment integration test, which had itself never run.
  describe "analyze_ubo_intelligence/2 with a string legal_form (CommercialRegister shape)" do
    test "does not raise when legal_form is a bare string" do
      company_info = %{legal_form: "společnost s ručením omezeným"}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("12345678", company_info)

      assert result.legal_form == "společnost s ručením omezeným"
      assert result.intelligence_available == false
    end

    test "routes a string akciová společnost into the intelligence path" do
      company_info = %{legal_form: "akciová společnost"}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("00014915", company_info)

      # Same branch the map shape takes — the shape must not change the outcome.
      assert result.intelligence_available == true
    end

    test "falls back to unknown for a non-string, non-map legal_form" do
      company_info = %{legal_form: 123}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("12345678", company_info)

      assert result.legal_form == "unknown"
    end
  end

  describe "recommendations generation" do
    test "always includes MANDATORY disclosure recommendation" do
      company_info = %{legal_form: %{name: "akciová společnost"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("00014915", company_info)

      recommendations = result.recommendations

      mandatory_found =
        Enum.any?(recommendations, fn rec ->
          String.contains?(rec, "MANDATORY") and String.contains?(rec, "UBO disclosure")
        end)

      assert mandatory_found,
             "Recommendations must include MANDATORY UBO disclosure request"
    end

    test "includes corporate shareholder detection message when data available" do
      company_info = %{legal_form: %{name: "akciová společnost"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("00014915", company_info)

      recommendations = result.recommendations

      # When Hlídač státu available, includes DETECTED message
      # When unavailable, includes LIMITATION message
      corporate_indication =
        Enum.any?(recommendations, fn rec ->
          String.contains?(rec, "DETECTED") or String.contains?(rec, "LIMITATION") or
            String.contains?(rec, "corporate shareholders")
        end)

      assert corporate_indication,
             "Recommendations must indicate corporate shareholder situation"
    end

    test "includes ownership chain or limitation recommendation" do
      company_info = %{legal_form: %{name: "akciová společnost"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("00014915", company_info)

      recommendations = result.recommendations

      # Either full traversal recommendation (data available) or limitation notice (data unavailable)
      traversal_or_limitation =
        Enum.any?(recommendations, fn rec ->
          String.contains?(rec, "Traverse ownership chain") or
            String.contains?(rec, "REQUIRED") or
            String.contains?(rec, "LIMITATION") or
            String.contains?(rec, "Public records")
        end)

      assert traversal_or_limitation,
             "Recommendations must include ownership guidance or limitation"
    end

    test "includes AML Act reference" do
      company_info = %{legal_form: %{name: "akciová společnost"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("00014915", company_info)

      recommendations = result.recommendations

      aml_reference =
        Enum.any?(recommendations, fn rec ->
          String.contains?(rec, "AML") or String.contains?(rec, "§7")
        end)

      assert aml_reference,
             "Recommendations must reference Czech AML regulations"
    end
  end

  describe "confidence level calculation" do
    test "returns confidence_level in result" do
      company_info = %{legal_form: %{name: "akciová společnost"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("00014915", company_info)

      assert result.confidence_level in [:very_low, :low, :medium, :high]
    end
  end

  describe "Hlídač státu intelligence" do
    test "includes hlidac_statu_intelligence key in result" do
      company_info = %{legal_form: %{name: "akciová společnost"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("00014915", company_info)

      assert Map.has_key?(result, :hlidac_statu_intelligence)
    end

    test "includes criminal_records key in result" do
      company_info = %{legal_form: %{name: "akciová společnost"}}

      {:ok, result} = UboIntelligence.analyze_ubo_intelligence("00014915", company_info)

      assert Map.has_key?(result, :criminal_records)
    end
  end

  # #2120: `HlidacStatu.get_company_profile/1` answers a company `/firmy/` does not know with a
  # stand-in profile (`company: nil`) whose criminal records say "none" without searching the
  # dataset; it used to be copied through as `available: true`.
  describe "hlidac_intelligence/2 (#2120)" do
    @stand_in {:ok,
               %{
                 company: nil,
                 contracts: %{total: 0, results: []},
                 subsidies: %{total: 0, results: []},
                 political_connections: [],
                 criminal_records: %{has_records: false, records: [], total: 0},
                 risk_assessment: %{level: :minimal, reasons: ["No data in Hlídač státu"]}
               }}

    test "a stand-in profile whose criminal-records search fails is not available" do
      intel = UboIntelligence.hlidac_intelligence(@stand_in, fn -> {:error, {:http_status, 503}} end)

      assert intel.available == false
      assert intel.error == {:criminal_records_unavailable, {:http_status, 503}}
    end

    test "a stand-in profile whose search answers an unexpected shape is not available" do
      intel = UboIntelligence.hlidac_intelligence(@stand_in, fn -> {:ok, nil} end)

      assert intel.available == false
      assert intel.error == {:criminal_records_unavailable, {:unexpected_answer, {:ok, nil}}}
    end

    test "a stand-in profile takes its criminal records from the dataset search" do
      records = %{has_records: true, records: [%{id: "00014915-20220621"}], total: 1}
      intel = UboIntelligence.hlidac_intelligence(@stand_in, fn -> {:ok, records} end)

      assert intel.available == true
      assert intel.criminal_records == records
    end

    test "positive control: a profile of a known company is used as is, without a second search" do
      profile =
        @stand_in
        |> elem(1)
        |> Map.merge(%{company: %{"ico" => "00014915"}, contracts: %{total: 12, results: []}})

      intel =
        UboIntelligence.hlidac_intelligence({:ok, profile}, fn -> flunk("searched again") end)

      assert intel.available == true
      assert intel.contracts_count == 12
      assert intel.criminal_records == %{has_records: false, records: [], total: 0}
    end

    test "a profile error is not available" do
      intel = UboIntelligence.hlidac_intelligence({:error, :timeout}, fn -> flunk("searched") end)

      assert %{available: false, error: :timeout} = intel
    end
  end
end
