# Enterprise Seeds
# Run with: mix run apps/prismatic_web/priv/repo/seeds/enterprise_seeds.exs

alias PrismaticWeb.Contexts.Enterprise
alias PrismaticWeb.Repo

require Logger

defmodule EnterpriseSeedData do
  @moduledoc """
  Seed data for enterprise entities and related financial, risk, market, and operational data.
  Creates realistic enterprise data for development and testing.
  """

  def seed_all do
    Logger.info("Starting enterprise data seeding...")

    # Create enterprise entities
    entities = create_entities()
    Logger.info("Created #{length(entities)} enterprise entities")

    # Seed financial data for each entity
    Enum.each(entities, fn entity ->
      seed_financial_data(entity)
      seed_revenue_data(entity)
      seed_risk_data(entity)
      seed_market_data(entity)
      seed_dependency_data(entity)
      seed_consolidation_data(entity)
    end)

    Logger.info("Enterprise data seeding completed successfully!")
  end

  defp create_entities do
    entities_data = [
      %{
        name: "TechCorp Industries",
        legal_name: "TechCorp Industries, Inc.",
        entity_type: :corporation,
        industry_sector: "Technology",
        business_description:
          "Leading software development and technology consulting company specializing in enterprise solutions.",
        registration_number: "TC-2018-001",
        tax_id: "123456789",
        website: "https://techcorp.com",
        email: "info@techcorp.com",
        phone: "+1-555-0123",
        headquarters_address: %{
          "street" => "123 Innovation Drive",
          "city" => "San Francisco",
          "state" => "CA",
          "postal_code" => "94105",
          "country" => "United States"
        },
        jurisdiction: "Delaware",
        country_code: "US",
        founded_date: ~D[2018-03-15],
        incorporated_date: ~D[2018-04-01],
        fiscal_year_end: "December 31",
        employee_count: 250,
        annual_revenue: Decimal.new("15000000.00"),
        market_capitalization: Decimal.new("75000000.00"),
        tags: ["technology", "software", "enterprise", "consulting"],
        risk_profile: "Medium",
        compliance_status: "Compliant"
      },
      %{
        name: "Global Manufacturing Corp",
        legal_name: "Global Manufacturing Corporation",
        entity_type: :corporation,
        industry_sector: "Manufacturing",
        business_description:
          "International manufacturing company producing automotive components and industrial equipment.",
        registration_number: "GM-2015-002",
        tax_id: "987654321",
        website: "https://globalmanufacturing.com",
        email: "contact@globalmanufacturing.com",
        phone: "+1-555-0456",
        headquarters_address: %{
          "street" => "456 Industrial Parkway",
          "city" => "Detroit",
          "state" => "MI",
          "postal_code" => "48201",
          "country" => "United States"
        },
        jurisdiction: "Michigan",
        country_code: "US",
        founded_date: ~D[2015-01-10],
        incorporated_date: ~D[2015-02-15],
        fiscal_year_end: "December 31",
        employee_count: 1500,
        annual_revenue: Decimal.new("125000000.00"),
        market_capitalization: Decimal.new("300000000.00"),
        tags: ["manufacturing", "automotive", "industrial", "global"],
        risk_profile: "High",
        compliance_status: "Compliant"
      },
      %{
        name: "FinTech Solutions Ltd",
        legal_name: "FinTech Solutions Limited",
        entity_type: :corporation,
        industry_sector: "Financial Services",
        business_description:
          "Innovative financial technology company providing digital payment solutions and blockchain services.",
        registration_number: "FT-2020-003",
        tax_id: "456789123",
        website: "https://fintechsolutions.com",
        email: "hello@fintechsolutions.com",
        phone: "+1-555-0789",
        headquarters_address: %{
          "street" => "789 Financial District",
          "city" => "New York",
          "state" => "NY",
          "postal_code" => "10004",
          "country" => "United States"
        },
        jurisdiction: "New York",
        country_code: "US",
        founded_date: ~D[2020-06-01],
        incorporated_date: ~D[2020-07-01],
        fiscal_year_end: "December 31",
        employee_count: 85,
        annual_revenue: Decimal.new("8500000.00"),
        market_capitalization: Decimal.new("45000000.00"),
        tags: ["fintech", "payments", "blockchain", "digital"],
        risk_profile: "Medium",
        compliance_status: "Compliant"
      }
    ]

    entities_data
    |> Enum.map(fn entity_data ->
      case Enterprise.create_entity(entity_data) do
        {:ok, entity} ->
          entity

        {:error, changeset} ->
          Logger.error("Failed to create entity: #{inspect(changeset)}")
          nil
      end
    end)
    |> Enum.filter(& &1)
  end

  defp seed_financial_data(entity) do
    # Create 12 months of financial data
    Enum.each(1..12, fn month ->
      month_date = Date.new!(2024, month, 1)
      period_end = Date.end_of_month(month_date)

      # Base financial metrics with monthly variation
      base_revenue =
        case entity.name do
          "TechCorp Industries" -> 1_200_000 + :rand.uniform(200_000)
          "Global Manufacturing Corp" -> 10_000_000 + :rand.uniform(2_000_000)
          "FinTech Solutions Ltd" -> 700_000 + :rand.uniform(100_000)
          _ -> 500_000 + :rand.uniform(100_000)
        end

      financial_attrs = %{
        entity_id: entity.id,
        reporting_period: "2024-#{String.pad_leading(to_string(month), 2, "0")}",
        period_type: :monthly,
        period_start: month_date,
        period_end: period_end,
        fiscal_year: 2024,
        total_revenue: Decimal.new(base_revenue),
        recurring_revenue: Decimal.new(trunc(base_revenue * 0.7)),
        one_time_revenue: Decimal.new(trunc(base_revenue * 0.3)),
        revenue_growth_rate: Decimal.new(5 + :rand.uniform(10)),
        cost_of_goods_sold: Decimal.new(trunc(base_revenue * 0.4)),
        operating_expenses: Decimal.new(trunc(base_revenue * 0.3)),
        sales_marketing_expenses: Decimal.new(trunc(base_revenue * 0.15)),
        research_development_expenses: Decimal.new(trunc(base_revenue * 0.08)),
        administrative_expenses: Decimal.new(trunc(base_revenue * 0.07)),
        operating_cash_flow: Decimal.new(trunc(base_revenue * 0.2)),
        investing_cash_flow: Decimal.new(trunc(base_revenue * -0.05)),
        financing_cash_flow: Decimal.new(trunc(base_revenue * 0.02)),
        free_cash_flow: Decimal.new(trunc(base_revenue * 0.15)),
        cash_and_equivalents: Decimal.new(trunc(base_revenue * 2.5)),
        financial_health_score: Decimal.new(75 + :rand.uniform(20)),
        data_source: "Generated",
        audited: month == 12
      }

      case Enterprise.create_financial_data(financial_attrs) do
        {:ok, _financial} ->
          :ok

        {:error, changeset} ->
          Logger.error("Failed to create financial data for #{entity.name}: #{inspect(changeset)}")
      end
    end)
  end

  defp seed_revenue_data(entity) do
    # Create revenue records for the last 90 days
    today = Date.utc_today()

    Enum.each(1..90, fn days_ago ->
      revenue_date = Date.add(today, -days_ago)

      # Create 1-5 revenue records per day
      num_records = 1 + :rand.uniform(4)

      Enum.each(1..num_records, fn _i ->
        amount =
          case entity.name do
            "TechCorp Industries" -> 25_000 + :rand.uniform(75_000)
            "Global Manufacturing Corp" -> 150_000 + :rand.uniform(500_000)
            "FinTech Solutions Ltd" -> 15_000 + :rand.uniform(35_000)
            _ -> 5_000 + :rand.uniform(20_000)
          end

        revenue_attrs = %{
          entity_id: entity.id,
          revenue_date: revenue_date,
          revenue_type: Enum.random([:product_sales, :service_revenue, :subscription, :licensing]),
          revenue_amount: Decimal.new(amount),
          customer_segment: Enum.random([:enterprise, :mid_market, :smb]),
          sales_channel: Enum.random([:direct, :partner, :online]),
          customer_type: Enum.random([:new, :existing, :expansion, :renewal]),
          is_recurring: :rand.uniform() > 0.4,
          gross_margin: Decimal.new(60 + :rand.uniform(30)),
          forecast_confidence: Decimal.new(80 + :rand.uniform(15)),
          data_source: "Generated"
        }

        case Enterprise.create_revenue_record(revenue_attrs) do
          {:ok, _revenue} ->
            :ok

          {:error, changeset} ->
            Logger.error("Failed to create revenue data: #{inspect(changeset)}")
        end
      end)
    end)
  end

  defp seed_risk_data(entity) do
    risk_scenarios = [
      %{
        risk_name: "Cybersecurity Threats",
        risk_description: "Risk of data breaches, ransomware attacks, and other cyber threats.",
        risk_category: :technology,
        probability: 35,
        impact_score: 85,
        risk_level: :high
      },
      %{
        risk_name: "Market Competition",
        risk_description: "Increasing competition from new market entrants and existing players.",
        risk_category: :market,
        probability: 65,
        impact_score: 70,
        risk_level: :high
      },
      %{
        risk_name: "Regulatory Changes",
        risk_description: "Changes in industry regulations that could impact operations.",
        risk_category: :compliance,
        probability: 45,
        impact_score: 60,
        risk_level: :medium
      },
      %{
        risk_name: "Key Personnel Risk",
        risk_description: "Risk of losing critical employees and institutional knowledge.",
        risk_category: :operational,
        probability: 30,
        impact_score: 75,
        risk_level: :medium
      },
      %{
        risk_name: "Supply Chain Disruption",
        risk_description: "Potential disruptions to supply chain affecting operations.",
        risk_category: :operational,
        probability: 40,
        impact_score: 80,
        risk_level: :high
      }
    ]

    Enum.each(risk_scenarios, fn risk_data ->
      risk_attrs =
        Map.merge(risk_data, %{
          entity_id: entity.id,
          financial_impact_expected: Decimal.new(100_000 + :rand.uniform(500_000)),
          time_horizon: Enum.random([:short_term, :medium_term, :long_term]),
          frequency: Enum.random([:unlikely, :possible, :likely]),
          status: :monitored,
          mitigation_status: Enum.random([:not_started, :in_progress, :ongoing]),
          data_source: "Generated"
        })

      case Enterprise.create_risk_assessment(risk_attrs) do
        {:ok, _risk} ->
          :ok

        {:error, changeset} ->
          Logger.error("Failed to create risk data: #{inspect(changeset)}")
      end
    end)
  end

  defp seed_market_data(entity) do
    market_attrs = %{
      entity_id: entity.id,
      market_name: "#{entity.industry_sector} Market",
      market_description: "Primary market for #{entity.name} operations.",
      market_type: :serviceable_addressable_market,
      geographic_scope: :national,
      market_size_current: Decimal.new(5_000_000_000 + :rand.uniform(10_000_000_000)),
      market_growth_rate: Decimal.new(5 + :rand.uniform(15)),
      market_maturity: :growth,
      market_share: Decimal.new(2 + :rand.uniform(15)),
      market_position: Enum.random([:challenger, :follower, :niche]),
      competitive_intensity: :high,
      brand_recognition: Decimal.new(40 + :rand.uniform(40)),
      customer_satisfaction: Decimal.new(70 + :rand.uniform(25)),
      analysis_type: :competitive,
      data_sources: ["Industry Reports", "Market Research", "Competitive Analysis"],
      validation_status: :validated
    }

    case Enterprise.create_market_analysis(market_attrs) do
      {:ok, _market} ->
        :ok

      {:error, changeset} ->
        Logger.error("Failed to create market data: #{inspect(changeset)}")
    end
  end

  defp seed_dependency_data(entity) do
    dependencies = [
      %{
        dependency_name: "Cloud Infrastructure",
        dependency_description: "Primary cloud computing infrastructure for applications and data.",
        dependency_type: :infrastructure,
        criticality: :critical,
        business_impact: :severe,
        vendor_name: "AWS",
        availability_requirement: 99.9
      },
      %{
        dependency_name: "Payment Processing",
        dependency_description: "Third-party payment processing service for customer transactions.",
        dependency_type: :vendor,
        criticality: :high,
        business_impact: :high,
        vendor_name: "Stripe",
        availability_requirement: 99.95
      },
      %{
        dependency_name: "ERP System",
        dependency_description: "Enterprise resource planning system for business operations.",
        dependency_type: :system,
        criticality: :high,
        business_impact: :medium,
        vendor_name: "SAP",
        availability_requirement: 99.5
      },
      %{
        dependency_name: "Customer Database",
        dependency_description: "Primary customer data storage and management system.",
        dependency_type: :data,
        criticality: :critical,
        business_impact: :severe,
        availability_requirement: 99.99
      }
    ]

    Enum.each(dependencies, fn dep_data ->
      dep_attrs =
        Map.merge(dep_data, %{
          entity_id: entity.id,
          financial_impact_per_hour: Decimal.new(5_000 + :rand.uniform(20_000)),
          current_availability: Decimal.new(98 + :rand.uniform() * 2),
          failure_probability: Decimal.new(:rand.uniform(10)),
          single_point_of_failure: :rand.uniform() > 0.7,
          monitoring_status: :comprehensive,
          dependency_status: :active,
          data_source: "Generated"
        })

      case Enterprise.create_dependency(dep_attrs) do
        {:ok, _dependency} ->
          :ok

        {:error, changeset} ->
          Logger.error("Failed to create dependency data: #{inspect(changeset)}")
      end
    end)
  end

  defp seed_consolidation_data(entity) do
    # Only create consolidation data for some entities
    if :rand.uniform() > 0.5 do
      consolidation_attrs = %{
        entity_id: entity.id,
        consolidation_name: "Strategic Acquisition 2024",
        consolidation_description: "Acquisition of complementary business to expand market presence.",
        consolidation_type: :acquisition,
        target_entity_name: "Target Company Ltd",
        transaction_value: Decimal.new(5_000_000 + :rand.uniform(15_000_000)),
        current_phase: Enum.random([:due_diligence, :negotiation, :integration]),
        announcement_date: Date.add(Date.utc_today(), -30 - :rand.uniform(90)),
        expected_closing_date: Date.add(Date.utc_today(), 30 + :rand.uniform(180)),
        projected_synergies: Decimal.new(1_000_000 + :rand.uniform(3_000_000)),
        integration_progress: Decimal.new(:rand.uniform(80)),
        synergy_realization_rate: Decimal.new(50 + :rand.uniform(40)),
        consolidation_status: :active,
        data_source: "Generated"
      }

      case Enterprise.create_consolidation(consolidation_attrs) do
        {:ok, _consolidation} ->
          :ok

        {:error, changeset} ->
          Logger.error("Failed to create consolidation data: #{inspect(changeset)}")
      end
    end
  end
end

# Run the seeding
EnterpriseSeedData.seed_all()
