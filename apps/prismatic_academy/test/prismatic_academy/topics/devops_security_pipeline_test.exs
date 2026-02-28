defmodule PrismaticAcademy.Topics.DevOpsSecurityPipelineTest do
  @moduledoc """
  Test suite for DevOps Security Pipeline Integration topic module.

  Validates topic registration, content structure, multi-agent coordination,
  security framework integration, and blackboard pattern compliance.
  """

  use ExUnit.Case, async: true

  alias PrismaticAcademy.Topics.DevOpsSecurityPipeline

  describe "topic behavior compliance" do
    test "implements all required callbacks" do
      assert function_exported?(DevOpsSecurityPipeline, :get_config, 0)
      assert function_exported?(DevOpsSecurityPipeline, :get_content, 0)
      assert function_exported?(DevOpsSecurityPipeline, :get_exercises, 0)
      assert function_exported?(DevOpsSecurityPipeline, :get_interactive_components, 0)
      assert function_exported?(DevOpsSecurityPipeline, :get_assessments, 0)
    end

    test "config returns proper structure for advanced security topic" do
      config = DevOpsSecurityPipeline.get_config()

      assert config.slug == "devops-security-pipeline"
      assert config.title == "DevOps Security Pipeline Integration"
      assert config.category == :security
      assert config.difficulty == :advanced
      assert config.estimated_duration == 75
      assert config.lab_type == "blackboard"

      assert is_list(config.content_sections)
      assert length(config.content_sections) == 6
      assert "ci_cd_security_integration" in config.content_sections
      assert "container_security_scanning" in config.content_sections
      assert "incident_response_integration" in config.content_sections

      assert is_list(config.learning_objectives)
      assert length(config.learning_objectives) == 6

      assert is_map(config.interconnections)
      assert is_list(config.interconnections.labs)
      assert length(config.interconnections.labs) == 6
      assert is_list(config.interconnections.glossary)
      assert length(config.interconnections.glossary) == 8
    end

    test "config validates security-focused success criteria" do
      config = DevOpsSecurityPipeline.get_config()

      assert is_map(config.success_criteria)
      assert config.success_criteria["security_control_coverage"] == 90.0
      assert config.success_criteria["vulnerability_detection_rate"] == 95.0
      assert config.success_criteria["compliance_automation_score"] == 85.0
      assert config.success_criteria["incident_response_time"] == 300.0
      assert config.success_criteria["secret_management_security"] == 95.0
      assert config.success_criteria["pipeline_security_score"] == 88.0
    end
  end

  describe "content structure validation" do
    test "returns complete security-focused content sections" do
      content = DevOpsSecurityPipeline.get_content()

      assert is_map(content)
      assert map_size(content) == 6

      expected_sections = [
        "ci_cd_security_integration",
        "container_security_scanning",
        "infrastructure_security",
        "secret_management",
        "compliance_automation",
        "incident_response_integration"
      ]

      for section <- expected_sections do
        assert Map.has_key?(content, section)
        section_content = content[section]

        assert is_map(section_content)
        assert is_binary(section_content["title"])
        assert is_binary(section_content["content"])
        assert is_integer(section_content["duration_minutes"])
        assert is_list(section_content["key_concepts"])
        assert length(section_content["key_concepts"]) >= 4
      end
    end

    test "content sections have proper SECURE framework integration" do
      content = DevOpsSecurityPipeline.get_content()

      ci_cd_section = content["ci_cd_security_integration"]
      assert String.contains?(ci_cd_section["content"], "SECURE Framework")

      assert String.contains?(
               ci_cd_section["content"],
               "Scan, Evaluate, Configure, Understand, Remediate, Evolve"
             )

      key_concepts = ci_cd_section["key_concepts"]
      assert "SAST/DAST integration" in key_concepts
      assert "Security policy as code" in key_concepts
      assert "Vulnerability correlation" in key_concepts
    end

    test "validates advanced security topics coverage" do
      content = DevOpsSecurityPipeline.get_content()

      # Container security content
      container_content = content["container_security_scanning"]["content"]
      assert String.contains?(container_content, "Container-Native Security")
      assert String.contains?(container_content, "Image Security Scanning")
      assert String.contains?(container_content, "Runtime Security Monitoring")
      assert String.contains?(container_content, "Kubernetes Security")

      # Infrastructure security content
      iac_content = content["infrastructure_security"]["content"]
      assert String.contains?(iac_content, "Infrastructure as Code")
      assert String.contains?(iac_content, "Cloud Security Posture")
      assert String.contains?(iac_content, "Infrastructure Drift Detection")

      # Secret management content
      secret_content = content["secret_management"]["content"]
      assert String.contains?(secret_content, "Zero-Trust Secret Management")
      assert String.contains?(secret_content, "Automated Rotation")
      assert String.contains?(secret_content, "Hardware Security Module")
    end
  end

  describe "exercise structure validation for multi-agent coordination" do
    test "returns proper exercise definitions with blackboard integration" do
      exercises = DevOpsSecurityPipeline.get_exercises()

      assert is_list(exercises)
      assert length(exercises) == 4

      for exercise <- exercises do
        assert is_map(exercise)
        assert is_binary(exercise["id"])
        assert is_binary(exercise["title"])
        assert is_binary(exercise["description"])
        assert is_binary(exercise["type"])
        assert is_integer(exercise["estimated_duration"])
        assert is_atom(exercise["difficulty"])
        assert is_list(exercise["learning_objectives"])
        assert is_map(exercise["setup"])
        assert is_list(exercise["tasks"])
        assert is_map(exercise["success_criteria"])
      end
    end

    test "validates multi-agent coordination exercise" do
      exercises = DevOpsSecurityPipeline.get_exercises()

      coordination_exercise =
        Enum.find(exercises, &(&1["id"] == "container_security_orchestration"))

      assert coordination_exercise["type"] == "multi_agent_coordination"
      assert coordination_exercise["difficulty"] == :advanced

      setup = coordination_exercise["setup"]
      assert setup["blackboard_environment"] == "container_security_lab"
      assert is_list(setup["agents"])
      assert length(setup["agents"]) == 4

      agents = setup["agents"]
      assert "vulnerability_scanner_agent" in agents
      assert "malware_detection_agent" in agents
      assert "policy_enforcement_agent" in agents
      assert "incident_response_agent" in agents

      success_criteria = coordination_exercise["success_criteria"]
      assert success_criteria["agent_coordination_efficiency"] == 85.0
      assert success_criteria["vulnerability_correlation_accuracy"] == 90.0
      assert success_criteria["quarantine_response_time"] == 30.0
    end

    test "validates security tool integration" do
      exercises = DevOpsSecurityPipeline.get_exercises()

      pipeline_exercise = Enum.find(exercises, &(&1["id"] == "secure_pipeline_design"))

      setup = pipeline_exercise["setup"]
      assert setup["environment"] == "multi_agent_blackboard"

      tools = setup["tools"]
      assert "gitlab-ci" in tools
      assert "jenkins" in tools
      assert "github-actions" in tools

      security_tools = setup["security_tools"]
      assert "sonarqube" in security_tools
      assert "snyk" in security_tools
      assert "trivy" in security_tools
      assert "opa" in security_tools
    end

    test "validates incident response automation exercise" do
      exercises = DevOpsSecurityPipeline.get_exercises()

      incident_exercise = Enum.find(exercises, &(&1["id"] == "incident_response_automation"))

      assert incident_exercise["type"] == "workflow_automation"
      assert incident_exercise["estimated_duration"] == 35
      assert incident_exercise["difficulty"] == :advanced

      setup = incident_exercise["setup"]
      assert setup["siem_platform"] == "splunk_enterprise_security"
      assert setup["orchestration"] == "phantom_soar"

      monitoring = setup["monitoring"]
      assert "prometheus" in monitoring
      assert "grafana" in monitoring
      assert "elk_stack" in monitoring

      success_criteria = incident_exercise["success_criteria"]
      assert success_criteria["detection_accuracy"] == 90.0
      assert success_criteria["containment_response_time"] == 60.0
      assert success_criteria["automation_coverage"] == 80.0
    end
  end

  describe "interactive components validation for blackboard pattern" do
    test "returns proper component definitions with blackboard integration" do
      components = DevOpsSecurityPipeline.get_interactive_components()

      assert is_map(components)
      assert map_size(components) == 4

      expected_components = [
        "security_pipeline_dashboard",
        "threat_model_visualizer",
        "multi_agent_coordinator",
        "compliance_automation_console"
      ]

      for component_key <- expected_components do
        assert Map.has_key?(components, component_key)
        component = components[component_key]

        assert is_map(component)
        assert is_binary(component["type"])
        assert is_binary(component["component"])
        assert is_binary(component["description"])
        assert is_list(component["features"])
        assert is_map(component["integration"])
      end
    end

    test "validates multi-agent coordinator component" do
      components = DevOpsSecurityPipeline.get_interactive_components()

      coordinator = components["multi_agent_coordinator"]

      assert coordinator["type"] == "blackboard_component"
      assert coordinator["component"] == "MultiAgentSecurityCoordinator"

      features = coordinator["features"]
      assert "Agent task distribution" in features
      assert "Result correlation matrix" in features
      assert "Conflict resolution workflows" in features
      assert "Performance monitoring" in features

      integration = coordinator["integration"]
      assert integration["blackboard_pattern"] == true
      assert integration["agent_communication"] == "pubsub"
      assert integration["load_balancing"] == "intelligent"
    end

    test "validates security pipeline dashboard" do
      components = DevOpsSecurityPipeline.get_interactive_components()

      dashboard = components["security_pipeline_dashboard"]

      assert dashboard["type"] == "live_view_component"

      features = dashboard["features"]
      assert "Pipeline security stage visualization" in features
      assert "Vulnerability trend analysis" in features
      assert "Policy violation alerts" in features
      assert "Compliance status indicators" in features

      integration = dashboard["integration"]
      assert integration["pubsub_topic"] == "devops_security:pipeline_metrics"
      assert integration["update_frequency"] == "real_time"
      assert integration["alerting"] == "integrated"
    end
  end

  describe "assessment structure validation for security competency" do
    test "returns proper assessment definitions with security focus" do
      assessments = DevOpsSecurityPipeline.get_assessments()

      assert is_list(assessments)
      assert length(assessments) == 4

      for assessment <- assessments do
        assert is_map(assessment)
        assert is_binary(assessment["id"])
        assert is_binary(assessment["title"])
        assert is_binary(assessment["description"])
        assert is_binary(assessment["type"])
        assert is_integer(assessment["duration_minutes"])
        assert is_float(assessment["weight"])
        assert is_float(assessment["passing_score"])

        # Security assessments should have higher passing scores
        assert assessment["passing_score"] >= 75.0
        assert assessment["passing_score"] <= 85.0
      end
    end

    test "validates multi-agent coordination assessment" do
      assessments = DevOpsSecurityPipeline.get_assessments()

      coordination_assessment =
        Enum.find(assessments, &(&1["id"] == "multi_agent_coordination_mastery"))

      assert coordination_assessment["type"] == "simulation_based"
      assert coordination_assessment["scenario"] == "container_security_incident"
      assert coordination_assessment["passing_score"] == 75.0

      criteria = coordination_assessment["evaluation_criteria"]
      assert criteria["agent_coordination_efficiency"] == 25
      assert criteria["task_distribution_optimization"] == 20
      assert criteria["conflict_resolution_effectiveness"] == 25
      assert criteria["overall_security_outcome"] == 30

      # Criteria should sum to 100
      total_criteria = criteria |> Map.values() |> Enum.sum()
      assert total_criteria == 100
    end

    test "validates capstone project requirements" do
      assessments = DevOpsSecurityPipeline.get_assessments()

      capstone = Enum.find(assessments, &(&1["type"] == "capstone_project"))

      assert capstone["scope"] == "end_to_end_secure_pipeline"
      assert capstone["passing_score"] == 85.0

      requirements = capstone["requirements"]
      assert "Complete CI/CD security integration" in requirements
      assert "Multi-layer security validation" in requirements
      assert "Incident response automation" in requirements
      assert "Compliance reporting system" in requirements

      criteria = capstone["evaluation_criteria"]
      assert criteria["technical_implementation"] == 35
      assert criteria["security_control_effectiveness"] == 30
      assert criteria["automation_sophistication"] == 20
      assert criteria["documentation_quality"] == 15
    end
  end

  describe "security framework integration" do
    test "SECURE framework is properly integrated throughout content" do
      content = DevOpsSecurityPipeline.get_content()

      ci_cd_content = content["ci_cd_security_integration"]["content"]

      # Check for SECURE framework components
      assert String.contains?(ci_cd_content, "Scan:")
      assert String.contains?(ci_cd_content, "Evaluate:")
      assert String.contains?(ci_cd_content, "Configure:")
      assert String.contains?(ci_cd_content, "Understand")
      assert String.contains?(ci_cd_content, "Remediate")
      assert String.contains?(ci_cd_content, "Evolve")
    end

    test "security concepts are comprehensively covered" do
      content = DevOpsSecurityPipeline.get_content()

      # Container security concepts
      container_content = content["container_security_scanning"]["content"]
      assert String.contains?(container_content, "Layer-by-Layer Analysis")
      assert String.contains?(container_content, "Registry Security Controls")
      assert String.contains?(container_content, "Behavioral Analysis")
      assert String.contains?(container_content, "Pod Security Standards")

      # Secret management concepts
      secret_content = content["secret_management"]["content"]
      assert String.contains?(secret_content, "Secret Lifecycle Management")
      assert String.contains?(secret_content, "Automated Rotation")
      assert String.contains?(secret_content, "Zero-Downtime Rotation")
      assert String.contains?(secret_content, "Hardware Security Module")
    end

    test "compliance and governance automation is addressed" do
      content = DevOpsSecurityPipeline.get_content()

      compliance_content = content["compliance_automation"]["content"]

      assert String.contains?(compliance_content, "Continuous Compliance")
      assert String.contains?(compliance_content, "Policy as Code")
      assert String.contains?(compliance_content, "Open Policy Agent")
      assert String.contains?(compliance_content, "Evidence Collection")
      assert String.contains?(compliance_content, "Audit and Reporting")
    end
  end

  describe "interconnection specification for security ecosystem" do
    test "interconnections follow proper security learning path structure" do
      config = DevOpsSecurityPipeline.get_config()
      interconnections = config.interconnections

      assert is_list(interconnections.labs)
      assert length(interconnections.labs) == 6

      labs = interconnections.labs
      assert "security-pipeline-orchestration" in labs
      assert "multi-agent-vulnerability-scanning" in labs
      assert "compliance-automation-lab" in labs
      assert "incident-response-coordination" in labs

      assert is_list(interconnections.glossary)
      assert length(interconnections.glossary) == 8

      glossary_terms = interconnections.glossary
      assert "ci-cd-pipeline" in glossary_terms
      assert "security-automation" in glossary_terms
      assert "vulnerability-scanning" in glossary_terms
      assert "container-security" in glossary_terms
      assert "incident-response" in glossary_terms

      assert is_list(interconnections.related_topics)
      related_topics = interconnections.related_topics
      assert "ai-ml-security-defense" in related_topics
      assert "compliance-automation-framework" in related_topics
      assert "formal-methods-software-security" in related_topics
    end

    test "prerequisites are appropriate for advanced security topic" do
      config = DevOpsSecurityPipeline.get_config()
      prerequisites = config.interconnections.prerequisites

      assert is_list(prerequisites)
      assert length(prerequisites) == 2
      assert "basic-devops-fundamentals" in prerequisites
      assert "security-principles" in prerequisites
    end
  end

  describe "blackboard pattern compliance" do
    test "lab type is configured for blackboard pattern" do
      config = DevOpsSecurityPipeline.get_config()
      assert config.lab_type == "blackboard"
    end

    test "exercises are designed for multi-agent coordination" do
      exercises = DevOpsSecurityPipeline.get_exercises()

      multi_agent_exercises =
        Enum.filter(exercises, fn exercise ->
          setup = exercise["setup"]

          Map.has_key?(setup, "blackboard_environment") or
            Map.has_key?(setup, "agents") or
            exercise["type"] == "multi_agent_coordination" or
            (is_binary(setup["environment"]) and
               String.contains?(setup["environment"], "multi_agent"))
        end)

      assert length(multi_agent_exercises) >= 2
    end

    test "interactive components support blackboard communication" do
      components = DevOpsSecurityPipeline.get_interactive_components()

      blackboard_components =
        Enum.filter(components, fn {_key, component} ->
          component["type"] == "blackboard_component" or
            (component["integration"] && component["integration"]["blackboard_pattern"] == true)
        end)

      assert length(blackboard_components) >= 1
    end
  end
end
