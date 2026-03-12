# Global Expansion Configuration - OMEGA ECHO SQUAD
# Multi-region deployment with transcendent capabilities
# Authority: COSMIC CLEARANCE

import Config

# ============================================================================
# GLOBAL EXPANSION MASTER CONFIGURATION
# ============================================================================
# OMEGA ECHO SQUAD: Multi-region deployment for global market transcendence
# Supports Europe, APAC, Americas, and MENA with full compliance adaptation

config :prismatic, :crisis_management,
  crisis_response_enabled: true,
  business_continuity_enabled: true,

  # Crisis response scenarios
  scenarios: %{
    compliance_violation: %{
      severity: :critical,
      response_team: [:ciso, :legal, :compliance, :pr],
      response_time: :immediate,
      communication_plan: :stakeholder_specific
    },
    regional_outage: %{
      severity: :high,
      response_team: [:cto, :ops, :support, :communications],
      response_time: "15_minutes",
      failover: :automatic,
      recovery_objective: "4_hours"
    },
    partnership_crisis: %{
      # ============================================================================
      # MULTI-REGION INFRASTRUCTURE CONFIGURATION
      # ============================================================================
      severity: :medium,
      response_team: [:partnerships_director, :legal, :pr],
      response_time: "1_hour",
      damage_control: :proactive
    },
    reputation_threat: %{
      severity: :high,
      response_team: [:ceo, :pr, :legal, :marketing],
      response_time: :immediate,
      monitoring: :twentyfour_seven,
      response_strategy: :proactive
    }
  },

  # Business continuity plans
  continuity: %{
    regional_failover: %{
      primary_to_secondary: :automatic,
      rto: "4_hours",
      rpo: "1_hour",
      testing_frequency: :monthly
    },
    data_backup: %{
      frequency: :continuous,
      retention: :compliance_based,
      testing: :weekly,
      encryption: :always
    },
    communication_continuity: %{
      channels: [:slack, :teams, :email, :sms],
      backup_channels: [:satellite_phone, :radio],
      contact_trees: :automated
    }
  }

config :prismatic, :cultural_adaptation,
  localization_engine: PrismaticGlobal.CulturalAdapter,

  # Language configuration
  languages: %{
    primary: [:en, :de, :fr, :es, :ja, :zh, :ar],
    secondary: [:it, :pt, :ko, :hi, :nl],
    translation_engine: :deepl_pro,
    cultural_context: :ai_enhanced
  },

  # Regional business practices
  business_practices: %{
    europe: %{
      meeting_styles: :structured,
      decision_making: :consensus_driven,
      documentation: :comprehensive,
      relationship_building: :formal,
      negotiation_style: :methodical
    },
    apac: %{
      meeting_styles: :hierarchical,
      decision_making: :top_down,
      relationship_building: :critical,
      face_saving: :important,
      patience_required: :high
    },
    americas: %{
      meeting_styles: :direct,
      decision_making: :executive,
      time_sensitivity: :high,
      results_focused: :extreme,
      innovation_appetite: :high
    },
    mena: %{
      meeting_styles: :relationship_first,
      decision_making: :consultative,
      trust_building: :essential,
      respect_protocols: :strict,
      patience_required: :very_high
    }
  }

config :prismatic, :data_sovereignty,
  sovereignty_engine: PrismaticGlobal.DataSovereignty,

  # Data classification and handling
  # ============================================================================
  # GLOBAL COMPLIANCE ORCHESTRATION
  # ============================================================================

  data_flows: %{
    customer_data: %{
      residency: :strict_regional,
      processing: :local_only,
      backup: :regional_replication,
      retention: :compliance_driven,
      encryption: :always
    },
    analytics_data: %{
      residency: :flexible,
      processing: :centralized_allowed,
      backup: :global_replication,
      retention: :business_driven,
      encryption: :in_transit_at_rest
    },
    system_logs: %{
      residency: :centralized,
      processing: :global,
      retention: :regional_compliance,
      encryption: :at_rest,
      anonymization: :auto
    }
  },

  # Regional data protection requirements
  regional_requirements: %{
    europe: %{
      data_protection_officer: :required,
      consent_mechanisms: :explicit,
      right_to_erasure: :automated,
      data_portability: :enabled,
      breach_notification: "72_hours"
    },
    apac: %{
      data_protection_officer: :recommended,
      consent_mechanisms: :opt_in,
      cross_border_restrictions: :evaluate,
      local_representative: :required
    },
    americas: %{
      privacy_rights: :california_baseline,
      data_sales_restrictions: :ccpa_compliant,
      consumer_rights: :automated
    },
    mena: %{
      data_protection_officer: :recommended,
      local_data_storage: :preferred,
      government_access: :compliant
    }
  }

config :prismatic, :global_compliance,
  orchestrator_enabled: true,
  adaptive_engine: true,
  continuous_monitoring: true,
  frameworks: %{
    # European Union regulations
    gdpr: %{
      module: PrismaticGlobal.Compliance.GDPR,
      mandatory_regions: [:europe],
      optional_regions: [:mena],
      auto_assessment: true,
      remediation: :automated
    },
    nis2: %{
      module: PrismaticGlobal.Compliance.NIS2,
      # ============================================================================
      # PARTNERSHIP ACQUISITION FRAMEWORK
      # ============================================================================
      mandatory_regions: [:europe],
      critical_entities: :auto_identify,
      incident_response: :automated
    },

    # Asia-Pacific regulations
    pdpa: %{
      module: PrismaticGlobal.Compliance.PDPA,
      mandatory_regions: [:apac],
      countries: [:singapore, :malaysia],
      data_portability: true
    },
    pipeda: %{
      module: PrismaticGlobal.Compliance.PIPEDA,
      mandatory_regions: [:apac],
      countries: [:canada],
      privacy_impact_assessments: true
    },

    # Americas regulations
    ccpa: %{
      module: PrismaticGlobal.Compliance.CCPA,
      mandatory_regions: [:americas],
      states: [:california],
      consumer_rights: :full_implementation
    },
    sox: %{
      module: PrismaticGlobal.Compliance.SOX,
      mandatory_regions: [:americas],
      financial_controls: :comprehensive,
      audit_trail: :immutable
    }
  },

  # Compliance automation settings
  automation: %{
    data_classification: :automatic,
    consent_management: :enabled,
    breach_notification: :automated,
    audit_trail: :comprehensive,
    risk_assessment: :continuous,
    gap_analysis: :real_time
  }

config :prismatic, :global_expansion,
  enabled: System.get_env("GLOBAL_EXPANSION_ENABLED", "true") == "true",
  authority: :cosmic_clearance,

  # Global deployment strategy
  # ============================================================================
  # 24/7 GLOBAL SUPPORT INFRASTRUCTURE
  # ============================================================================
  # Global target metrics
  deployment_strategy: :multi_region_simultaneous,
  transcendence_level: :maximum,
  targets: %{
    revenue_arr_usd: String.to_integer(System.get_env("GLOBAL_TARGET_REVENUE", "50000000")),
    timeline_months: String.to_integer(System.get_env("GLOBAL_TARGET_TIMELINE", "12")),
    market_penetration: %{
      fortune_500: String.to_float(System.get_env("GLOBAL_TARGET_FORTUNE500", "0.25")),
      government: String.to_float(System.get_env("GLOBAL_TARGET_GOVERNMENT", "0.15")),
      enterprise: String.to_float(System.get_env("GLOBAL_TARGET_ENTERPRISE", "0.40"))
    }
  }

config :prismatic, :global_monitoring,
  monitoring_enabled: true,
  alerting_enabled: true,

  # Key performance indicators
  kpis: %{
    revenue: %{
      target_arr_usd: 50_000_000,
      measurement_frequency: :monthly,
      alert_threshold: 0.85,
      breakdown_dimensions: [:region, :vertical, :partnership]
    },
    market_penetration: %{
      fortune_500_target: 0.25,
      government_target: 0.15,
      enterprise_target: 0.40,
      measurement_frequency: :quarterly
    },
    operational: %{
      support_satisfaction: 0.95,
      uptime_global: 0.999,
      compliance_score: 1.00,
      partnership_nps: 0.80
    }
  },

  # Alert configuration
  alerts: %{
    revenue_variance: %{
      threshold: 0.10,
      escalation: :immediate,
      recipients: ["ceo", "cfo", "cro"]
    },
    compliance_violation: %{
      threshold: :any,
      escalation: :immediate,
      recipients: ["ciso", "legal", "compliance"]
    },
    support_degradation: %{
      threshold: 0.90,
      escalation: :fifteen_minutes,
      recipients: ["support_director", "ops_manager"]
    },

    # ============================================================================
    # CULTURAL ADAPTATION SYSTEM
    # ============================================================================

    partnership_issues: %{
      threshold: 0.70,
      escalation: :one_hour,
      recipients: ["partnerships_director", "account_managers"]
    }
  }

config :prismatic, :global_support,
  follow_the_sun_enabled: true,
  singularity_assistance: true,

  # Support zones configuration
  zones: %{
    apac: %{
      hours_utc: "00:00-08:00",
      primary_location: "Singapore",
      languages: [:en, :zh, :ja, :ko],
      specialties: [:government, :enterprise, :compliance],
      team_size: 15,
      escalation_threshold_minutes: 30
    },
    europe: %{
      hours_utc: "08:00-16:00",
      primary_location: "Amsterdam",
      languages: [:en, :de, :fr, :it, :es],
      specialties: [:gdpr, :nis2, :financial_services],
      team_size: 20,
      escalation_threshold_minutes: 30
    },
    americas: %{
      hours_utc: "16:00-00:00",
      primary_location: "New York",
      languages: [:en, :es, :pt],
      specialties: [:fortune_500, :government, :healthcare],
      team_size: 25,
      escalation_threshold_minutes: 15
    }
  },

  # Singularity assistance configuration
  singularity: %{
    ai_augmentation: true,
    real_time_translation: true,
    cultural_context_ai: true,
    escalation_intelligence: true,
    knowledge_synthesis: true,
    predictive_routing: true
  },

  # Service level agreements
  sla: %{
    # ============================================================================
    # MARKET INTELLIGENCE SYSTEM
    # ============================================================================
    response_time_minutes: 15,
    resolution_time_hours: 4,
    satisfaction_target: 0.95,
    escalation_rate_target: 0.05,
    uptime_target: 0.999
  }

config :prismatic, :market_intelligence,
  intelligence_engine: PrismaticGlobal.MarketIntelligence,

  # Market data configuration
  markets: %{
    europe: %{
      market_size_usd: 45_000_000_000,
      growth_rate: 0.12,
      key_verticals: [:financial_services, :government, :energy, :healthcare],
      decision_makers: [:ciso, :cto, :compliance_officer],
      sales_cycle_months: "9-18"
    },
    apac: %{
      market_size_usd: 38_000_000_000,
      growth_rate: 0.15,
      key_verticals: [:government, :manufacturing, :financial_services],
      decision_makers: [:government_cio, :enterprise_cto],
      sales_cycle_months: "12-24"
    },
    americas: %{
      market_size_usd: 67_000_000_000,
      growth_rate: 0.10,
      key_verticals: [:fortune_500, :government, :healthcare, :financial],
      decision_makers: [:ciso, :cro, :board_level],
      sales_cycle_months: "6-12"
    },
    mena: %{
      market_size_usd: 12_000_000_000,
      growth_rate: 0.18,
      key_verticals: [:government, :energy, :telecommunications],
      decision_makers: [:government_official, :enterprise_ceo],
      sales_cycle_months: "18-36"
    }
  },

  # Competitive intelligence
  competitors: %{
    bitsight: %{
      strengths: [:brand_recognition, :market_share],
      weaknesses: [:nis2_gap, :cultural_adaptation],
      market_share: 0.25
    },
    black_kite: %{
      strengths: [:technical_depth, :automation],
      weaknesses: [:geographic_coverage, :compliance_breadth],
      market_share: 0.15
    },
    security_scorecard: %{
      strengths: [:ease_of_use, :reporting],
      weaknesses: [:osint_sources, :regional_compliance],
      market_share: 0.20
    }
  }

config :prismatic, :partnerships,
  acquisition_framework_enabled: true,
  evaluation_engine: PrismaticGlobal.PartnershipsEvaluator,

  # ============================================================================

  # Partner evaluation criteria with weights
  # PERFORMANCE MONITORING AND ALERTING
  # ============================================================================

  evaluation_criteria: %{
    market_penetration_score: 0.40,
    technical_capability_score: 0.30,
    compliance_expertise_score: 0.20,
    cultural_alignment_score: 0.10
  },

  # Partnership integration phases
  integration_phases: %{
    phase_1: %{name: "Technical Validation", duration_weeks: 2},
    phase_2: %{name: "Legal Framework", duration_weeks: 4},
    phase_3: %{name: "Pilot Deployment", duration_weeks: 6},
    phase_4: %{name: "Full Integration", duration_weeks: 8},
    phase_5: %{name: "Joint Go-to-Market", duration_weeks: 4}
  },

  # Partner tier configuration
  partner_tiers: %{
    tier_1: %{
      revenue_sharing: 0.30,
      technical_support: :premium,
      marketing_support: :full,
      training_included: true
    },
    tier_2: %{
      revenue_sharing: 0.25,
      technical_support: :standard,
      marketing_support: :basic,
      training_included: true
    },
    government: %{
      revenue_sharing: 0.35,
      technical_support: :premium,
      security_clearance: :required,
      compliance_support: :specialized
    }
  }

config :prismatic, :regions,
  # European Union - GDPR/NIS2 native advantage
  europe: %{
    primary_region: "eu-west-1",
    secondary_region: "eu-central-1",
    data_residency: :strict,
    compliance_frameworks: [:gdpr, :nis2, :dora],
    languages: [:en, :de, :fr, :es, :it, :nl],
    cdn_endpoints: [
      "https://eu-cdn.prismatic-platform.com",
      "https://europe.prismatic.app"
    ],
    partnerships: [
      %{name: "Deloitte Consulting", tier: :tier_1, status: :target},
      %{name: "Accenture Europe", tier: :tier_1, status: :target},
      %{name: "Capgemini", tier: :tier_1, status: :target},
      %{name: "Atos", tier: :tier_2, status: :target}
    ]
  },

  # Asia-Pacific - Government and enterprise focus
  # ============================================================================
  # DATA SOVEREIGNTY AND PRIVACY
  # ============================================================================

  apac: %{
    primary_region: "ap-southeast-1",
    secondary_region: "ap-northeast-1",
    data_residency: :preferred,
    compliance_frameworks: [:pdpa, :pipeda, :privacy_act, :appi],
    languages: [:en, :zh, :ja, :ko, :hi],
    cdn_endpoints: [
      "https://apac-cdn.prismatic-platform.com",
      "https://asia.prismatic.app"
    ],
    partnerships: [
      %{name: "TCS Singapore", tier: :tier_1, status: :target},
      %{name: "Infosys Australia", tier: :tier_1, status: :target},
      %{name: "NTT Data Japan", tier: :tier_1, status: :target},
      %{name: "Samsung SDS Korea", tier: :tier_2, status: :target}
    ]
  },

  # Americas - Fortune 500 penetration
  americas: %{
    primary_region: "us-east-1",
    secondary_region: "us-west-2",
    south_america_region: "sa-east-1",
    data_residency: :flexible,
    compliance_frameworks: [:ccpa, :sox, :hipaa, :fedramp],
    languages: [:en, :es, :pt, :fr],
    cdn_endpoints: [
      "https://americas-cdn.prismatic-platform.com",
      "https://us.prismatic.app"
    ],
    partnerships: [
      %{name: "IBM Consulting", tier: :tier_1, status: :target},
      %{name: "McKinsey Digital", tier: :tier_1, status: :target},
      %{name: "PwC Consulting", tier: :tier_1, status: :target},
      %{name: "Booz Allen Hamilton", tier: :government, status: :target}
    ]
  },

  # Middle East & Africa - Strategic government and energy
  mena: %{
    primary_region: "me-south-1",
    secondary_region: "af-south-1",
    data_residency: :strict,
    compliance_frameworks: [:gdpr, :local_data_laws],
    languages: [:en, :ar, :fr],
    cdn_endpoints: [
      "https://mena-cdn.prismatic-platform.com",
      "https://mena.prismatic.app"
    ],
    partnerships: [
      %{name: "Emirates NBD Consulting", tier: :tier_1, status: :target},
      %{name: "Sasol Technology", tier: :tier_1, status: :target},
      %{name: "FirstRand Digital", tier: :tier_2, status: :target},
      %{name: "Etisalat Digital", tier: :tier_2, status: :target}
    ]
  }

# ============================================================================
# CRISIS MANAGEMENT AND BUSINESS CONTINUITY
# ============================================================================

# ============================================================================
# ENVIRONMENTAL CONFIGURATIONS BY DEPLOYMENT TARGET
# ============================================================================

# Production global expansion configuration
if Mix.env() == :prod do
  config :prismatic, :global_expansion,
    # Production deployment parameters
    deployment_mode: :production,
    safety_checks: :comprehensive,
    rollback_enabled: :automatic,
    monitoring_level: :maximum,

    # Production infrastructure
    infrastructure: %{
      load_balancers: :redundant,
      databases: :replicated,
      cdn: :enterprise,
      monitoring: :premium,
      security: :maximum
    },

    # Production SLAs
    sla: %{
      uptime: 0.999,
      response_time: "100ms",
      support_response: "15_minutes",
      escalation_time: "30_minutes"
    }
end

# Development/staging configuration
if Mix.env() in [:dev, :test] do
  config :prismatic, :global_expansion,
    # Development deployment parameters
    deployment_mode: :development,
    safety_checks: :basic,
    mock_partnerships: true,
    mock_compliance: true,

    # Development infrastructure
    infrastructure: %{
      load_balancers: :single,
      databases: :local,
      cdn: :development,
      monitoring: :basic,
      security: :development
    }
end

# ============================================================================
# INTEGRATION WITH EXISTING PLATFORM SERVICES
# ============================================================================

config :prismatic, :global_integration,
  # Platform service global deployment
  services: %{
    prismatic_perimeter: %{
      global_enabled: true,
      regional_compliance: :adaptive,
      data_residency: :compliant
    },
    prismatic_academy: %{
      global_enabled: true,
      localization: :full,
      cultural_adaptation: true
    },
    prismatic_api: %{
      global_enabled: true,
      regional_endpoints: true,
      load_balancing: :geographic
    },
    prismatic_osint_core: %{
      global_enabled: true,
      regional_sources: true,
      compliance_filtering: :automatic
    }
  }
