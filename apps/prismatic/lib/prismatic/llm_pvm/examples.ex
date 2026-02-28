defmodule Prismatic.LlmPvm.Examples do
  @moduledoc """
  Curated examples for the LLM-PVM REPL interface.

  Provides a collection of well-documented PVM workflows that demonstrate
  different capabilities and serve as learning materials.
  """

  @type example :: %{
          id: String.t(),
          name: String.t(),
          description: String.t(),
          category: String.t(),
          difficulty: String.t(),
          code: String.t(),
          expected_tokens_original: integer(),
          expected_tokens_compressed: integer(),
          expected_savings_percentage: float(),
          tags: [String.t()],
          learning_objectives: [String.t()]
        }

  @doc """
  Get all available examples.
  """
  @spec get_all_examples() :: [example()]
  def get_all_examples do
    [
      basic_hygiene_check(),
      emergency_response(),
      full_feature_workflow(),
      advanced_monitoring(),
      security_audit(),
      integration_pipeline(),
      data_validation(),
      deployment_workflow()
    ]
  end

  @doc """
  Get examples by category.
  """
  @spec get_examples_by_category(String.t()) :: [example()]
  def get_examples_by_category(category) do
    get_all_examples()
    |> Enum.filter(&(&1.category == category))
  end

  @doc """
  Get examples by difficulty level.
  """
  @spec get_examples_by_difficulty(String.t()) :: [example()]
  def get_examples_by_difficulty(difficulty)
      when difficulty in ["beginner", "intermediate", "advanced"] do
    get_all_examples()
    |> Enum.filter(&(&1.difficulty == difficulty))
  end

  @doc """
  Get example by ID.
  """
  @spec get_example(String.t()) :: example() | nil
  def get_example(id) do
    get_all_examples()
    |> Enum.find(&(&1.id == id))
  end

  @doc """
  Search examples by tags or content.
  """
  @spec search_examples(String.t()) :: [example()]
  def search_examples(query) when is_binary(query) do
    normalized_query = String.downcase(String.trim(query))

    if String.length(normalized_query) < 2 do
      []
    else
      get_all_examples()
      |> Enum.filter(fn example ->
        String.contains?(String.downcase(example.name), normalized_query) or
          String.contains?(String.downcase(example.description), normalized_query) or
          Enum.any?(example.tags, &String.contains?(String.downcase(&1), normalized_query))
      end)
    end
  end

  @doc """
  Get available categories.
  """
  @spec get_categories() :: [String.t()]
  def get_categories do
    ["workflow", "monitoring", "security", "integration", "validation", "deployment"]
  end

  # Example Definitions

  defp basic_hygiene_check do
    %{
      id: "basic-hygiene-check",
      name: "Basic Hygiene Check",
      description: "Simple code quality verification workflow with compile and validate steps",
      category: "workflow",
      difficulty: "beginner",
      code: """
      HYGIENE_CHECK → COMPILE → VALIDATE → REPORT
      """,
      expected_tokens_original: 45,
      expected_tokens_compressed: 156,
      expected_savings_percentage: 71.2,
      tags: ["code-quality", "validation", "basic"],
      learning_objectives: [
        "Understand basic PVM syntax",
        "Learn macro chaining with →",
        "See token compression in action",
        "Explore workflow composition"
      ]
    }
  end

  defp emergency_response do
    %{
      id: "emergency-response",
      name: "Emergency Response",
      description: "Critical incident response workflow with team coordination and monitoring",
      category: "monitoring",
      difficulty: "intermediate",
      code: """
      EMERGENCY_DETECTED → ALERT_TEAM → ASSESS_SCOPE →
      COORDINATE_RESPONSE → MONITOR_PROGRESS → CLOSE_INCIDENT
      """,
      expected_tokens_original: 67,
      expected_tokens_compressed: 234,
      expected_savings_percentage: 65.3,
      tags: ["emergency", "monitoring", "coordination", "incident"],
      learning_objectives: [
        "Multi-step workflow orchestration",
        "Emergency response patterns",
        "Team coordination macros",
        "Progress monitoring techniques"
      ]
    }
  end

  defp full_feature_workflow do
    %{
      id: "full-feature-workflow",
      name: "Full Feature Development",
      description: "Complete feature implementation lifecycle from request to deployment",
      category: "workflow",
      difficulty: "advanced",
      code: """
      FEATURE_REQUEST → ANALYZE_REQUIREMENTS → DESIGN_SOLUTION →
      IMPLEMENT → TEST → REVIEW → DEPLOY → MONITOR
      """,
      expected_tokens_original: 89,
      expected_tokens_compressed: 312,
      expected_savings_percentage: 71.8,
      tags: ["development", "lifecycle", "testing", "deployment"],
      learning_objectives: [
        "Complete development lifecycle",
        "Requirements analysis patterns",
        "Testing and review integration",
        "Deployment and monitoring"
      ]
    }
  end

  defp advanced_monitoring do
    %{
      id: "advanced-monitoring",
      name: "Advanced System Monitoring",
      description: "Comprehensive monitoring setup with alerting and automated responses",
      category: "monitoring",
      difficulty: "advanced",
      code: """
      SETUP_MONITORING → CONFIGURE_ALERTS → DEFINE_THRESHOLDS →
      IF ALERT_TRIGGERED THEN
        ASSESS_SEVERITY → NOTIFY_TEAM → INVESTIGATE →
        IF CRITICAL THEN EMERGENCY_RESPONSE
        ELSE STANDARD_RESPONSE
      ELSE
        CONTINUE_MONITORING
      """,
      expected_tokens_original: 156,
      expected_tokens_compressed: 445,
      expected_savings_percentage: 64.9,
      tags: ["monitoring", "alerts", "automation", "conditional"],
      learning_objectives: [
        "Conditional logic in PVM",
        "Nested workflows",
        "Alert management patterns",
        "Automated response systems"
      ]
    }
  end

  defp security_audit do
    %{
      id: "security-audit",
      name: "Security Audit Pipeline",
      description: "Comprehensive security audit with vulnerability scanning and reporting",
      category: "security",
      difficulty: "intermediate",
      code: """
      SECURITY_SCAN → VULNERABILITY_ASSESSMENT → COMPLIANCE_CHECK →
      GENERATE_REPORT → NOTIFY_SECURITY_TEAM →
      IF CRITICAL_VULNERABILITIES THEN
        IMMEDIATE_REMEDIATION → VERIFY_FIX
      ELSE
        SCHEDULE_REMEDIATION
      """,
      expected_tokens_original: 123,
      expected_tokens_compressed: 378,
      expected_savings_percentage: 67.5,
      tags: ["security", "audit", "compliance", "vulnerability"],
      learning_objectives: [
        "Security workflow patterns",
        "Compliance checking",
        "Risk-based decision making",
        "Remediation strategies"
      ]
    }
  end

  defp integration_pipeline do
    %{
      id: "integration-pipeline",
      name: "CI/CD Integration Pipeline",
      description: "Complete continuous integration and deployment pipeline",
      category: "integration",
      difficulty: "advanced",
      code: """
      CODE_COMMIT → BUILD → UNIT_TESTS → INTEGRATION_TESTS →
      SECURITY_SCAN → QUALITY_GATES →
      IF ALL_CHECKS_PASS THEN
        DEPLOY_STAGING → SMOKE_TESTS →
        IF STAGING_SUCCESS THEN
          DEPLOY_PRODUCTION → MONITOR_DEPLOYMENT
        ELSE
          ROLLBACK_STAGING → NOTIFY_TEAM
      ELSE
        BLOCK_DEPLOYMENT → NOTIFY_DEVELOPERS
      """,
      expected_tokens_original: 201,
      expected_tokens_compressed: 567,
      expected_savings_percentage: 64.6,
      tags: ["ci-cd", "deployment", "testing", "automation"],
      learning_objectives: [
        "Complex conditional workflows",
        "Multi-environment deployment",
        "Quality gates implementation",
        "Rollback strategies"
      ]
    }
  end

  defp data_validation do
    %{
      id: "data-validation",
      name: "Data Validation Pipeline",
      description: "Comprehensive data quality and validation workflow",
      category: "validation",
      difficulty: "intermediate",
      code: """
      INGEST_DATA → SCHEMA_VALIDATION → DATA_PROFILING →
      QUALITY_CHECKS → ANOMALY_DETECTION →
      IF DATA_QUALITY_OK THEN
        TRANSFORM_DATA → LOAD_WAREHOUSE → UPDATE_METADATA
      ELSE
        QUARANTINE_DATA → ALERT_DATA_TEAM → INVESTIGATE_ISSUES
      """,
      expected_tokens_original: 134,
      expected_tokens_compressed: 389,
      expected_savings_percentage: 65.6,
      tags: ["data", "validation", "quality", "etl"],
      learning_objectives: [
        "Data pipeline patterns",
        "Quality assurance workflows",
        "Anomaly detection integration",
        "Data quarantine procedures"
      ]
    }
  end

  defp deployment_workflow do
    %{
      id: "deployment-workflow",
      name: "Blue-Green Deployment",
      description: "Zero-downtime deployment using blue-green strategy",
      category: "deployment",
      difficulty: "advanced",
      code: """
      PREPARE_GREEN_ENVIRONMENT → DEPLOY_TO_GREEN → HEALTH_CHECKS →
      WARM_UP_GREEN → SWITCH_TRAFFIC → MONITOR_GREEN →
      IF DEPLOYMENT_SUCCESS THEN
        DECOMMISSION_BLUE → CLEANUP_RESOURCES
      ELSE
        ROLLBACK_TO_BLUE → INVESTIGATE_FAILURE → FIX_ISSUES
      """,
      expected_tokens_original: 167,
      expected_tokens_compressed: 456,
      expected_savings_percentage: 63.4,
      tags: ["deployment", "blue-green", "zero-downtime", "rollback"],
      learning_objectives: [
        "Blue-green deployment patterns",
        "Zero-downtime strategies",
        "Health check integration",
        "Automated rollback procedures"
      ]
    }
  end
end
