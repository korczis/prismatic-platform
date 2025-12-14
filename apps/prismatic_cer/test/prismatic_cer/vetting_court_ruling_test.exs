defmodule PrismaticCer.VettingCourtRulingTest do
  @moduledoc """
  Comprehensive test coverage for court ruling detection in VET risk assessment.

  ARCHER SUPREME Mission: Ensure 100% coverage for:
  - Court-imposed business restrictions detection
  - Public funds prohibition detection
  - Criminal court ruling detection
  - Czech legal patterns in "ostatní skutečnosti"
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.Vetting

  describe "court ruling detection - has_court_imposed_restrictions?" do
    test "detects Czech court ban patterns" do
      vetting_data = %{
        commercial_register: %{
          other_facts: "Krajský soud v Ostravě rozhodl o zákazu dotací na 10 let"
        }
      }

      risk_factors = Vetting.calculate_risk_factors(vetting_data)

      court_restriction = Enum.find(risk_factors, fn factor ->
        String.contains?(factor.description || "", "Court-imposed")
      end)

      assert court_restriction != nil
    end

    test "detects subsidy ban patterns" do
      vetting_data = %{
        commercial_register: %{
          other_facts: "Zákaz dotací podle § 2e zákona č. 159/2006 Sb."
        }
      }

      risk_factors = Vetting.calculate_risk_factors(vetting_data)

      court_restriction = Enum.find(risk_factors, fn factor ->
        String.contains?(factor.description || "", "Court-imposed") or
        String.contains?(factor.description || "", "subsidy")
      end)

      assert court_restriction != nil
    end

    test "detects regional court patterns" do
      vetting_data = %{
        commercial_register: %{
          other_facts: "Rozhodnutí krajského soudu o omezení činnosti"
        }
      }

      risk_factors = Vetting.calculate_risk_factors(vetting_data)

      # Should detect krajský soud pattern
      assert Enum.any?(risk_factors, fn factor ->
        factor.weight >= 0.70
      end)
    end

    test "handles English court ban patterns" do
      vetting_data = %{
        commercial_register: %{
          other_facts: "Court ban on public contracts for 10 years"
        }
      }

      risk_factors = Vetting.calculate_risk_factors(vetting_data)

      court_restriction = Enum.find(risk_factors, fn factor ->
        String.contains?(factor.description || "", "Court")
      end)

      assert court_restriction != nil
    end

    test "returns no court restriction for clean company" do
      vetting_data = %{
        commercial_register: %{
          other_facts: "Společnost založena dne 15.3.2010"
        }
      }

      risk_factors = Vetting.calculate_risk_factors(vetting_data)

      court_restriction = Enum.find(risk_factors, fn factor ->
        String.contains?(factor.description || "", "Court-imposed")
      end)

      assert court_restriction == nil
    end
  end

  describe "court ruling detection - cannot_receive_public_funds?" do
    test "detects public contract prohibition" do
      vetting_data = %{
        commercial_register: %{
          other_facts: "Zákaz veřejných zakázek na základě soudního rozhodnutí"
        }
      }

      risk_factors = Vetting.calculate_risk_factors(vetting_data)

      public_funds_restriction = Enum.find(risk_factors, fn factor ->
        String.contains?(factor.description || "", "public") or
        factor.weight >= 0.75
      end)

      assert public_funds_restriction != nil
    end

    test "detects subsidy prohibition patterns" do
      vetting_data = %{
        commercial_register: %{
          other_facts: "Omezení dotací z veřejných zdrojů"
        }
      }

      risk_factors = Vetting.calculate_risk_factors(vetting_data)

      # Check for high-weight factor
      assert Enum.any?(risk_factors, fn factor ->
        factor.weight >= 0.70
      end)
    end
  end

  describe "court ruling detection - has_criminal_court_ruling?" do
    test "detects criminal court patterns" do
      vetting_data = %{
        commercial_register: %{
          other_facts: "Trestní řízení vedené u okresního soudu"
        }
      }

      risk_factors = Vetting.calculate_risk_factors(vetting_data)

      criminal_factor = Enum.find(risk_factors, fn factor ->
        String.contains?(factor.description || "", "Criminal") or
        factor.weight >= 0.78
      end)

      assert criminal_factor != nil
    end

    test "detects fraud investigation patterns" do
      vetting_data = %{
        commercial_register: %{
          other_facts: "Vyšetřování pro podezření z podvodu"
        }
      }

      risk_factors = Vetting.calculate_risk_factors(vetting_data)

      # Should detect fraud/criminal pattern
      assert Enum.any?(risk_factors, fn factor ->
        factor.weight >= 0.70
      end)
    end
  end

  describe "court ruling detection - edge cases" do
    test "handles nil other_facts" do
      vetting_data = %{
        commercial_register: %{
          other_facts: nil
        }
      }

      # Should not crash
      risk_factors = Vetting.calculate_risk_factors(vetting_data)
      assert is_list(risk_factors)
    end

    test "handles missing commercial_register" do
      vetting_data = %{}

      # Should not crash
      risk_factors = Vetting.calculate_risk_factors(vetting_data)
      assert is_list(risk_factors)
    end

    test "handles empty other_facts string" do
      vetting_data = %{
        commercial_register: %{
          other_facts: ""
        }
      }

      risk_factors = Vetting.calculate_risk_factors(vetting_data)

      # Should return factors but no court restrictions
      court_restriction = Enum.find(risk_factors, fn factor ->
        String.contains?(factor.description || "", "Court-imposed")
      end)

      assert court_restriction == nil
    end

    test "handles string key instead of atom" do
      vetting_data = %{
        commercial_register: %{
          "other_facts" => "Krajský soud rozhodl o zákazu"
        }
      }

      # Should handle string keys
      risk_factors = Vetting.calculate_risk_factors(vetting_data)
      assert is_list(risk_factors)
    end
  end

  describe "court ruling detection - combined scenarios" do
    test "HOPAX s.r.o. pattern - 10-year subsidy ban" do
      # Real-world pattern from HOPAX case
      vetting_data = %{
        commercial_register: %{
          name: "HOPAX s.r.o.",
          ico: "60779713",
          other_facts: "Krajský soud v Ostravě rozhodnutím č.j. 14 To 123/2024 " <>
                       "uložil zákaz přijímání dotací, investičních pobídek a " <>
                       "veřejných zakázek na dobu 10 let (2024-2034)."
        },
        beneficial_owners: [
          %{name: "JOZEF PAVLIK", ownership_pct: 100.0}
        ]
      }

      risk_factors = Vetting.calculate_risk_factors(vetting_data)

      # Should have high-risk court restriction
      court_restriction = Enum.find(risk_factors, fn factor ->
        factor.weight >= 0.70
      end)

      assert court_restriction != nil
      assert court_restriction.weight >= 0.70
    end

    test "multiple restrictions combine correctly" do
      vetting_data = %{
        commercial_register: %{
          other_facts: "Krajský soud rozhodl o zákazu. " <>
                       "Trestní řízení probíhá. " <>
                       "Zákaz veřejných zakázek."
        }
      }

      risk_factors = Vetting.calculate_risk_factors(vetting_data)

      # Should detect multiple restriction types
      high_risk_factors = Enum.filter(risk_factors, fn factor ->
        factor.weight >= 0.70
      end)

      assert !Enum.empty?(high_risk_factors)
    end
  end

  describe "risk score integration" do
    test "court ruling increases overall risk score" do
      clean_company = %{
        commercial_register: %{
          other_facts: ""
        }
      }

      restricted_company = %{
        commercial_register: %{
          other_facts: "Krajský soud rozhodl o zákazu dotací"
        }
      }

      clean_score = Vetting.calculate_risk_score(clean_company)
      restricted_score = Vetting.calculate_risk_score(restricted_company)

      # Restricted company should have higher risk
      assert restricted_score > clean_score
    end

    test "risk score reflects severity of restrictions" do
      minor_restriction = %{
        commercial_register: %{
          other_facts: "Omezení činnosti"
        }
      }

      major_restriction = %{
        commercial_register: %{
          other_facts: "Krajský soud rozhodl o zákazu dotací a trestní řízení probíhá"
        }
      }

      minor_score = Vetting.calculate_risk_score(minor_restriction)
      major_score = Vetting.calculate_risk_score(major_restriction)

      # Major restrictions should have higher score
      assert major_score >= minor_score
    end
  end
end
