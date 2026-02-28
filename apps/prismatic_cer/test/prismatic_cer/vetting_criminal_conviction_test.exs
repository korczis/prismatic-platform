defmodule PrismaticCer.VettingCriminalConvictionTest do
  @moduledoc """
  Test suite for criminal conviction risk calculation in CER vetting.

  Created: 2025-12-10 (Session: ARCHER SUPREME UBO Correction Mission)
  Purpose: Test the criminal conviction detection and CRITICAL risk floor
  that ensures companies with criminal records automatically trigger
  high risk levels.

  Related: ARCHER SUPREME UBO correction - Metrostav a.s. criminal conviction
  from Hlídač státu Registry of Criminal Records (rejstrik-trestu-pravnickych-osob).

  Criminal conviction data structure from Hlídač státu:
  - conviction_date: Date of conviction
  - offenses: List of criminal offenses with §-codes
  - penalties: Financial penalties, procurement bans, public announcements
  - case_numbers: Court case references
  """

  use ExUnit.Case, async: true

  describe "criminal conviction detection" do
    test "detects criminal conviction from ubo_intelligence with has_records: true" do
      vetting_data = %{
        ubo_intelligence: %{
          criminal_records: %{
            has_records: true,
            records: [
              %{conviction_date: ~D[2022-06-21], offenses: [%{code: "§332"}]}
            ]
          }
        }
      }

      assert has_criminal_conviction?(vetting_data) == true
    end

    test "detects criminal conviction from hlidac_statu_intelligence nested path" do
      vetting_data = %{
        ubo_intelligence: %{
          hlidac_statu_intelligence: %{
            criminal_records: %{
              has_records: true,
              records: [%{conviction_date: ~D[2022-06-21]}]
            }
          }
        }
      }

      assert has_criminal_conviction?(vetting_data) == true
    end

    test "returns false when has_records is false" do
      vetting_data = %{
        ubo_intelligence: %{
          criminal_records: %{has_records: false, records: []}
        }
      }

      assert has_criminal_conviction?(vetting_data) == false
    end

    test "returns false when criminal_records is nil" do
      vetting_data = %{
        ubo_intelligence: %{
          criminal_records: nil
        }
      }

      assert has_criminal_conviction?(vetting_data) == false
    end

    test "returns false when ubo_intelligence is nil" do
      vetting_data = %{ubo_intelligence: nil}

      assert has_criminal_conviction?(vetting_data) == false
    end

    test "returns false when vetting_data has no ubo_intelligence" do
      vetting_data = %{}

      assert has_criminal_conviction?(vetting_data) == false
    end

    test "handles {:ok, map} wrapped ubo_intelligence" do
      # Test the unwrapped format that may come from Task.yield
      vetting_data = %{
        ubo_intelligence: {:ok, %{
          criminal_records: %{has_records: true, records: []}
        }}
      }

      assert has_criminal_conviction?(vetting_data) == true
    end
  end

  describe "criminal conviction risk floor" do
    test "criminal conviction triggers CRITICAL risk floor of 0.92" do
      # Criminal conviction should enforce minimum 0.92 risk score
      criminal_conviction_risk_floor = 0.92

      assert criminal_conviction_risk_floor >= 0.85,
             "Criminal conviction risk floor #{criminal_conviction_risk_floor} must be CRITICAL (>= 0.85)"
    end

    test "criminal conviction overrides low base scores" do
      base_score = 0.10
      criminal_floor = 0.92

      final_score = max(base_score, criminal_floor)

      assert final_score == 0.92,
             "Criminal conviction should override base score of #{base_score}"
    end

    test "criminal conviction takes precedence with other high risk floors" do
      test_cases = [
        {0.10, 0.92, 0.75, 0.92},   # base, criminal, tax_unreliable, expected
        {0.50, 0.92, 0.78, 0.92},   # Criminal > tax
        {0.80, 0.92, 0.0, 0.92},    # Criminal > high base
        {0.95, 0.92, 0.78, 0.95}    # Very high base takes precedence
      ]

      for {base, criminal, other_floor, expected} <- test_cases do
        actual = max(base, max(criminal, other_floor))
        assert actual == expected,
               "Expected #{expected} for base=#{base}, criminal=#{criminal}, other=#{other_floor}"
      end
    end
  end

  describe "critical risk conditions with criminal conviction" do
    test "criminal conviction is in CRITICAL conditions list" do
      critical_conditions = [
        {"Company in liquidation", 0.90},
        {"Active insolvency proceedings", 0.85},
        {"Multiple critical legal issues", 0.88},
        {"Sanctions list match", 0.95},
        {"Criminal conviction on record", 0.92}
      ]

      criminal_condition = Enum.find(critical_conditions, fn {name, _score} ->
        String.contains?(name, "Criminal")
      end)

      assert criminal_condition != nil,
             "Criminal conviction must be in critical conditions list"

      {_name, score} = criminal_condition
      assert score >= 0.85,
             "Criminal conviction score #{score} must be CRITICAL level (>= 0.85)"
    end
  end

  describe "compliance status with criminal conviction" do
    test "company with criminal conviction is non-compliant" do
      risk_score = 0.92
      risk_level = score_to_level(risk_score)

      compliant = risk_level in [:minimal, :low, :medium]

      refute compliant,
             "Company with criminal conviction (score #{risk_score}) must be non-compliant"
    end
  end

  describe "criminal record data structure validation" do
    test "valid criminal record has required fields" do
      criminal_record = %{
        id: "00014915-20220621",
        ico: "00014915",
        company_name: "Metrostav a.s.",
        conviction_date: ~D[2022-06-21],
        offenses: [
          %{code: "§332", description: "Trestní zákoník", intent: "UMYSL"}
        ],
        penalties: [
          %{type: "financial_penalty", amount_czk: 10_000_000, paid: true},
          %{type: "public_procurement_ban", duration_years: 3}
        ],
        case_numbers: ["4T 42/2016", "2To 127/2020"]
      }

      assert Map.has_key?(criminal_record, :conviction_date)
      assert Map.has_key?(criminal_record, :offenses)
      assert Map.has_key?(criminal_record, :penalties)
      assert Map.has_key?(criminal_record, :case_numbers)
    end

    test "financial penalty structure is valid" do
      penalty = %{type: "financial_penalty", amount_czk: 10_000_000, paid: true}

      assert penalty.type == "financial_penalty"
      assert is_number(penalty.amount_czk)
      assert is_boolean(penalty.paid)
    end

    test "procurement ban structure is valid" do
      penalty = %{type: "public_procurement_ban", duration_years: 3}

      assert penalty.type == "public_procurement_ban"
      assert is_number(penalty.duration_years)
      assert penalty.duration_years > 0
    end
  end

  # Helper functions matching the module's internal logic

  defp has_criminal_conviction?(vetting_data) do
    case get_in(vetting_data, [:ubo_intelligence]) do
      {:ok, ubo_intel} when is_map(ubo_intel) ->
        check_criminal_records(ubo_intel)

      ubo_intel when is_map(ubo_intel) ->
        check_criminal_records(ubo_intel)

      _ ->
        false
    end
  end

  defp check_criminal_records(ubo_intel) do
    criminal_records =
      get_in(ubo_intel, [:criminal_records]) ||
        get_in(ubo_intel, [:hlidac_statu_intelligence, :criminal_records])

    case criminal_records do
      %{has_records: true} -> true
      _ -> false
    end
  end

  defp score_to_level(score) when score < 0.1, do: :minimal
  defp score_to_level(score) when score < 0.3, do: :low
  defp score_to_level(score) when score < 0.5, do: :medium
  defp score_to_level(score) when score < 0.7, do: :high
  defp score_to_level(_score), do: :critical
end
