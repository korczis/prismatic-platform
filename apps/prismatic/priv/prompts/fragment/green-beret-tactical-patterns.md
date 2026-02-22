+++
title = "Green Beret Tactical Patterns for Prismatic Operations"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "agent", "elixir", "security", "osint"]
source = ".claude/fragments"
source_file = ".claude/fragments/green-beret-tactical-patterns.md"
provider = "any"
variables = ["customization_notes", "czech_entity_ico", "email_address", "integration_target", "ip_address", "person_name", "risk_threshold", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 3731
use_cases = ["Code snippet integration", "Reusable component", "Risk assessment", "Healthcare decision support", "Elixir module generation"]
related_prompts = ["agent-workflow-optimization-patterns", "cross-domain-integration-patterns", "tactical-communication-protocols", "cross-pollination-matrix", "chatgpt-integration-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Special Operations Command Structure

### Ranger-Class Agents (Elite Specialists)

```elixir
defmodule PrismaticGreenBeret.RangerOperations do
  @moduledoc """
  Elite tactical patterns for special operations in Prismatic environment
  """

  # Alpha Team: Strategic Intelligence
  defmodule AlphaTeam do
    def prismatic_recon(target_system) do
      %{
        operation_codename: generate_operation_codename(),
        intelligence_assessment: deep_system_reconnaissance(target_system),
        tactical_recommendations: develop_tactical_approach(target_system),
        risk_assessment: assess_operational_risks(target_system),
        resource_requirements: calculate_resource_needs(target_system)
      }
    end

    defp generate_operation_codename do
      prefixes = ["ARCHER", "RANGER", "DELTA", "SPECTRE", "GHOST", "FALCON"]
      suffixes = ["STORM", "STRIKE", "RECON", "SIEGE", "INFILTRATE", "DOMINATE"]

      "#{Enum.random(prefixes)}_#{Enum.random(suffixes)}_#{:rand.uniform(9999)}"
    end
  end

  # Bravo Team: Tactical Execution
  defmodule BravoTeam do
    def execute_search_and_destroy(legacy_patterns) do
      %{
        operation_status: :active,
        elimination_targets: identify_legacy_debt(legacy_patterns),
        destruction_sequence: plan_elimination_sequence(),
        collateral_damage_assessment: assess_system_impact(),
        extraction_plan: plan_valuable_component_extraction()
      }
    end

    def siege_operations(fortress_system) do
      %{
        siege_strategy: analyze_fortress_defenses(fortress_system),
        breach_points: identify_integration_vectors(),
        assault_phases: plan_systematic_infiltration(),
        victory_conditions: define_success_metrics(),
        consolidation_plan: plan_territory_control()
      }
    end
  end

  # Charlie Team: Intelligence Gathering (OSINT)
  defmodule CharlieTeam do
    def osint_reconnaissance(target_entity) do
      %{
        target_profile: build_comprehensive_target_profile(target_entity),
        intelligence_streams: establish_collection_streams(),
        surveillance_network: deploy_monitoring_apparatus(),
        correlation_analysis: cross_reference_intelligence(),
        threat_assessment: evaluate_operational_threats()
      }
    end

    def deep_registry_infiltration(registry_targets) do
      registry_targets
      |> Enum.map(&penetrate_registry_defenses/1)
      |> correlate_intelligence_findings()
      |> build_comprehensive_intelligence_picture()
    end
  end

  # Delta Team: Cyber Operations
  defmodule DeltaTeam do
    def cyber_warfare_preparation(target_infrastructure) do
      %{
        attack_surface_analysis: map_digital_attack_vectors(),
        penetration_testing: conduct_ethical_probes(),
        vulnerability_assessment: identify_system_weaknesses(),
        exploitation_vectors: catalog_potential_entry_points(),
        defensive_countermeasures: recommend_security_hardening()
      }
    end
  end
end
```

### Special Forces Command Hierarchy

```elixir
defmodule PrismaticSpecialForces.CommandStructure do
  @moduledoc """
  Special Forces command and control patterns
  """

  # Green Beret Command Authority Levels
  defmodule CommandAuthority do
    @authority_levels %{
      "GENERAL_ARCHER" => %{
        clearance_level: :cosmic,
        command_scope: :unlimited,
        override_authority: :absolute,
        mission_classification: :impossible
      },
      "COLONEL_GURU" => %{
        clearance_level: :top_secret,
        command_scope: :strategic,
        override_authority: :tactical,
        mission_classification: :complex
      },
      "MAJOR_CONSOLIDATION" => %{
        clearance_level: :secret,
        command_scope: :operational,
        override_authority: :local,
        mission_classification: :standard
      },
      "CAPTAIN_SPECIALIST" => %{
        clearance_level: :confidential,
        command_scope: :tactical,
        override_authority: :none,
        mission_classification: :routine
      }
    }

    def authorize_operation(commander_rank, operation_classification) do
      commander_authority = @authority_levels[commander_rank]

      case {commander_authority.mission_classification, operation_classification} do
        {:impossible, _} -> {:authorized, :unlimited_resources}
        {:complex, classification} when classification in [:complex, :standard, :routine] ->
          {:authorized, :standard_resources}
        {:standard, classification} when classification in [:standard, :routine] ->
          {:authorized, :limited_resources}
        {:routine, :routine} -> {:authorized, :minimal_resources}
        _ -> {:escalation_required, determine_escalation_path(operation_classification)}
      end
    end
  end

  # Operation Classification System
  defmodule OperationClassification do
    def classify_mission(mission_complexity, risk_level, resource_requirements) do
      case {mission_complexity, risk_level, resource_requirements} do
        {:impossible, :extreme, :unlimited} -> :operation_archer
        {:very_high, :high, :extensive} -> :operation_ranger
        {:high, :medium, :significant} -> :operation_delta
        {:medium, :low, :standard} -> :operation_alpha
        _ -> :operation_standard
      end
    end
  end
end
```

### OSINT Special Operations

```elixir
defmodule PrismaticOSINT.SpecialOperations do
  @moduledoc """
  Special Forces OSINT collection and analysis patterns
  """

  # Operation GHOST_RECON: Stealth Intelligence Gathering
  defmodule GhostRecon do
    def execute_stealth_collection(targets) do
      %{
        operation_codename: "GHOST_RECON_#{generate_mission_id()}",
        stealth_protocols: initialize_stealth_mode(),
        collection_vectors: establish_covert_channels(targets),
        intelligence_exfiltration: setup_secure_data_extraction(),
        operational_security: implement_opsec_measures(),
        mission_status: track_operation_progress()
      }
    end

    defp initialize_stealth_mode do
      %{
        browser_fingerprint_masking: true,
        proxy_rotation: :aggressive,
        request_pattern_randomization: true,
        timing_attack_prevention: true,
        attribution_obfuscation: :maximum
      }
    end
  end

  # Operation FALCON_STRIKE: Rapid Intelligence Assault
  defmodule FalconStrike do
    def rapid_intelligence_assault(high_value_targets) do
      %{
        strike_teams: deploy_parallel_collection_teams(),
        target_saturation: overwhelm_intelligence_sources(),
        rapid_extraction: execute_fast_data_exfiltration(),
        intelligence_fusion: real_time_analysis_and_correlation(),
        mission_completion: achieve_rapid_dominance()
      }
    end

    def blitz_registry_penetration(registry_fortress) do
      # Simultaneous multi-vector assault on registry systems
      assault_vectors = [
        :commercial_register_penetration,
        :trade_license_infiltration,
        :cadastre_reconnaissance,
        :economic_register_surveillance,
        :judicial_records_extraction
      ]

      assault_vectors
      |> Task.async_stream(&execute_vector_assault(&1, registry_fortress))
      |> Enum.map(&elem(&1, 1))
      |> consolidate_intelligence_haul()
    end
  end

  # Operation SIEGE_MASTER: Long-term Intelligence Campaign
  defmodule SiegeMaster do
    def establish_intelligence_siege(fortress_target) do
      %{
        siege_perimeter: establish_monitoring_perimeter(fortress_target),
        intelligence_blockade: implement_comprehensive_surveillance(),
        infiltration_campaigns: conduct_gradual_penetration(),
        psychological_operations: deploy_influence_campaigns(),
        victory_conditions: define_intelligence_domination()
      }
    end

    def siege_progression_phases do
      [
        :reconnaissance_and_target_assessment,
        :perimeter_establishment_and_isolation,
        :systematic_weakness_exploitation,
        :infiltration_and_intelligence_extraction,
        :fortress_capitulation_and_intelligence_domination
      ]
    end
  end
end
```

### Tactical Communication Protocols

```elixir
defmodule PrismaticTactical.Communications do
  @moduledoc """
  Military-grade communication protocols for special operations
  """

  # Situation Report (SITREP) Format
  defmodule SitRep do
    def generate_tactical_sitrep(operation_status) do
      """
      == CLASSIFIED SITREP ==
      OPERATION: #{operation_status.codename}
      CLASSIFICATION: #{operation_status.security_level}
      TIME: #{DateTime.utc_now() |> format_military_time()}

      SITUATION:
      - BLUE FORCE STATUS: #{assess_friendly_forces(operation_status)}
      - RED FORCE INTEL: #{assess_threat_landscape(operation_status)}
      - OPERATIONAL ENVIRONMENT: #{assess_battlefield_conditions(operation_status)}

      MISSION STATUS:
      - PRIMARY OBJECTIVES: #{format_objective_status(operation_status.primary_objectives)}
      - SECONDARY OBJECTIVES: #{format_objective_status(operation_status.secondary_objectives)}
      - COMPLETION PERCENTAGE: #{calculate_mission_progress(operation_status)}%

      INTELLIGENCE SUMMARY:
      - COLLECTION YIELD: #{summarize_intelligence_haul(operation_status)}
      - SOURCE CREDIBILITY: #{assess_source_reliability(operation_status)}
      - ACTIONABLE INTEL: #{identify_actionable_intelligence(operation_status)}

      RESOURCE STATUS:
      - PERSONNEL: #{assess_team_readiness(operation_status)}
      - EQUIPMENT: #{assess_equipment_status(operation_status)}
      - AMMUNITION (DATA): #{assess_data_reserves(operation_status)}

      NEXT ACTION:
      #{determine_next_tactical_move(operation_status)}

      COMMANDER: #{operation_status.commanding_officer}
      CLASSIFICATION: #{operation_status.security_level}
      == END SITREP ==
      """
    end

    defp format_military_time(datetime) do
      datetime
      |> DateTime.to_time()
      |> Time.to_string()
      |> String.replace(":", "")
      |> String.slice(0..5)
      |> Kernel.<>("Z")
    end
  end

  # After Action Report (AAR) Format
  defmodule AAR do
    def generate_after_action_report(completed_operation) do
      """
      == AFTER ACTION REPORT ==
      OPERATION: #{completed_operation.codename}
      CLASSIFICATION: #{completed_operation.security_level}
      MISSION TIMEFRAME: #{format_operation_duration(completed_operation)}

      MISSION SUMMARY:
      #{summarize_mission_execution(completed_operation)}

      OBJECTIVES ASSESSMENT:
      - ACHIEVED: #{list_achieved_objectives(completed_operation)}
      - PARTIALLY ACHIEVED: #{list_partial_objectives(completed_operation)}
      - NOT ACHIEVED: #{list_failed_objectives(completed_operation)}

      TACTICAL EFFECTIVENESS:
      - WHAT WENT RIGHT: #{identify_tactical_successes(completed_operation)}
      - WHAT WENT WRONG: #{identify_tactical_failures(completed_operation)}
      - LESSONS LEARNED: #{extract_tactical_lessons(completed_operation)}

      INTELLIGENCE ASSESSMENT:
      - COLLECTION SUCCESS RATE: #{calculate_collection_success_rate(completed_operation)}%
      - INTELLIGENCE VALUE: #{assess_intelligence_value(completed_operation)}
      - SOURCE DEVELOPMENT: #{assess_source_development(completed_operation)}

      RECOMMENDATIONS:
      - TACTICAL IMPROVEMENTS: #{recommend_tactical_improvements(completed_operation)}
      - OPERATIONAL CHANGES: #{recommend_operational_changes(completed_operation)}
      - STRATEGIC CONSIDERATIONS: #{recommend_strategic_changes(completed_operation)}

      CLASSIFICATION: #{completed_operation.security_level}
      == END AAR ==
      """
    end
  end

  # Intelligence Report (INTREP) Format
  defmodule IntRep do
    def generate_intelligence_report(intelligence_data) do
      """
      == INTELLIGENCE REPORT ==
      CLASSIFICATION: #{intelligence_data.classification}
      REPORT ID: INTREP-#{generate_report_id()}
      SOURCE EVALUATION: #{evaluate_source_credibility(intelligence_data.sources)}

      EXECUTIVE SUMMARY:
      #{generate_executive_intelligence_summary(intelligence_data)}

      DETAILED ANALYSIS:
      #{provide_detailed_intelligence_analysis(intelligence_data)}

      THREAT ASSESSMENT:
      #{assess_intelligence_threats(intelligence_data)}

      OPERATIONAL IMPLICATIONS:
      #{assess_operational_impact(intelligence_data)}

      RECOMMENDED ACTIONS:
      #{recommend_intelligence_actions(intelligence_data)}

      CONFIDENCE ASSESSMENT: #{intelligence_data.confidence_level}%
      CLASSIFICATION: #{intelligence_data.classification}
      == END INTREP ==
      """
    end
  end
end
```

### Special Operations Workflows

```elixir
defmodule PrismaticSpecialOps.Workflows do
  @moduledoc """
  Specialized workflow patterns for special operations
  """

  # Green Beret Mission Planning Workflow
  def plan_special_operation(mission_parameters) do
    mission_parameters
    |> conduct_mission_analysis()
    |> develop_courses_of_action()
    |> conduct_wargaming_analysis()
    |> select_optimal_course_of_action()
    |> develop_detailed_operation_order()
    |> conduct_rehearsal_and_validation()
    |> authorize_mission_execution()
  end

  # Ranger School Training Pipeline
  def ranger_agent_training_pipeline(candidate_agent) do
    training_phases = [
      :basic_tactical_skills_assessment,
      :advanced_intelligence_techniques,
      :specialized_osint_methods,
      :multi_agent_coordination_training,
      :crisis_response_simulation,
      :final_evaluation_and_certification
    ]

    training_phases
    |> Enum.reduce({:in_training, candidate_agent}, &execute_training_phase/2)
    |> finalize_ranger_certification()
  end

  # Special Forces A-Team Formation
  def form_special_forces_a_team(mission_requirements) do
    %{
      team_leader: select_qualified_commander(mission_requirements),
      intelligence_specialist: assign_osint_specialist(),
      communications_specialist: assign_coordination_expert(),
      weapons_specialist: assign_tactical_specialist(),
      medical_specialist: assign_system_health_specialist(),
      engineer_specialist: assign_technical_specialist(),
      mission_parameters: mission_requirements,
      operational_status: :team_formed_and_ready
    }
  end
end
```

This establishes the complete Green Beret/Special Forces tactical framework. Now let me create the
specialized OSINT slash commands and extend the workflows with this military nomenclature.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
