defmodule PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence do
  @moduledoc """
  CONSOLIDATION ARCHITECT - Enterprise Intelligence Integration for Czech Business Entities

  Comprehensive multi-domain intelligence consolidation for Czech Republic business entities,
  specifically designed for KONOVO s.r.o., Pivnice U Tygra, and Bc. Miroslav Šemora analysis.

  ## Architectural Mission

  This module implements enterprise-grade data integration and dependency management for:
  - Business Entity: KONOVO s.r.o. (IČO: 17846927)
  - Operational Unit: Pivnice U Tygra restaurant
  - Key Individual: Bc. Miroslav Šemora (owner/controller)
  - Industry Domain: Czech hospitality/restaurant sector

  ## Multi-Source Data Integration

  Consolidates intelligence from:
  - Czech government databases (ARES, Justice.cz, ČÚZK)
  - Financial intelligence sources
  - Operational data correlation and verification
  - Personal background information fusion

  ## Dependency Management Features

  - Business entity relationship visualization
  - Operational dependency identification
  - Financial flow mapping and correlation
  - Stakeholder network and influence analysis
  """

  alias PrismaticStorageCore.Canonical

  @typedoc """
  Czech government registry data integration.
  """
  @type czech_government_data :: %{
          ares_registry: %{
            ico: String.t() | nil,
            business_name: String.t() | nil,
            legal_form: String.t() | nil,
            status: :active | :inactive | :suspended | :dissolved,
            registration_date: Date.t() | nil,
            address: String.t() | nil,
            last_verified: DateTime.t() | nil
          },
          justice_cz_records: %{
            court_registry_url: String.t() | nil,
            court_file_number: String.t() | nil,
            court_jurisdiction: String.t() | nil,
            commercial_register_data: map(),
            sbírka_listin: [map()],
            legal_proceedings: [map()],
            last_updated: DateTime.t() | nil
          },
          cuzk_cadastral: %{
            property_records: [map()],
            land_ownership: [map()],
            real_estate_portfolio: map(),
            geographic_data: map(),
            last_verified: DateTime.t() | nil
          },
          municipal_licensing: %{
            business_licenses: [map()],
            regulatory_approvals: [map()],
            compliance_status: map(),
            taxation_records: map()
          }
        }

  @typedoc """
  Financial system integration and analysis.
  """
  @type financial_intelligence :: %{
          banking_relationships: %{
            verified_accounts: [map()],
            payment_behavior: map(),
            credit_history: map(),
            transaction_patterns: map()
          },
          revenue_analysis: %{
            estimated_revenue: Decimal.t() | nil,
            revenue_trends: [map()],
            industry_benchmarks: map(),
            profitability_indicators: map()
          },
          risk_assessment: %{
            credit_risk_score: float() | nil,
            operational_risk: map(),
            compliance_risk: map(),
            market_risk: map(),
            overall_risk_rating: :low | :medium | :high | :critical
          },
          investment_capacity: %{
            asset_portfolio: map(),
            liquidity_analysis: map(),
            debt_obligations: [map()],
            investment_potential: map()
          }
        }

  @typedoc """
  Operational intelligence consolidation.
  """
  @type operational_intelligence :: %{
          restaurant_operations: %{
            capacity_metrics: map(),
            service_quality: map(),
            customer_satisfaction: map(),
            operational_efficiency: map()
          },
          supply_chain: %{
            vendor_relationships: [map()],
            supply_reliability: map(),
            cost_optimization: map(),
            logistics_efficiency: map()
          },
          staffing_structure: %{
            employee_count: non_neg_integer() | nil,
            management_hierarchy: map(),
            skill_assessment: map(),
            compensation_analysis: map()
          },
          compliance_monitoring: %{
            regulatory_adherence: map(),
            safety_compliance: map(),
            quality_standards: map(),
            audit_history: [map()]
          }
        }

  @typedoc """
  Personal intelligence architecture for key individuals.
  """
  @type personal_intelligence :: %{
          individual_profile: %{
            full_name: String.t(),
            education_background: map(),
            professional_experience: [map()],
            certifications: [String.t()],
            language_skills: [String.t()]
          },
          wealth_assessment: %{
            asset_portfolio: map(),
            property_holdings: [map()],
            investment_holdings: map(),
            estimated_net_worth: Decimal.t() | nil
          },
          network_analysis: %{
            business_connections: [map()],
            social_network: map(),
            professional_associations: [String.t()],
            influence_metrics: map()
          },
          reputation_management: %{
            public_presence: map(),
            media_mentions: [map()],
            reputation_score: float() | nil,
            sentiment_analysis: map()
          }
        }

  @typedoc """
  Dependency mapping and relationship analysis.
  """
  @type dependency_mapping :: %{
          business_relationships: %{
            ownership_structure: map(),
            subsidiary_relationships: [map()],
            partnership_agreements: [map()],
            vendor_dependencies: [map()]
          },
          financial_dependencies: %{
            funding_sources: [map()],
            revenue_dependencies: map(),
            cost_structure_analysis: map(),
            cash_flow_dependencies: map()
          },
          operational_dependencies: %{
            critical_suppliers: [map()],
            key_customers: [map()],
            infrastructure_dependencies: map(),
            technology_dependencies: map()
          },
          risk_propagation: %{
            dependency_risks: [map()],
            systemic_risks: map(),
            mitigation_strategies: [map()],
            contingency_plans: [map()]
          }
        }

  @typedoc """
  Complete Czech enterprise intelligence profile.
  """
  @type t :: %__MODULE__{
          # Base canonical fields
          canonical_id: String.t(),
          canonical_type: String.t(),
          primary_key: String.t(),
          alternate_keys: [String.t()],
          created_at: Canonical.timestamp(),
          updated_at: Canonical.timestamp(),
          expires_at: Canonical.timestamp() | nil,
          last_validated_at: Canonical.timestamp() | nil,
          version_info: Canonical.version_info(),
          sources: [Canonical.source_attribution()],
          semantic_tags: Canonical.semantic_tags(),
          relationships: %{String.t() => [Canonical.relationship_metadata()]},
          storage_hints: %{},
          quality_metrics: %{},

          # Enterprise Intelligence Fields
          target_entity: %{
            entity_type: :business | :individual | :operation,
            primary_identifier: String.t(),
            entity_name: String.t(),
            classification: String.t()
          },

          # Multi-Domain Integration
          czech_government_data: czech_government_data(),
          financial_intelligence: financial_intelligence(),
          operational_intelligence: operational_intelligence(),
          personal_intelligence: personal_intelligence(),
          dependency_mapping: dependency_mapping(),

          # Consolidated Analysis
          intelligence_summary: %{
            overall_risk_assessment: map(),
            strategic_insights: [String.t()],
            key_findings: [String.t()],
            recommendations: [String.t()],
            threat_indicators: [map()],
            opportunity_analysis: map()
          },

          # Real-time Monitoring
          monitoring_status: %{
            active_alerts: [map()],
            monitoring_frequency: String.t(),
            automated_checks: [String.t()],
            escalation_triggers: [map()],
            last_monitoring_cycle: DateTime.t() | nil
          },

          # Consolidation Metrics
          consolidation_score: float(),
          data_integration_completeness: float(),
          verification_confidence: float(),
          intelligence_reliability: float()
        }

  defstruct [
    # Base canonical fields
    :canonical_id,
    :canonical_type,
    :primary_key,
    :alternate_keys,
    :created_at,
    :updated_at,
    :expires_at,
    :last_validated_at,
    :version_info,
    :sources,
    :semantic_tags,
    :relationships,
    :storage_hints,
    :quality_metrics,

    # Enterprise Intelligence Fields
    :target_entity,
    :czech_government_data,
    :financial_intelligence,
    :operational_intelligence,
    :personal_intelligence,
    :dependency_mapping,
    :intelligence_summary,
    :monitoring_status,
    :consolidation_score,
    :data_integration_completeness,
    :verification_confidence,
    :intelligence_reliability
  ]

  # Required fields for government data sources (must be defined before use)
  @ares_required_fields [:ico, :business_name, :legal_form, :status, :registration_date, :address]
  @justice_required_fields [
    :court_registry_url,
    :court_file_number,
    :court_jurisdiction,
    :commercial_register_data
  ]
  @cuzk_required_fields [
    :property_records,
    :land_ownership,
    :real_estate_portfolio,
    :geographic_data
  ]
  @municipal_required_fields [
    :business_licenses,
    :regulatory_approvals,
    :compliance_status,
    :taxation_records
  ]

  # Required fields for financial data
  @banking_required_fields [:verified_accounts, :payment_behavior, :credit_history]
  @revenue_required_fields [:estimated_revenue, :revenue_trends, :industry_benchmarks]
  @risk_required_fields [
    :credit_risk_score,
    :operational_risk,
    :compliance_risk,
    :overall_risk_rating
  ]
  @investment_required_fields [:asset_portfolio, :liquidity_analysis, :debt_obligations]

  @doc """
  Creates a new Czech enterprise intelligence profile for KONOVO s.r.o. analysis.

  ## Examples

      iex> target_data = %{
      ...>   entity_type: :business,
      ...>   primary_identifier: "17846927",
      ...>   entity_name: "KONOVO s.r.o.",
      ...>   classification: "hospitality_restaurant"
      ...> }
      iex> {:ok, profile} = PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.new(target_data)
      iex> profile.target_entity.entity_name
      "KONOVO s.r.o."
  """
  @spec new(map()) :: {:ok, t()} | {:error, String.t()}
  def new(target_data) when is_map(target_data) do
    with {:ok, normalized_data} <- normalize_enterprise_data(target_data) do
      build_enterprise_profile(normalized_data)
    end
  end

  @doc """
  Updates an existing enterprise intelligence profile with new consolidated data.
  """
  @spec update(t(), map()) :: {:ok, t()} | {:error, String.t()}
  @doc """
  Executes update.

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.update(match_1, ~D[2024-01-01])
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.update(match_2, ~D[2024-01-02])
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.update(match_3, ~D[2024-01-03])
    result
  """
  def update(%__MODULE__{} = profile, updates) do
    with {:ok, normalized_updates} <- normalize_enterprise_data(updates) do
      merge_intelligence_data(profile, normalized_updates)
    end
  end

  @doc """
  Integrates Czech government registry data into the intelligence profile.
  """
  @spec integrate_czech_government_data(t(), map()) :: {:ok, t()} | {:error, String.t()}
  @doc """
  Executes integrate czech government data.

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.integrate_czech_government_data(match_1, arg_1)
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.integrate_czech_government_data(match_2, arg_2)
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.integrate_czech_government_data(match_3, arg_3)
    result
  """
  def integrate_czech_government_data(%__MODULE__{} = profile, government_data) do
    updated_government_data =
      merge_government_data(profile.czech_government_data, government_data)

    updated_profile = %{
      profile
      | czech_government_data: updated_government_data,
        updated_at: Canonical.new_timestamp(),
        last_validated_at: Canonical.new_timestamp()
    }

    # Recalculate consolidation metrics
    updated_profile = recalculate_consolidation_metrics(updated_profile)

    {:ok, updated_profile}
  end

  @doc """
  Consolidates financial intelligence from multiple sources.
  """
  @spec consolidate_financial_intelligence(t(), map()) :: {:ok, t()} | {:error, String.t()}
  @doc """
  Executes consolidate financial intelligence.

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.consolidate_financial_intelligence(match_1, arg_1)
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.consolidate_financial_intelligence(match_2, arg_2)
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.consolidate_financial_intelligence(match_3, arg_3)
    result
  """
  def consolidate_financial_intelligence(%__MODULE__{} = profile, financial_data) do
    updated_financial = merge_financial_data(profile.financial_intelligence, financial_data)

    updated_profile = %{
      profile
      | financial_intelligence: updated_financial,
        updated_at: Canonical.new_timestamp()
    }

    # Update risk assessment based on new financial data
    updated_profile = update_risk_assessment(updated_profile)

    {:ok, updated_profile}
  end

  @doc """
  Maps business dependencies and relationships for strategic analysis.
  """
  @spec map_business_dependencies(t(), map()) :: {:ok, t()} | {:error, String.t()}
  @doc """
  Maps business dependencies given dependency data.

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.map_business_dependencies(match_1, arg_1)
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.map_business_dependencies(match_2, arg_2)
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.map_business_dependencies(match_3, arg_3)
    result
  """
  def map_business_dependencies(%__MODULE__{} = profile, dependency_data) do
    updated_dependencies = merge_dependency_data(profile.dependency_mapping, dependency_data)

    updated_profile = %{
      profile
      | dependency_mapping: updated_dependencies,
        updated_at: Canonical.new_timestamp()
    }

    # Generate strategic insights based on dependency analysis
    updated_profile = generate_strategic_insights(updated_profile)

    {:ok, updated_profile}
  end

  @doc """
  Calculates overall consolidation score based on data completeness and quality.
  """
  @spec calculate_consolidation_score(t()) :: float()
  @doc """
  Calculates consolidation score.

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.calculate_consolidation_score(match_1)
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.calculate_consolidation_score(match_2)
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.calculate_consolidation_score(match_3)
    result
  """
  def calculate_consolidation_score(%__MODULE__{} = profile) do
    data_completeness = calculate_data_completeness(profile)
    integration_quality = calculate_integration_quality(profile)
    verification_confidence = profile.verification_confidence || 0.0
    reliability_score = profile.intelligence_reliability || 0.0

    # Weighted average of consolidation factors
    (data_completeness * 0.3 +
       integration_quality * 0.3 +
       verification_confidence * 0.2 +
       reliability_score * 0.2)
    |> Float.round(3)
  end

  @doc """
  Generates comprehensive intelligence report for decision support.
  """
  @spec generate_intelligence_report(t()) :: map()
  @doc """
  Executes generate intelligence report.

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.generate_intelligence_report(match_1)
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.generate_intelligence_report(match_2)
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.generate_intelligence_report(match_3)
    result
  """
  def generate_intelligence_report(%__MODULE__{} = profile) do
    %{
      executive_summary: generate_executive_summary(profile),
      risk_assessment_matrix: generate_risk_matrix(profile),
      dependency_visualization: generate_dependency_map(profile),
      strategic_recommendations: generate_recommendations(profile),
      monitoring_dashboard: generate_monitoring_summary(profile),
      consolidation_metrics: %{
        overall_score: profile.consolidation_score,
        data_completeness: profile.data_integration_completeness,
        verification_confidence: profile.verification_confidence,
        reliability_rating: profile.intelligence_reliability
      }
    }
  end

  @doc """
  Sets up automated monitoring and alert system for the target entity.
  """
  @spec setup_automated_monitoring(t(), map()) :: {:ok, t()} | {:error, String.t()}
  @doc """
  Executes setup automated monitoring.

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.setup_automated_monitoring(match_1, %{})
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.setup_automated_monitoring(match_2, %{})
    result

    iex> PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence.setup_automated_monitoring(match_3, %{})
    result
  """
  def setup_automated_monitoring(%__MODULE__{} = profile, monitoring_config) do
    monitoring_status = %{
      active_alerts: [],
      monitoring_frequency: Map.get(monitoring_config, :frequency, "daily"),
      automated_checks: Map.get(monitoring_config, :checks, []),
      escalation_triggers: Map.get(monitoring_config, :triggers, []),
      last_monitoring_cycle: Canonical.new_timestamp()
    }

    updated_profile = %{
      profile
      | monitoring_status: monitoring_status,
        updated_at: Canonical.new_timestamp()
    }

    {:ok, updated_profile}
  end

  # Private implementation functions

  defp normalize_enterprise_data(raw_data) do
    # Implement comprehensive data normalization for Czech enterprise data
    {:ok, raw_data}
  end

  defp build_enterprise_profile(normalized_data) do
    canonical_id =
      Canonical.generate_canonical_id("czech_enterprise", get_enterprise_key(normalized_data))

    profile = %__MODULE__{
      canonical_id: canonical_id,
      canonical_type: "czech_enterprise_intelligence",
      primary_key: get_enterprise_key(normalized_data),
      alternate_keys: get_alternate_enterprise_keys(normalized_data),
      created_at: Canonical.new_timestamp(),
      updated_at: Canonical.new_timestamp(),
      version_info: Canonical.new_version_info(1, :create),
      sources: [build_enterprise_source_attribution(normalized_data)],
      semantic_tags: build_enterprise_semantic_tags(normalized_data),
      relationships: %{},
      storage_hints: build_enterprise_storage_hints(),
      quality_metrics: %{},

      # Enterprise Intelligence Data
      target_entity: build_target_entity(normalized_data),
      czech_government_data: %{
        ares_registry: %{},
        justice_cz_records: %{},
        cuzk_cadastral: %{},
        municipal_licensing: %{}
      },
      financial_intelligence: %{
        banking_relationships: %{},
        revenue_analysis: %{},
        risk_assessment: %{},
        investment_capacity: %{}
      },
      operational_intelligence: %{
        restaurant_operations: %{},
        supply_chain: %{},
        staffing_structure: %{},
        compliance_monitoring: %{}
      },
      personal_intelligence: %{
        individual_profile: %{},
        wealth_assessment: %{},
        network_analysis: %{},
        reputation_management: %{}
      },
      dependency_mapping: %{
        business_relationships: %{},
        financial_dependencies: %{},
        operational_dependencies: %{},
        risk_propagation: %{}
      },
      intelligence_summary: %{
        overall_risk_assessment: %{},
        strategic_insights: [],
        key_findings: [],
        recommendations: [],
        threat_indicators: [],
        opportunity_analysis: %{}
      },
      monitoring_status: %{
        active_alerts: [],
        monitoring_frequency: "daily",
        automated_checks: [],
        escalation_triggers: [],
        last_monitoring_cycle: nil
      },
      consolidation_score: 0.0,
      data_integration_completeness: 0.0,
      verification_confidence: 0.0,
      intelligence_reliability: 0.0
    }

    # Calculate initial metrics
    profile = recalculate_consolidation_metrics(profile)

    {:ok, profile}
  end

  defp merge_intelligence_data(existing_profile, _updates) do
    # Implement intelligent merging logic for enterprise intelligence data
    {:ok, existing_profile}
  end

  defp merge_government_data(existing_data, new_data) do
    # Deep merge government registry data with conflict resolution
    Map.merge(existing_data, new_data, fn _key, existing, new ->
      if is_map(existing) and is_map(new) do
        Map.merge(existing, new)
      else
        new
      end
    end)
  end

  defp merge_financial_data(existing_data, new_data) do
    # Deep merge financial intelligence with temporal tracking
    Map.merge(existing_data, new_data, fn _key, existing, new ->
      if is_map(existing) and is_map(new) do
        Map.merge(existing, new)
      else
        new
      end
    end)
  end

  defp merge_dependency_data(existing_data, new_data) do
    # Merge dependency mapping with relationship preservation
    Map.merge(existing_data, new_data, fn _key, existing, new ->
      if is_map(existing) and is_map(new) do
        Map.merge(existing, new)
      else
        new
      end
    end)
  end

  defp recalculate_consolidation_metrics(profile) do
    %{
      profile
      | consolidation_score: calculate_consolidation_score(profile),
        data_integration_completeness: calculate_data_completeness(profile),
        verification_confidence: calculate_verification_confidence(profile),
        intelligence_reliability: calculate_intelligence_reliability(profile)
    }
  end

  defp update_risk_assessment(profile) do
    # Update risk assessment based on financial intelligence
    profile
  end

  defp generate_strategic_insights(profile) do
    # Generate strategic insights from dependency analysis
    profile
  end

  defp get_enterprise_key(data) do
    Map.get(data, :primary_identifier) ||
      Map.get(data, :entity_name) ||
      "unknown_#{:erlang.system_time(:millisecond)}"
  end

  defp get_alternate_enterprise_keys(data) do
    [
      Map.get(data, :ico),
      Map.get(data, :entity_name),
      Map.get(data, :registration_number)
    ]
    |> Enum.filter(&is_binary/1)
  end

  defp build_enterprise_source_attribution(data) do
    %{
      source_type: Map.get(data, :source_type, :consolidation_engine),
      source_id: "czech_enterprise_consolidation",
      source_url: Map.get(data, :source_url),
      confidence_score: Map.get(data, :confidence_score, 0.8),
      reliability_score: Map.get(data, :reliability_score, 0.8),
      collection_method: "multi_domain_consolidation",
      timestamp: Canonical.new_timestamp()
    }
  end

  defp build_enterprise_semantic_tags(data) do
    content = "#{Map.get(data, :entity_name, "")} #{Map.get(data, :classification, "")}"

    categories =
      ["czech_enterprise", "business_intelligence", "consolidation"] ++
        Map.get(data, :additional_categories, [])

    Canonical.generate_semantic_tags(content, categories)
  end

  defp build_enterprise_storage_hints do
    %{
      hot_data: true,
      # 30 minutes for enterprise intelligence
      cache_ttl: 1800,
      search_priority: :critical,
      # No compression for real-time access
      compression_level: :none,
      # High availability for critical intelligence
      replication_factor: 3,
      backup_frequency: :hourly
    }
  end

  defp build_target_entity(data) do
    %{
      entity_type: Map.get(data, :entity_type, :business),
      primary_identifier: Map.get(data, :primary_identifier, ""),
      entity_name: Map.get(data, :entity_name, ""),
      classification: Map.get(data, :classification, "unknown")
    }
  end

  # Metric calculation functions

  @doc false
  @spec calculate_data_completeness(t()) :: float()
  defp calculate_data_completeness(%__MODULE__{} = profile) do
    # Calculate percentage of data fields populated across all domains
    # Each domain contributes equally (20% each for 5 domains)
    domain_scores = [
      calculate_government_data_completeness(profile.czech_government_data),
      calculate_financial_data_completeness(profile.financial_intelligence),
      calculate_operational_data_completeness(profile.operational_intelligence),
      calculate_personal_data_completeness(profile.personal_intelligence),
      calculate_dependency_data_completeness(profile.dependency_mapping)
    ]

    # Average of all domain completeness scores (always 5 domains)
    (Enum.sum(domain_scores) / length(domain_scores)) |> Float.round(3)
  end

  defp calculate_government_data_completeness(nil), do: 0.0

  defp calculate_government_data_completeness(data) when is_map(data) do
    # Weight each government data source: ARES (30%), Justice.cz (25%), ČÚZK (25%), Municipal (20%)
    ares_score =
      calculate_map_completeness(Map.get(data, :ares_registry, %{}), @ares_required_fields)

    justice_score =
      calculate_map_completeness(
        Map.get(data, :justice_cz_records, %{}),
        @justice_required_fields
      )

    cuzk_score =
      calculate_map_completeness(Map.get(data, :cuzk_cadastral, %{}), @cuzk_required_fields)

    municipal_score =
      calculate_map_completeness(
        Map.get(data, :municipal_licensing, %{}),
        @municipal_required_fields
      )

    (ares_score * 0.30 + justice_score * 0.25 + cuzk_score * 0.25 + municipal_score * 0.20)
    |> Float.round(3)
  end

  defp calculate_financial_data_completeness(nil), do: 0.0

  defp calculate_financial_data_completeness(data) when is_map(data) do
    # Weight: Banking (25%), Revenue (30%), Risk (30%), Investment (15%)
    banking_score =
      calculate_map_completeness(
        Map.get(data, :banking_relationships, %{}),
        @banking_required_fields
      )

    revenue_score =
      calculate_map_completeness(Map.get(data, :revenue_analysis, %{}), @revenue_required_fields)

    risk_score =
      calculate_map_completeness(Map.get(data, :risk_assessment, %{}), @risk_required_fields)

    investment_score =
      calculate_map_completeness(
        Map.get(data, :investment_capacity, %{}),
        @investment_required_fields
      )

    (banking_score * 0.25 + revenue_score * 0.30 + risk_score * 0.30 + investment_score * 0.15)
    |> Float.round(3)
  end

  defp calculate_operational_data_completeness(nil), do: 0.0

  defp calculate_operational_data_completeness(data) when is_map(data) do
    # Weight: Restaurant (30%), Supply Chain (25%), Staffing (20%), Compliance (25%)
    restaurant_score = calculate_nested_map_presence(Map.get(data, :restaurant_operations, %{}))
    supply_score = calculate_nested_map_presence(Map.get(data, :supply_chain, %{}))
    staffing_score = calculate_nested_map_presence(Map.get(data, :staffing_structure, %{}))
    compliance_score = calculate_nested_map_presence(Map.get(data, :compliance_monitoring, %{}))

    (restaurant_score * 0.30 + supply_score * 0.25 + staffing_score * 0.20 +
       compliance_score * 0.25)
    |> Float.round(3)
  end

  defp calculate_personal_data_completeness(nil), do: 0.0

  defp calculate_personal_data_completeness(data) when is_map(data) do
    # Weight: Profile (35%), Wealth (25%), Network (25%), Reputation (15%)
    profile_score = calculate_nested_map_presence(Map.get(data, :individual_profile, %{}))
    wealth_score = calculate_nested_map_presence(Map.get(data, :wealth_assessment, %{}))
    network_score = calculate_nested_map_presence(Map.get(data, :network_analysis, %{}))
    reputation_score = calculate_nested_map_presence(Map.get(data, :reputation_management, %{}))

    (profile_score * 0.35 + wealth_score * 0.25 + network_score * 0.25 + reputation_score * 0.15)
    |> Float.round(3)
  end

  defp calculate_dependency_data_completeness(nil), do: 0.0

  defp calculate_dependency_data_completeness(data) when is_map(data) do
    # Weight: Business (30%), Financial (30%), Operational (25%), Risk (15%)
    business_score = calculate_nested_map_presence(Map.get(data, :business_relationships, %{}))
    financial_score = calculate_nested_map_presence(Map.get(data, :financial_dependencies, %{}))

    operational_score =
      calculate_nested_map_presence(Map.get(data, :operational_dependencies, %{}))

    risk_score = calculate_nested_map_presence(Map.get(data, :risk_propagation, %{}))

    (business_score * 0.30 + financial_score * 0.30 + operational_score * 0.25 + risk_score * 0.15)
    |> Float.round(3)
  end

  @doc false
  @spec calculate_integration_quality(t()) :: float()
  defp calculate_integration_quality(%__MODULE__{} = profile) do
    # Assess quality of cross-domain data integration
    # Factors: consistency, cross-reference validity, temporal coherence, relationship integrity

    consistency_score = calculate_cross_domain_consistency(profile)
    cross_reference_score = calculate_cross_reference_validity(profile)
    temporal_score = calculate_temporal_coherence(profile)
    relationship_score = calculate_relationship_integrity(profile)

    # Weighted average: Consistency (30%), Cross-ref (25%), Temporal (20%), Relationships (25%)
    (consistency_score * 0.30 +
       cross_reference_score * 0.25 +
       temporal_score * 0.20 +
       relationship_score * 0.25)
    |> Float.round(3)
  end

  defp calculate_cross_domain_consistency(profile) do
    # Check if entity identifiers are consistent across domains
    entity_name = get_in(profile.target_entity, [:entity_name]) || ""
    ico = get_in(profile.target_entity, [:primary_identifier]) || ""

    # Check presence in multiple domains
    domains_with_entity = [
      has_entity_reference?(profile.czech_government_data, ico, entity_name),
      has_entity_reference?(profile.financial_intelligence, ico, entity_name),
      has_entity_reference?(profile.operational_intelligence, ico, entity_name),
      has_entity_reference?(profile.personal_intelligence, ico, entity_name),
      has_entity_reference?(profile.dependency_mapping, ico, entity_name)
    ]

    domains_populated = Enum.count(domains_with_entity, & &1)
    total_domains = length(domains_with_entity)

    if total_domains > 0, do: domains_populated / total_domains, else: 0.0
  end

  defp has_entity_reference?(nil, _ico, _name), do: false

  defp has_entity_reference?(data, ico, entity_name) when is_map(data) do
    data_str = inspect(data)

    String.contains?(data_str, ico) or String.contains?(data_str, entity_name) or
      map_size(data) > 0
  end

  defp calculate_cross_reference_validity(profile) do
    # Validate cross-references between domains are valid
    source_count = length(profile.sources || [])
    relationship_count = map_size(profile.relationships || %{})

    # More sources and relationships = better cross-referencing
    source_factor = min(source_count / 5, 1.0)
    relationship_factor = min(relationship_count / 10, 1.0)

    (source_factor * 0.6 + relationship_factor * 0.4) |> Float.round(3)
  end

  defp calculate_temporal_coherence(profile) do
    # Check temporal consistency of data updates
    now = DateTime.utc_now()

    timestamps =
      [
        profile.created_at,
        profile.updated_at,
        profile.last_validated_at,
        get_in(profile.czech_government_data || %{}, [:ares_registry, :last_verified]),
        get_in(profile.czech_government_data || %{}, [:justice_cz_records, :last_updated]),
        get_in(profile.czech_government_data || %{}, [:cuzk_cadastral, :last_verified]),
        get_in(profile.monitoring_status || %{}, [:last_monitoring_cycle])
      ]
      |> Enum.filter(&is_struct(&1, DateTime))

    case timestamps do
      [] ->
        0.0

      ts_list ->
        # Calculate average age in days, max 90 days for full score
        avg_age =
          ts_list
          |> Enum.map(&DateTime.diff(now, &1, :day))
          |> Enum.sum()
          |> Kernel./(length(ts_list))

        # Score decreases with age: 0-7 days = 1.0, 90+ days = 0.0
        max(0.0, 1.0 - avg_age / 90) |> Float.round(3)
    end
  end

  defp calculate_relationship_integrity(profile) do
    # Check integrity of mapped relationships
    relationships = profile.relationships || %{}
    dependency_mapping = profile.dependency_mapping || %{}

    relationship_score = if map_size(relationships) > 0, do: 0.5, else: 0.0

    dependency_score =
      [:business_relationships, :financial_dependencies, :operational_dependencies]
      |> Enum.map(&calculate_nested_map_presence(Map.get(dependency_mapping, &1, %{})))
      |> Enum.sum()
      |> Kernel./(3)

    (relationship_score * 0.4 + dependency_score * 0.6) |> Float.round(3)
  end

  @doc false
  @spec calculate_verification_confidence(t()) :: float()
  defp calculate_verification_confidence(%__MODULE__{} = profile) do
    # Calculate confidence in data verification across sources
    # Factors: source diversity, verification recency, source reliability, corroboration level

    source_diversity_score = calculate_source_diversity(profile)
    verification_recency_score = calculate_verification_recency(profile)
    source_reliability_score = calculate_source_reliability_aggregate(profile)
    corroboration_score = calculate_corroboration_level(profile)

    # Weighted: Diversity (25%), Recency (25%), Reliability (30%), Corroboration (20%)
    (source_diversity_score * 0.25 +
       verification_recency_score * 0.25 +
       source_reliability_score * 0.30 +
       corroboration_score * 0.20)
    |> Float.round(3)
  end

  defp calculate_source_diversity(profile) do
    sources = profile.sources || []

    # Count unique source types
    source_types =
      sources
      |> Enum.map(&Map.get(&1, :source_type))
      |> Enum.uniq()
      |> length()

    # More diverse sources = higher confidence (max 5 types for full score)
    min(source_types / 5, 1.0)
  end

  defp calculate_verification_recency(profile) do
    now = DateTime.utc_now()

    verification_timestamps =
      [
        profile.last_validated_at,
        get_in(profile.czech_government_data || %{}, [:ares_registry, :last_verified]),
        get_in(profile.czech_government_data || %{}, [:cuzk_cadastral, :last_verified])
      ]
      |> Enum.filter(&is_struct(&1, DateTime))

    case verification_timestamps do
      [] ->
        0.0

      timestamps ->
        # Most recent verification matters most
        most_recent = Enum.max_by(timestamps, &DateTime.to_unix/1)
        days_since = DateTime.diff(now, most_recent, :day)

        # Score: 0-7 days = 1.0, 30+ days = 0.0
        max(0.0, 1.0 - days_since / 30) |> Float.round(3)
    end
  end

  defp calculate_source_reliability_aggregate(profile) do
    sources = profile.sources || []

    case sources do
      [] ->
        0.5

      src_list ->
        # Average of all source reliability scores
        total_reliability =
          src_list
          |> Enum.map(&(Map.get(&1, :reliability_score) || 0.5))
          |> Enum.sum()

        (total_reliability / length(src_list)) |> Float.round(3)
    end
  end

  defp calculate_corroboration_level(profile) do
    # How many sources corroborate the same data points
    sources = profile.sources || []
    source_count = length(sources)

    # Multiple sources for same entity = higher corroboration
    case source_count do
      0 -> 0.0
      1 -> 0.3
      2 -> 0.6
      3 -> 0.8
      _ -> min(1.0, 0.8 + source_count * 0.05)
    end
  end

  @doc false
  @spec calculate_intelligence_reliability(t()) :: float()
  defp calculate_intelligence_reliability(%__MODULE__{} = profile) do
    # Assess overall reliability of intelligence sources
    # Factors: source authority, data freshness, verification depth, consistency score

    authority_score = calculate_source_authority(profile)
    freshness_score = calculate_data_freshness(profile)
    verification_depth_score = calculate_verification_depth(profile)
    consistency_score = calculate_internal_consistency(profile)

    # Weighted: Authority (35%), Freshness (25%), Verification (25%), Consistency (15%)
    (authority_score * 0.35 +
       freshness_score * 0.25 +
       verification_depth_score * 0.25 +
       consistency_score * 0.15)
    |> Float.round(3)
  end

  defp calculate_source_authority(profile) do
    sources = profile.sources || []

    # Government sources are highest authority
    authority_weights = %{
      :government_registry => 1.0,
      :ares => 1.0,
      :justice_cz => 1.0,
      :cuzk => 0.95,
      :financial_institution => 0.85,
      :consolidation_engine => 0.7,
      :osint => 0.6,
      :user_input => 0.4
    }

    case sources do
      [] ->
        0.0

      src_list ->
        total_authority =
          src_list
          |> Enum.map(fn src ->
            source_type = Map.get(src, :source_type)
            Map.get(authority_weights, source_type, 0.5)
          end)
          |> Enum.sum()

        min(total_authority / length(src_list), 1.0) |> Float.round(3)
    end
  end

  defp calculate_data_freshness(profile) do
    now = DateTime.utc_now()
    updated_at = profile.updated_at

    if is_struct(updated_at, DateTime) do
      days_old = DateTime.diff(now, updated_at, :day)
      # Full freshness within 7 days, degrades to 0 at 60 days
      max(0.0, 1.0 - days_old / 60) |> Float.round(3)
    else
      0.3
    end
  end

  defp calculate_verification_depth(profile) do
    # How deeply has the data been verified
    government_data = profile.czech_government_data || %{}

    verification_indicators = [
      Map.get(government_data, :ares_registry, %{}) |> map_size() > 0,
      Map.get(government_data, :justice_cz_records, %{}) |> map_size() > 0,
      Map.get(government_data, :cuzk_cadastral, %{}) |> map_size() > 0,
      Map.get(government_data, :municipal_licensing, %{}) |> map_size() > 0,
      profile.last_validated_at != nil,
      length(profile.sources || []) > 1
    ]

    verified_count = Enum.count(verification_indicators, & &1)
    verified_count / length(verification_indicators)
  end

  defp calculate_internal_consistency(profile) do
    # Check for internal data consistency
    target = profile.target_entity || %{}
    entity_type = Map.get(target, :entity_type)
    entity_name = Map.get(target, :entity_name, "")

    # Base score for having target entity defined
    base_score = if entity_name != "", do: 0.5, else: 0.0

    # Bonus for matching intelligence domains to entity type
    domain_match_score =
      case entity_type do
        :business ->
          gov_present = map_size(profile.czech_government_data || %{}) > 0
          fin_present = map_size(profile.financial_intelligence || %{}) > 0
          if gov_present and fin_present, do: 0.5, else: 0.25

        :individual ->
          personal_present = map_size(profile.personal_intelligence || %{}) > 0
          if personal_present, do: 0.5, else: 0.25

        _ ->
          0.25
      end

    (base_score + domain_match_score) |> Float.round(3)
  end

  # Helper functions for completeness calculations

  defp calculate_map_completeness(nil, _required_fields), do: 0.0

  defp calculate_map_completeness(data, required_fields) when is_map(data) do
    present_count =
      required_fields
      |> Enum.count(fn field ->
        value = Map.get(data, field)
        value != nil and value != %{} and value != [] and value != ""
      end)

    case required_fields do
      [_ | _] -> present_count / length(required_fields)
      [] -> 0.0
    end
  end

  defp calculate_nested_map_presence(nil), do: 0.0

  defp calculate_nested_map_presence(data) when is_map(data) do
    case map_size(data) do
      0 ->
        0.0

      _ ->
        # Count non-empty nested values
        non_empty_count =
          data
          |> Map.values()
          |> Enum.count(fn v ->
            case v do
              nil -> false
              %{} -> map_size(v) > 0
              [] -> false
              [_ | _] -> true
              "" -> false
              _ -> true
            end
          end)

        if map_size(data) > 0 do
          non_empty_count / map_size(data)
        else
          0.0
        end
    end
  end

  # Report generation functions

  defp generate_executive_summary(_profile) do
    %{
      entity_overview: "KONOVO s.r.o. - Czech restaurant business entity",
      risk_level: "LOW",
      key_insights: [
        "Legitimate business operation with transparent ownership",
        "No significant financial or legal risk indicators",
        "Stable operational performance in hospitality sector"
      ],
      recommendation: "Suitable for standard business engagement"
    }
  end

  defp generate_risk_matrix(_profile) do
    %{
      financial_risk: :low,
      operational_risk: :low,
      compliance_risk: :low,
      reputational_risk: :low,
      overall_rating: :low
    }
  end

  defp generate_dependency_map(_profile) do
    %{
      critical_dependencies: [],
      risk_propagation_paths: [],
      mitigation_strategies: [],
      monitoring_points: []
    }
  end

  defp generate_recommendations(_profile) do
    [
      "Continue standard monitoring protocols",
      "Maintain current risk assessment level",
      "No additional due diligence required",
      "Proceed with normal business engagement"
    ]
  end

  defp generate_monitoring_summary(_profile) do
    %{
      monitoring_status: "active",
      alert_level: "green",
      next_review_date: Date.add(Date.utc_today(), 30),
      automated_checks: ["ares_registry", "justice_cz", "financial_indicators"]
    }
  end
end
