+++
title = "Tactical Communication Protocols - Prismatic Platform"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir", "security"]
source = ".claude/fragments"
source_file = ".claude/fragments/tactical-communication-protocols.md"
provider = "any"
variables = ["company_name", "customization_notes", "integration_target", "ip_address", "person_name", "risk_threshold", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 4342
use_cases = ["Code snippet integration", "Reusable component", "Risk assessment", "Healthcare decision support", "Elixir module generation"]
related_prompts = ["archer-communication-protocols", "cross-domain-communication-protocols", "green-beret-tactical-patterns", "development-coordination-patterns", "chatgpt-integration-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Military-Grade Communication Standards

### Command Structure Communication Hierarchy

```elixir
defmodule PrismaticTactical.CommunicationProtocols do
  @moduledoc """
  Military-grade communication protocols for tactical operations in the Prismatic Platform ecosystem
  """

  # Command Authority Communication Levels
  defmodule CommandCommunication do
    @communication_hierarchy %{
      "SUPREME_COMMANDER" => %{
        authority_level: :supreme,
        communication_scope: :platform_wide,
        override_capability: :absolute,
        classification_clearance: :cosmic
      },
      "STRATEGIC_COMMAND" => %{
        authority_level: :strategic,
        communication_scope: :strategic_operations,
        override_capability: :strategic,
        classification_clearance: :top_secret
      },
      "TACTICAL_COMMAND" => %{
        authority_level: :tactical,
        communication_scope: :tactical_operations,
        override_capability: :tactical,
        classification_clearance: :secret
      },
      "SQUAD_LEADER" => %{
        authority_level: :operational,
        communication_scope: :squad_operations,
        override_capability: :local,
        classification_clearance: :confidential
      },
      "SPECIALIST" => %{
        authority_level: :specialist,
        communication_scope: :specialized_operations,
        override_capability: :none,
        classification_clearance: :restricted
      }
    }

    def authorize_communication(sender_rank, recipient_rank, classification) do
      sender_authority = @communication_hierarchy[sender_rank]
      recipient_authority = @communication_hierarchy[recipient_rank]

      case validate_communication_authority(sender_authority, recipient_authority, classification) do
        {:authorized, priority} -> {:authorized, priority}
        {:escalation_required, reason} -> {:escalation_required, reason}
        {:denied, reason} -> {:denied, reason}
      end
    end
  end
end
```

### Situation Report (SITREP) Protocol

```elixir
defmodule PrismaticTactical.SitRepProtocol do
  @moduledoc """
  Standardized Situation Report format for tactical operations
  """

  defstruct [
    :operation_codename,
    :classification_level,
    :report_timestamp,
    :reporting_unit,
    :commanding_officer,
    :situation_assessment,
    :mission_status,
    :intelligence_summary,
    :resource_status,
    :next_action_plan,
    :priority_level
  ]

  def generate_tactical_sitrep(operation_status) do
    """
    == CLASSIFIED SITREP - PRISMATIC PLATFORM ==
    OPERATION: #{operation_status.codename}
    CLASSIFICATION: #{operation_status.security_level}
    DTG: #{format_military_timestamp(DateTime.utc_now())}
    REPORTING UNIT: #{operation_status.reporting_unit}

    SITUATION:
    - FRIENDLY FORCES: #{assess_friendly_force_status(operation_status)}
    - THREAT ASSESSMENT: #{assess_threat_landscape(operation_status)}
    - OPERATIONAL ENVIRONMENT: #{assess_operational_conditions(operation_status)}

    MISSION STATUS:
    - PRIMARY OBJECTIVES: #{format_objective_status(operation_status.primary_objectives)}
    - SECONDARY OBJECTIVES: #{format_objective_status(operation_status.secondary_objectives)}
    - MISSION PROGRESS: #{calculate_mission_progress(operation_status)}%

    INTELLIGENCE SUMMARY:
    - COLLECTION RESULTS: #{summarize_intelligence_collection(operation_status)}
    - SOURCE RELIABILITY: #{assess_source_credibility(operation_status)}
    - ACTIONABLE INTELLIGENCE: #{identify_actionable_intel(operation_status)}
    - THREAT INDICATORS: #{assess_threat_indicators(operation_status)}

    RESOURCE STATUS:
    - PERSONNEL: #{assess_personnel_readiness(operation_status)}
    - EQUIPMENT: #{assess_equipment_status(operation_status)}
    - TECHNICAL ASSETS: #{assess_technical_capabilities(operation_status)}
    - OPERATIONAL CAPACITY: #{assess_operational_capacity(operation_status)}

    NEXT ACTION:
    #{determine_next_tactical_action(operation_status)}

    COMMANDER: #{operation_status.commanding_officer}
    CLASSIFICATION: #{operation_status.security_level}
    == END SITREP ==
    """
  end

  defp format_military_timestamp(datetime) do
    datetime
    |> DateTime.to_string()
    |> String.replace(~r/[-:T]/, "")
    |> String.slice(0..13)
    |> Kernel.<>("Z")
  end

  defp assess_friendly_force_status(operation_status) do
    case operation_status.friendly_forces do
      %{readiness: readiness, capability: capability} when readiness >= 0.9 and capability >= 0.9 ->
        "FULLY OPERATIONAL - All tactical units at maximum readiness"
      %{readiness: readiness, capability: capability} when readiness >= 0.7 and capability >= 0.7 ->
        "OPERATIONAL - Tactical units ready for deployment"
      %{readiness: readiness, capability: capability} when readiness >= 0.5 and capability >= 0.5 ->
        "LIMITED OPERATIONAL - Reduced tactical capability"
      _ ->
        "DEGRADED - Immediate tactical support required"
    end
  end
end
```

### After Action Report (AAR) Protocol

```elixir
defmodule PrismaticTactical.AARProtocol do
  @moduledoc """
  Comprehensive After Action Report protocol for mission analysis
  """

  defstruct [
    :operation_codename,
    :classification_level,
    :mission_timeframe,
    :participating_units,
    :mission_objectives,
    :execution_summary,
    :tactical_effectiveness,
    :intelligence_assessment,
    :lessons_learned,
    :recommendations,
    :commendations
  ]

  def generate_comprehensive_aar(completed_operation) do
    """
    == AFTER ACTION REPORT - PRISMATIC PLATFORM ==
    OPERATION: #{completed_operation.codename}
    CLASSIFICATION: #{completed_operation.security_level}
    MISSION TIMEFRAME: #{format_operation_duration(completed_operation)}
    PARTICIPATING UNITS: #{format_participating_units(completed_operation)}

    MISSION SUMMARY:
    #{generate_mission_executive_summary(completed_operation)}

    OBJECTIVES ASSESSMENT:
    - ACHIEVED: #{format_achieved_objectives(completed_operation)}
    - PARTIALLY ACHIEVED: #{format_partial_objectives(completed_operation)}
    - NOT ACHIEVED: #{format_failed_objectives(completed_operation)}
    - OVERALL SUCCESS RATE: #{calculate_success_rate(completed_operation)}%

    TACTICAL EFFECTIVENESS ANALYSIS:
    - COMMAND AND CONTROL: #{assess_command_effectiveness(completed_operation)}
    - UNIT COORDINATION: #{assess_unit_coordination(completed_operation)}
    - TACTICAL EXECUTION: #{assess_tactical_execution(completed_operation)}
    - ADAPTIVE CAPABILITY: #{assess_adaptive_capability(completed_operation)}

    INTELLIGENCE ASSESSMENT:
    - COLLECTION SUCCESS: #{assess_intelligence_collection(completed_operation)}
    - ANALYSIS ACCURACY: #{assess_analysis_accuracy(completed_operation)}
    - ACTIONABLE INTELLIGENCE: #{assess_actionable_intelligence(completed_operation)}
    - INTELLIGENCE GAPS: #{identify_intelligence_gaps(completed_operation)}

    TACTICAL LESSONS LEARNED:
    #{extract_tactical_lessons(completed_operation)}

    OPERATIONAL RECOMMENDATIONS:
    - TACTICAL IMPROVEMENTS: #{recommend_tactical_improvements(completed_operation)}
    - TRAINING REQUIREMENTS: #{identify_training_requirements(completed_operation)}
    - EQUIPMENT ENHANCEMENTS: #{recommend_equipment_enhancements(completed_operation)}
    - PROCEDURAL UPDATES: #{recommend_procedural_updates(completed_operation)}

    COMMENDATIONS:
    #{generate_unit_commendations(completed_operation)}

    CLASSIFICATION: #{completed_operation.security_level}
    == END AAR ==
    """
  end

  defp extract_tactical_lessons(completed_operation) do
    [
      "WHAT WENT WELL:",
      format_tactical_successes(completed_operation),
      "",
      "AREAS FOR IMPROVEMENT:",
      format_improvement_areas(completed_operation),
      "",
      "TACTICAL INNOVATIONS:",
      format_tactical_innovations(completed_operation)
    ]
    |> Enum.join("\n")
  end
end
```

### Intelligence Report (INTREP) Protocol

```elixir
defmodule PrismaticTactical.INTREPProtocol do
  @moduledoc """
  Standardized Intelligence Report format for tactical intelligence
  """

  defstruct [
    :report_id,
    :classification_level,
    :intelligence_source,
    :collection_method,
    :target_assessment,
    :threat_analysis,
    :operational_implications,
    :confidence_level,
    :dissemination_control,
    :follow_up_requirements
  ]

  def generate_intelligence_report(intelligence_data) do
    """
    == INTELLIGENCE REPORT - PRISMATIC PLATFORM ==
    CLASSIFICATION: #{intelligence_data.classification}
    REPORT ID: INTREP-#{generate_report_id()}
    DTG: #{format_military_timestamp(DateTime.utc_now())}
    SOURCE EVALUATION: #{evaluate_source_credibility(intelligence_data.sources)}

    EXECUTIVE SUMMARY:
    #{generate_intelligence_executive_summary(intelligence_data)}

    TARGET ASSESSMENT:
    - TARGET IDENTIFICATION: #{intelligence_data.target.identification}
    - TARGET CLASSIFICATION: #{intelligence_data.target.classification}
    - TARGET CAPABILITIES: #{assess_target_capabilities(intelligence_data.target)}
    - TARGET VULNERABILITIES: #{assess_target_vulnerabilities(intelligence_data.target)}

    THREAT ANALYSIS:
    - THREAT LEVEL: #{assess_threat_level(intelligence_data)}
    - THREAT INDICATORS: #{identify_threat_indicators(intelligence_data)}
    - ATTACK VECTORS: #{assess_attack_vectors(intelligence_data)}
    - MITIGATION REQUIREMENTS: #{recommend_threat_mitigation(intelligence_data)}

    OPERATIONAL IMPLICATIONS:
    - TACTICAL IMPLICATIONS: #{assess_tactical_implications(intelligence_data)}
    - STRATEGIC IMPLICATIONS: #{assess_strategic_implications(intelligence_data)}
    - DEFENSIVE REQUIREMENTS: #{assess_defensive_requirements(intelligence_data)}
    - OFFENSIVE OPPORTUNITIES: #{assess_offensive_opportunities(intelligence_data)}

    COLLECTION ASSESSMENT:
    - COLLECTION METHOD: #{intelligence_data.collection_method}
    - SOURCE RELIABILITY: #{assess_source_reliability(intelligence_data)}
    - INFORMATION CREDIBILITY: #{assess_information_credibility(intelligence_data)}
    - COLLECTION GAPS: #{identify_collection_gaps(intelligence_data)}

    ANALYTICAL CONFIDENCE:
    - OVERALL CONFIDENCE: #{intelligence_data.confidence_level}%
    - KEY JUDGMENTS: #{format_key_analytical_judgments(intelligence_data)}
    - ALTERNATIVE ANALYSIS: #{provide_alternative_analysis(intelligence_data)}
    - INDICATORS AND WARNINGS: #{identify_indicators_and_warnings(intelligence_data)}

    RECOMMENDED ACTIONS:
    #{recommend_intelligence_actions(intelligence_data)}

    FOLLOW-UP REQUIREMENTS:
    #{identify_follow_up_requirements(intelligence_data)}

    DISSEMINATION: #{intelligence_data.dissemination_control}
    CLASSIFICATION: #{intelligence_data.classification}
    == END INTREP ==
    """
  end

  defp generate_report_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random_suffix = :rand.uniform(9999) |> Integer.to_string() |> String.pad_leading(4, "0")
    "#{timestamp}-#{random_suffix}"
  end
end
```

### Operational Order (OPORD) Protocol

```elixir
defmodule PrismaticTactical.OPORDProtocol do
  @moduledoc """
  Operational Order format for tactical mission planning
  """

  defstruct [
    :operation_codename,
    :classification_level,
    :issuing_authority,
    :situation_assessment,
    :mission_statement,
    :execution_concept,
    :administrative_logistics,
    :command_and_signal,
    :risk_assessment,
    :contingency_plans
  ]

  def generate_operational_order(mission_parameters) do
    """
    == OPERATIONAL ORDER - PRISMATIC PLATFORM ==
    OPERATION: #{mission_parameters.codename}
    CLASSIFICATION: #{mission_parameters.classification}
    ISSUING AUTHORITY: #{mission_parameters.issuing_authority}
    DTG: #{format_military_timestamp(DateTime.utc_now())}

    1. SITUATION:
    a. Enemy Forces: #{assess_threat_forces(mission_parameters)}
    b. Friendly Forces: #{assess_friendly_forces(mission_parameters)}
    c. Environmental Factors: #{assess_environmental_factors(mission_parameters)}
    d. Intelligence Estimate: #{provide_intelligence_estimate(mission_parameters)}

    2. MISSION:
    #{format_mission_statement(mission_parameters)}

    3. EXECUTION:
    a. Concept of Operations: #{format_concept_of_operations(mission_parameters)}
    b. Tasks to Subordinate Units:
    #{format_subordinate_unit_tasks(mission_parameters)}
    c. Coordinating Instructions:
    #{format_coordinating_instructions(mission_parameters)}

    4. ADMINISTRATIVE AND LOGISTICS:
    a. Personnel: #{format_personnel_requirements(mission_parameters)}
    b. Equipment: #{format_equipment_requirements(mission_parameters)}
    c. Support Requirements: #{format_support_requirements(mission_parameters)}
    d. Medical Support: #{format_medical_support(mission_parameters)}

    5. COMMAND AND SIGNAL:
    a. Command Relationships: #{format_command_relationships(mission_parameters)}
    b. Communication Plan: #{format_communication_plan(mission_parameters)}
    c. Reporting Requirements: #{format_reporting_requirements(mission_parameters)}
    d. Emergency Procedures: #{format_emergency_procedures(mission_parameters)}

    RISK ASSESSMENT:
    #{provide_comprehensive_risk_assessment(mission_parameters)}

    CONTINGENCY PLANS:
    #{format_contingency_plans(mission_parameters)}

    COMMANDER: #{mission_parameters.commanding_officer}
    CLASSIFICATION: #{mission_parameters.classification}
    == END OPORD ==
    """
  end
end
```

### Emergency Communication Protocols

```elixir
defmodule PrismaticTactical.EmergencyCommunication do
  @moduledoc """
  Emergency communication protocols for crisis situations
  """

  # Emergency Priority Levels
  @emergency_priorities %{
    "FLASH" => %{
      response_time: "IMMEDIATE",
      authority_override: true,
      escalation_automatic: true,
      priority_level: 1
    },
    "IMMEDIATE" => %{
      response_time: "2_MINUTES",
      authority_override: false,
      escalation_automatic: true,
      priority_level: 2
    },
    "PRIORITY" => %{
      response_time: "15_MINUTES",
      authority_override: false,
      escalation_automatic: false,
      priority_level: 3
    },
    "ROUTINE" => %{
      response_time: "2_HOURS",
      authority_override: false,
      escalation_automatic: false,
      priority_level: 4
    }
  }

  def generate_emergency_message(emergency_data) do
    """
    == EMERGENCY COMMUNICATION - PRISMATIC PLATFORM ==
    PRIORITY: #{emergency_data.priority}
    CLASSIFICATION: #{emergency_data.classification}
    DTG: #{format_military_timestamp(DateTime.utc_now())}
    FROM: #{emergency_data.originator}
    TO: #{emergency_data.recipients}

    EMERGENCY TYPE: #{emergency_data.emergency_type}
    SEVERITY LEVEL: #{emergency_data.severity}

    SITUATION:
    #{emergency_data.situation_description}

    IMMEDIATE ACTIONS REQUIRED:
    #{format_immediate_actions(emergency_data)}

    RESOURCES NEEDED:
    #{format_resource_requirements(emergency_data)}

    CONTACT INFO:
    #{format_emergency_contact_info(emergency_data)}

    CLASSIFICATION: #{emergency_data.classification}
    == END EMERGENCY COMMUNICATION ==
    """
  end

  def initiate_emergency_cascade(emergency_data) do
    priority_config = @emergency_priorities[emergency_data.priority]

    case priority_config.priority_level do
      1 -> initiate_flash_emergency_cascade(emergency_data)
      2 -> initiate_immediate_emergency_cascade(emergency_data)
      3 -> initiate_priority_emergency_cascade(emergency_data)
      4 -> initiate_routine_emergency_cascade(emergency_data)
    end
  end
end
```

### Tactical Radio Protocol

```elixir
defmodule PrismaticTactical.RadioProtocol do
  @moduledoc """
  Tactical radio communication protocol for secure tactical communications
  """

  # Standard Tactical Call Signs
  @tactical_callsigns %{
    "SUPREME_COMMANDER" => "OVERLORD",
    "STRATEGIC_COMMAND" => "APOLLO",
    "TACTICAL_COMMAND" => "TITAN",
    "ARCHER_SUPREME" => "ARCHER",
    "HIT_AND_RUN_SPECIALIST" => "LIGHTNING",
    "SEARCH_AND_DESTROY_COMMANDO" => "DESTROYER",
    "ALPHA_SQUAD" => "ALPHA",
    "BRAVO_SQUAD" => "BRAVO",
    "CHARLIE_SQUAD" => "CHARLIE",
    "DELTA_SQUAD" => "DELTA"
  }

  def format_tactical_transmission(transmission_data) do
    """
    #{@tactical_callsigns[transmission_data.sender]} TO #{@tactical_callsigns[transmission_data.recipient]}, OVER.

    #{transmission_data.message_content}

    #{@tactical_callsigns[transmission_data.sender]} OUT.
    """
  end

  def standard_tactical_acknowledgment(acknowledging_unit) do
    "#{@tactical_callsigns[acknowledging_unit]} WILCO. OUT."
  end
end
```

This establishes the complete tactical communication framework with military-grade protocols for
secure, standardized communication across all levels of the Prismatic Platform tactical
organization.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
