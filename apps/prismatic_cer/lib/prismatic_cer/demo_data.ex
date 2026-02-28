defmodule PrismaticCer.DemoData do
  @moduledoc """
  Demo data generator for HP4 sales presentations.

  Provides realistic demo data for all 3 products with
  varying risk levels for sales demonstration.
  """

  @doc """
  Generate demo data for sales presentations.

  ## Examples

      iex> PrismaticCer.DemoData.get_demo_entity(:osint_dossier, :low_risk)
      %{name: "Jan Novak", risk_score: 0.15, ...}
  """
  def get_demo_entity(product_type, risk_level \\ :low_risk) do
    case product_type do
      :osint_dossier -> get_osint_demo(risk_level)
      :corporate_dd -> get_dd_demo(risk_level)
      :hr_screening -> get_hr_demo(risk_level)
    end
  end

  @doc """
  Generate complete demo report for sales presentations
  """
  def generate_demo_report(product_type, risk_level \\ :low_risk) do
    data = get_demo_entity(product_type, risk_level)
    PrismaticCer.ReportBuilderMVP.generate(product_type, data)
  end

  # OSINT Deep Dossier Demo Data
  defp get_osint_demo(:low_risk) do
    %{
      name: "Jan Novak",
      email: "jan.novak@example.cz",
      birth_date: ~D[1985-03-15],
      risk_score: 0.15,
      assessment: "CLEAR",
      findings: [
        %{source: "ARES", type: "registry_match", severity: "info"},
        %{source: "ISIR", type: "no_insolvency", severity: "clear"}
      ],
      digital_profile: %{
        email_verified: true,
        breach_exposure: false,
        social_presence: "professional"
      }
    }
  end

  defp get_osint_demo(:high_risk) do
    %{
      name: "Pavel Risky",
      email: "pavel.risky@suspicious.cz",
      birth_date: ~D[1975-08-20],
      risk_score: 0.75,
      assessment: "CONCERN",
      findings: [
        %{source: "ISIR", type: "active_insolvency", severity: "high"},
        %{source: "InfoSoud", type: "civil_cases", severity: "medium"},
        %{source: "Exekuce", type: "active_execution", severity: "high"}
      ],
      digital_profile: %{
        email_verified: false,
        breach_exposure: true,
        social_presence: "limited"
      }
    }
  end

  # Corporate DD Demo Data
  defp get_dd_demo(:low_risk) do
    %{
      company_name: "TechStart s.r.o.",
      ico: "12345678",
      dd_score: 0.82,
      assessment: "PROCEED",
      legal_status: "active",
      beneficial_owners: [
        %{name: "Jan Novak", share: 60.0, risk_level: "low"},
        %{name: "Marie Svoboda", share: 40.0, risk_level: "low"}
      ],
      sanctions_screening: "clear",
      financial_health: "good"
    }
  end

  defp get_dd_demo(:high_risk) do
    %{
      company_name: "RiskyBusiness s.r.o.",
      ico: "87654321",
      dd_score: 0.25,
      assessment: "DECLINE",
      legal_status: "liquidation",
      beneficial_owners: [
        %{name: "Pavel Risky", share: 75.0, risk_level: "high"},
        %{name: "Offshore Holdings Ltd", share: 25.0, risk_level: "nominee"}
      ],
      sanctions_screening: "match_found",
      financial_health: "distressed"
    }
  end

  # HR Screening Demo Data
  defp get_hr_demo(:low_risk) do
    %{
      name: "Anna Skilled",
      position: "Software Developer",
      access_level: "standard",
      risk_score: 0.05,
      assessment: "CLEAR",
      recommendation: "Hire",
      screening_results: %{
        criminal_record: "clear",
        insolvency: "clear",
        court_cases: "none",
        references: "verified"
      }
    }
  end

  defp get_hr_demo(:high_risk) do
    %{
      name: "Pavel Problematic",
      position: "Financial Controller",
      access_level: "critical",
      risk_score: 0.68,
      assessment: "CONCERN",
      recommendation: "Do Not Recommend",
      screening_results: %{
        criminal_record: "financial_crimes",
        insolvency: "active",
        court_cases: "multiple",
        references: "negative"
      }
    }
  end

  @doc """
  Get all demo entities for comprehensive demonstration
  """
  def get_all_demo_entities do
    %{
      osint_dossier: %{
        low_risk: get_osint_demo(:low_risk),
        high_risk: get_osint_demo(:high_risk)
      },
      corporate_dd: %{
        low_risk: get_dd_demo(:low_risk),
        high_risk: get_dd_demo(:high_risk)
      },
      hr_screening: %{
        low_risk: get_hr_demo(:low_risk),
        high_risk: get_hr_demo(:high_risk)
      }
    }
  end

  @doc """
  Generate sales comparison table data
  """
  def get_sales_comparison do
    %{
      manual_research: %{
        time: "2-5 days",
        sources: "3-5 limited",
        cost: "5,000-15,000 CZK",
        accuracy: "variable"
      },
      prismatic_products: %{
        osint_dossier: %{
          time: "< 24 hours",
          sources: "15+ comprehensive",
          cost: "2,000-3,500 CZK",
          accuracy: "> 95%"
        },
        corporate_dd: %{
          time: "< 24 hours",
          sources: "8 registries + EBR",
          cost: "6,000-12,000 CZK",
          accuracy: "> 90%"
        },
        hr_screening: %{
          time: "15 min - 8 hours",
          sources: "6 comprehensive",
          cost: "500-4,500 CZK",
          accuracy: "> 95%"
        }
      }
    }
  end
end
