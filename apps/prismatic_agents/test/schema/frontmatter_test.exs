defmodule PrismaticAgents.Schema.FrontmatterTest do
  use ExUnit.Case, async: true

  alias PrismaticAgents.Schema.Frontmatter

  doctest Frontmatter

  describe "agent_schema/0" do
    test "returns valid schema structure" do
      schema = Frontmatter.agent_schema()

      assert is_list(schema.required)
      assert is_list(schema.optional)
      assert is_map(schema.fields)
    end

    test "includes all required fields" do
      schema = Frontmatter.agent_schema()

      assert :agent_id in schema.required
      assert :agent_type in schema.required
      assert :version in schema.required
      assert :last_updated in schema.required
      assert :hierarchy_level in schema.required
      assert :command_authority in schema.required
      assert :primary_domains in schema.required
      assert :knowledge_areas in schema.required
      assert :status in schema.required
      assert :specification_file in schema.required
    end

    test "includes field definitions" do
      schema = Frontmatter.agent_schema()

      assert Map.has_key?(schema.fields, :agent_id)
      assert Map.has_key?(schema.fields, :agent_type)
      assert schema.fields.agent_id.type == :string
      assert schema.fields.agent_type.type == :enum
    end
  end

  describe "workflow_schema/0" do
    test "returns valid workflow schema" do
      schema = Frontmatter.workflow_schema()

      assert :workflow_id in schema.required
      assert :version in schema.required
      assert :workflow_type in schema.required
      assert :status in schema.required
    end
  end

  describe "command_schema/0" do
    test "returns valid command schema" do
      schema = Frontmatter.command_schema()

      assert :command_name in schema.required
      assert :version in schema.required
      assert :agents_required in schema.required
      assert :status in schema.required
    end
  end

  describe "validate_frontmatter/2 - valid data" do
    test "validates complete agent frontmatter" do
      schema = Frontmatter.agent_schema()

      frontmatter = %{
        agent_id: "test-agent",
        agent_type: :specialized_agent,
        version: "1.0.0",
        last_updated: "2025-10-31T00:00:00Z",
        hierarchy_level: :L4,
        command_authority: "test-authority",
        primary_domains: ["testing"],
        knowledge_areas: ["unit-testing"],
        status: :active,
        specification_file: ".claude/agents/test/test-agent.md"
      }

      assert {:ok, validated} = Frontmatter.validate_frontmatter(schema, frontmatter)
      assert validated.agent_id == "test-agent"
    end

    test "applies default values" do
      schema = Frontmatter.agent_schema()

      frontmatter = %{
        agent_id: "test-agent",
        agent_type: :specialized_agent,
        version: "1.0.0",
        last_updated: "2025-10-31T00:00:00Z",
        hierarchy_level: :L4,
        command_authority: "test-authority",
        primary_domains: ["testing"],
        knowledge_areas: ["unit-testing"],
        status: :active,
        specification_file: ".claude/agents/test/test-agent.md"
      }

      assert {:ok, validated} = Frontmatter.validate_frontmatter(schema, frontmatter)
      assert validated.test_coverage_target == 95
      assert validated.refinement_enabled == true
    end
  end

  describe "validate_frontmatter/2 - missing required fields" do
    test "returns error for missing agent_id" do
      schema = Frontmatter.agent_schema()

      frontmatter = %{
        agent_type: :specialized_agent,
        version: "1.0.0"
      }

      assert {:error, errors} = Frontmatter.validate_frontmatter(schema, frontmatter)
      assert "Missing required field: agent_id" in errors
    end

    test "returns multiple errors for multiple missing fields" do
      schema = Frontmatter.agent_schema()
      frontmatter = %{}

      assert {:error, errors} = Frontmatter.validate_frontmatter(schema, frontmatter)
      assert length(errors) >= 10
    end
  end

  describe "validate_frontmatter/2 - invalid types" do
    test "returns error for invalid agent_type" do
      schema = Frontmatter.agent_schema()

      frontmatter = %{
        agent_id: "test-agent",
        agent_type: :invalid_type,
        version: "1.0.0",
        last_updated: "2025-10-31T00:00:00Z",
        hierarchy_level: :L4,
        command_authority: "test-authority",
        primary_domains: ["testing"],
        knowledge_areas: ["unit-testing"],
        status: :active,
        specification_file: ".claude/agents/test/test-agent.md"
      }

      assert {:error, errors} = Frontmatter.validate_frontmatter(schema, frontmatter)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "agent_type") and String.contains?(error, "must be one of")
             end)
    end

    test "returns error for invalid hierarchy_level" do
      schema = Frontmatter.agent_schema()

      frontmatter = %{
        agent_id: "test-agent",
        agent_type: :specialized_agent,
        version: "1.0.0",
        last_updated: "2025-10-31T00:00:00Z",
        hierarchy_level: :L9,
        command_authority: "test-authority",
        primary_domains: ["testing"],
        knowledge_areas: ["unit-testing"],
        status: :active,
        specification_file: ".claude/agents/test/test-agent.md"
      }

      assert {:error, errors} = Frontmatter.validate_frontmatter(schema, frontmatter)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "hierarchy_level")
             end)
    end
  end

  describe "validate_frontmatter/2 - pattern validation" do
    test "validates agent_id pattern (kebab-case)" do
      schema = Frontmatter.agent_schema()

      valid_frontmatter = %{
        agent_id: "valid-kebab-case-123",
        agent_type: :specialized_agent,
        version: "1.0.0",
        last_updated: "2025-10-31T00:00:00Z",
        hierarchy_level: :L4,
        command_authority: "test-authority",
        primary_domains: ["testing"],
        knowledge_areas: ["unit-testing"],
        status: :active,
        specification_file: ".claude/agents/test/test-agent.md"
      }

      assert {:ok, _} = Frontmatter.validate_frontmatter(schema, valid_frontmatter)

      invalid_frontmatter = Map.put(valid_frontmatter, :agent_id, "Invalid_Agent_ID")

      assert {:error, errors} = Frontmatter.validate_frontmatter(schema, invalid_frontmatter)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "agent_id") and String.contains?(error, "pattern")
             end)
    end

    test "validates version semver pattern" do
      schema = Frontmatter.agent_schema()

      base_frontmatter = %{
        agent_id: "test-agent",
        agent_type: :specialized_agent,
        version: "1.0.0",
        last_updated: "2025-10-31T00:00:00Z",
        hierarchy_level: :L4,
        command_authority: "test-authority",
        primary_domains: ["testing"],
        knowledge_areas: ["unit-testing"],
        status: :active,
        specification_file: ".claude/agents/test/test-agent.md"
      }

      # Valid versions
      assert {:ok, _} = Frontmatter.validate_frontmatter(schema, base_frontmatter)

      assert {:ok, _} =
               Frontmatter.validate_frontmatter(
                 schema,
                 Map.put(base_frontmatter, :version, "0.1.0")
               )

      assert {:ok, _} =
               Frontmatter.validate_frontmatter(
                 schema,
                 Map.put(base_frontmatter, :version, "10.20.30")
               )

      # Invalid versions
      invalid_frontmatter = Map.put(base_frontmatter, :version, "1.0")

      assert {:error, errors} = Frontmatter.validate_frontmatter(schema, invalid_frontmatter)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "version") and String.contains?(error, "pattern")
             end)
    end
  end

  describe "validate_frontmatter/2 - range validation" do
    test "validates test_coverage_target range" do
      schema = Frontmatter.agent_schema()

      base_frontmatter = %{
        agent_id: "test-agent",
        agent_type: :specialized_agent,
        version: "1.0.0",
        last_updated: "2025-10-31T00:00:00Z",
        hierarchy_level: :L4,
        command_authority: "test-authority",
        primary_domains: ["testing"],
        knowledge_areas: ["unit-testing"],
        status: :active,
        specification_file: ".claude/agents/test/test-agent.md",
        test_coverage_target: 90
      }

      assert {:ok, _} = Frontmatter.validate_frontmatter(schema, base_frontmatter)

      # Invalid: too high
      invalid_high = Map.put(base_frontmatter, :test_coverage_target, 150)
      assert {:error, errors} = Frontmatter.validate_frontmatter(schema, invalid_high)
      assert Enum.any?(errors, &String.contains?(&1, "must be <="))

      # Invalid: negative
      invalid_negative = Map.put(base_frontmatter, :test_coverage_target, -10)
      assert {:error, errors} = Frontmatter.validate_frontmatter(schema, invalid_negative)
      assert Enum.any?(errors, &String.contains?(&1, "must be >="))
    end

    test "validates success_rate range" do
      schema = Frontmatter.agent_schema()

      base_frontmatter = %{
        agent_id: "test-agent",
        agent_type: :specialized_agent,
        version: "1.0.0",
        last_updated: "2025-10-31T00:00:00Z",
        hierarchy_level: :L4,
        command_authority: "test-authority",
        primary_domains: ["testing"],
        knowledge_areas: ["unit-testing"],
        status: :active,
        specification_file: ".claude/agents/test/test-agent.md",
        success_rate: 98.5
      }

      assert {:ok, _} = Frontmatter.validate_frontmatter(schema, base_frontmatter)

      # Invalid: too high
      invalid_high = Map.put(base_frontmatter, :success_rate, 105.0)
      assert {:error, errors} = Frontmatter.validate_frontmatter(schema, invalid_high)
      assert Enum.any?(errors, &String.contains?(&1, "must be <="))
    end
  end

  describe "validate_frontmatter/2 - list validation" do
    test "validates minimum list length" do
      schema = Frontmatter.agent_schema()

      # Invalid: empty primary_domains
      invalid_frontmatter = %{
        agent_id: "test-agent",
        agent_type: :specialized_agent,
        version: "1.0.0",
        last_updated: "2025-10-31T00:00:00Z",
        hierarchy_level: :L4,
        command_authority: "test-authority",
        primary_domains: [],
        knowledge_areas: ["unit-testing"],
        status: :active,
        specification_file: ".claude/agents/test/test-agent.md"
      }

      assert {:error, errors} = Frontmatter.validate_frontmatter(schema, invalid_frontmatter)

      assert Enum.any?(errors, fn error ->
               String.contains?(error, "primary_domains") and
                 String.contains?(error, "at least")
             end)
    end

    test "validates list with multiple items" do
      schema = Frontmatter.agent_schema()

      valid_frontmatter = %{
        agent_id: "test-agent",
        agent_type: :specialized_agent,
        version: "1.0.0",
        last_updated: "2025-10-31T00:00:00Z",
        hierarchy_level: :L4,
        command_authority: "test-authority",
        primary_domains: ["testing", "validation", "quality-assurance"],
        knowledge_areas: ["unit-testing", "integration-testing"],
        status: :active,
        specification_file: ".claude/agents/test/test-agent.md"
      }

      assert {:ok, validated} = Frontmatter.validate_frontmatter(schema, valid_frontmatter)
      assert length(validated.primary_domains) == 3
      assert length(validated.knowledge_areas) == 2
    end
  end

  describe "validate_frontmatter/2 - string keys" do
    test "accepts string keys and converts to atoms" do
      schema = Frontmatter.agent_schema()

      frontmatter = %{
        "agent_id" => "test-agent",
        "agent_type" => "specialized_agent",
        "version" => "1.0.0",
        "last_updated" => "2025-10-31T00:00:00Z",
        "hierarchy_level" => "L4",
        "command_authority" => "test-authority",
        "primary_domains" => ["testing"],
        "knowledge_areas" => ["unit-testing"],
        "status" => "active",
        "specification_file" => ".claude/agents/test/test-agent.md"
      }

      assert {:ok, validated} = Frontmatter.validate_frontmatter(schema, frontmatter)
      assert validated.agent_id == "test-agent"
    end
  end

  describe "validate_frontmatter/2 - complex scenarios" do
    test "validates consolidation-architect agent specification" do
      schema = Frontmatter.agent_schema()

      frontmatter = %{
        agent_id: "consolidation-architect",
        agent_type: :meta_agent,
        version: "1.0.0",
        last_updated: "2025-10-31T00:00:00Z",
        hierarchy_level: :L1,
        command_authority: "enterprise-integration-authority",
        reports_to: "supreme-coordinator",
        coordinates_with: ["px-core-expert", "storage-architecture-expert"],
        delegates_to: ["migration-orchestration-specialist"],
        primary_domains: ["enterprise-consolidation", "system-streamlining"],
        secondary_domains: ["architectural-simplification"],
        knowledge_areas: ["duplicate-detection", "dependency-mapping"],
        platform_components: ["prismatic-storage", "prismatic-analytica"],
        related_patterns: ["cross-domain-integration-patterns.md"],
        elixir_modules: ["Prismatic.Agents.ConsolidationArchitect"],
        compliance_requirements: ["Enterprise-Architecture-Standards"],
        testing_requirements: ["Consolidation-Validation-Tests"],
        test_coverage_target: 95,
        refinement_enabled: true,
        refinement_metrics: ["consolidation-success-rate", "complexity-reduction"],
        refinement_frequency: :weekly,
        performance_baseline: %{success_rate: "98%", complexity_reduction: "40%"},
        status: :active,
        availability: "24/7",
        response_time_sla: "5s",
        success_rate: 98.0,
        specification_file: ".claude/agents/meta/consolidation-architect.md",
        elixir_implementation:
          "apps/prismatic_agents/lib/prismatic_agents/meta/consolidation_architect.ex",
        test_suite: "apps/prismatic_agents/test/meta/consolidation_architect_test.exs"
      }

      assert {:ok, validated} = Frontmatter.validate_frontmatter(schema, frontmatter)
      assert validated.agent_id == "consolidation-architect"
      assert validated.hierarchy_level == :L1
      assert validated.success_rate == 98.0
      assert length(validated.coordinates_with) == 2
    end
  end
end
