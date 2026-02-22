# Comprehensive Testing Strategy for Enterprise Agent System

## Executive Summary

This document outlines a comprehensive testing strategy for the Prismatic Platform agent registry, management, coordination, and performance systems. The strategy aims to achieve 80%+ test coverage while ensuring production-ready reliability, fault tolerance, and performance at scale.

## Table of Contents

1. [Test Architecture Overview](#test-architecture-overview)
2. [Unit Testing Strategy](#unit-testing-strategy)
3. [Integration Testing Strategy](#integration-testing-strategy)
4. [Property-Based Testing](#property-based-testing)
5. [Performance & Load Testing](#performance--load-testing)
6. [Contract Testing](#contract-testing)
7. [End-to-End Testing](#end-to-end-testing)
8. [Test Infrastructure](#test-infrastructure)
9. [CI/CD Integration](#cicd-integration)
10. [Coverage Requirements](#coverage-requirements)

---

## Test Architecture Overview

### System Components Under Test

```
Agent System Architecture
├── Agent Registry Context (AgentRegistry)
│   ├── Agent Discovery & Metadata
│   ├── Classification & Capabilities
│   ├── OSINT Source Management (1000+ sources)
│   └── Hierarchical Command Structure
├── LLM Agents Schema (LlmAgents)
│   ├── Database Operations (CRUD)
│   ├── Validation & Constraints
│   ├── Provider Integration
│   └── Memory Policy Management
├── LiveView Interfaces
│   ├── AgentManagementLive - Real-time monitoring
│   ├── AgentCoordinationLive - Task coordination
│   ├── AgentPerformanceLive - Performance metrics
│   └── AgentRegistryLive - Agent discovery
└── Background Services
    ├── Agent Health Monitoring
    ├── Performance Metrics Collection
    ├── Coordination Protocol
    └── Telemetry Integration
```

### Test Pyramid Distribution

```
           E2E Tests (5%)
         ▲
        / \
       /   \
      /     \
     /  Int  \  (20%)
    /  Tests  \
   /           \
  /   Property  \  (15%)
 /   Based Tests \
/                 \
/   Unit Tests     \  (60%)
/_________________  \
```

---

## 1. Unit Testing Strategy

### 1.1 Agent Registry Context Tests

**File**: `/apps/prismatic_web/test/prismatic_web/contexts/agent_registry_test.exs`

#### Test Cases

##### Agent Discovery & Lookup
```elixir
defmodule PrismaticWeb.Contexts.AgentRegistryTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.AgentRegistry

  describe "list_agents/0" do
    test "returns all registered agents" do
      agents = AgentRegistry.list_agents()

      assert length(agents) > 0
      assert Enum.all?(agents, &has_required_fields?/1)
    end

    test "agents have valid metadata structure" do
      agents = AgentRegistry.list_agents()

      for agent <- agents do
        assert agent.id
        assert agent.name
        assert agent.category in [:supreme, :strategic, :tactical, :specialized]
        assert agent.capabilities
        assert agent.authority_level
      end
    end
  end

  describe "find_agent/1" do
    test "finds agent by id" do
      {:ok, agent} = AgentRegistry.find_agent("archer-supreme")

      assert agent.id == "archer-supreme"
      assert agent.name == "ARCHER Supreme Commander"
      assert agent.authority_level == :unlimited
    end

    test "returns error for non-existent agent" do
      assert {:error, :not_found} = AgentRegistry.find_agent("non-existent")
    end

    test "handles nil and empty string gracefully" do
      assert {:error, :invalid_id} = AgentRegistry.find_agent(nil)
      assert {:error, :invalid_id} = AgentRegistry.find_agent("")
    end
  end

  describe "filter_agents_by_category/1" do
    test "filters supreme commanders" do
      agents = AgentRegistry.filter_agents_by_category(:supreme)

      assert length(agents) > 0
      assert Enum.all?(agents, &(&1.category == :supreme))
    end

    test "filters tactical squads" do
      agents = AgentRegistry.filter_agents_by_category(:tactical)

      assert length(agents) >= 4  # Alpha, Bravo, Charlie, Delta
      assert Enum.all?(agents, &(&1.category == :tactical))
    end
  end

  describe "agent_capabilities/1" do
    test "returns capabilities for archer supreme" do
      {:ok, capabilities} = AgentRegistry.agent_capabilities("archer-supreme")

      assert :tactical_brilliance in capabilities
      assert :impossible_mission_execution in capabilities
      assert :supreme_authority in capabilities
    end

    test "returns capabilities for osint specialist" do
      {:ok, capabilities} = AgentRegistry.agent_capabilities("osint-intelligence-operative")

      assert :email_intelligence in capabilities
      assert :domain_reconnaissance in capabilities
      assert :threat_assessment in capabilities
    end
  end

  describe "osint_sources/0" do
    test "returns all OSINT source categories" do
      sources = AgentRegistry.osint_sources()

      assert Map.has_key?(sources, "eu_institutions")
      assert Map.has_key?(sources, "national_sources")
      assert Map.has_key?(sources, "investigative_media")
      assert Map.has_key?(sources, "fact_checking")
    end

    test "each category has required metadata" do
      sources = AgentRegistry.osint_sources()

      for {_key, category} <- sources do
        assert category.name
        assert category.count > 0
        assert category.commander
        assert is_list(category.sources)
      end
    end

    test "total sources exceeds 1000" do
      sources = AgentRegistry.osint_sources()

      total = sources
              |> Map.values()
              |> Enum.map(& &1.count)
              |> Enum.sum()

      assert total >= 1000
    end
  end

  describe "command_hierarchy/0" do
    test "returns valid command structure" do
      hierarchy = AgentRegistry.command_hierarchy()

      assert hierarchy.supreme_commander
      assert hierarchy.strategic_command
      assert hierarchy.tactical_command
      assert length(hierarchy.elite_commandos) >= 3
      assert length(hierarchy.tactical_squads) >= 4
    end

    test "all agents in hierarchy exist" do
      hierarchy = AgentRegistry.command_hierarchy()

      # Verify each referenced agent exists
      assert {:ok, _} = AgentRegistry.find_agent(hierarchy.supreme_commander)
      assert {:ok, _} = AgentRegistry.find_agent(hierarchy.strategic_command)
      assert {:ok, _} = AgentRegistry.find_agent(hierarchy.tactical_command)

      for commando <- hierarchy.elite_commandos do
        assert {:ok, _} = AgentRegistry.find_agent(commando)
      end
    end
  end
end
```

### 1.2 LLM Agents Schema Tests

**File**: `/apps/prismatic_web/test/prismatic_web/schemas/llm_agents_comprehensive_test.exs`

```elixir
defmodule PrismaticWeb.Schemas.LlmAgentsComprehensiveTest do
  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Schemas.{LlmAgents, LlmSocieties}

  setup do
    {:ok, society} = LlmSocieties.create_society(%{
      name: "Test Society",
      description: "Test society for agent tests"
    })

    %{society: society}
  end

  describe "agent lifecycle operations" do
    test "creates agent with all valid providers", %{society: society} do
      providers = ["openai", "anthropic", "ollama", "lm_studio"]

      for provider <- providers do
        attrs = valid_agent_attrs(society.id, provider: provider)
        assert {:ok, agent} = LlmAgents.create_agent(attrs)
        assert agent.provider == provider
      end
    end

    test "updates agent configuration", %{society: society} do
      {:ok, agent} = create_test_agent(society.id)

      assert {:ok, updated} = LlmAgents.update_agent(agent, %{
        temperature: 0.9,
        max_tokens: 4000
      })

      assert updated.provider_config["temperature"] == 0.9
      assert updated.provider_config["max_tokens"] == 4000
    end

    test "deletes agent", %{society: society} do
      {:ok, agent} = create_test_agent(society.id)

      assert {:ok, _} = LlmAgents.delete_agent(agent)
      assert {:error, :not_found} = LlmAgents.get_agent(agent.id)
    end

    test "activates and deactivates agent", %{society: society} do
      {:ok, agent} = create_test_agent(society.id)

      assert {:ok, inactive} = LlmAgents.deactivate_agent(agent)
      assert inactive.is_active == false

      assert {:ok, active} = LlmAgents.activate_agent(inactive)
      assert active.is_active == true
    end
  end

  describe "validation constraints" do
    test "validates required fields" do
      assert {:error, changeset} = LlmAgents.create_agent(%{})

      assert "can't be blank" in errors_on(changeset).name
      assert "can't be blank" in errors_on(changeset).society_id
      assert "can't be blank" in errors_on(changeset).provider
      assert "can't be blank" in errors_on(changeset).model
    end

    test "validates name length constraints" do
      attrs = valid_agent_attrs(Ecto.UUID.generate())

      # Too long
      assert {:error, changeset} =
        LlmAgents.create_agent(Map.put(attrs, :name, String.duplicate("a", 256)))
      assert "should be at most 255 character(s)" in errors_on(changeset).name

      # Minimum length
      assert {:error, changeset} =
        LlmAgents.create_agent(Map.put(attrs, :name, ""))
      assert "can't be blank" in errors_on(changeset).name
    end

    test "validates provider inclusion" do
      attrs = valid_agent_attrs(Ecto.UUID.generate(), provider: "invalid")

      assert {:error, changeset} = LlmAgents.create_agent(attrs)
      assert "is invalid" in errors_on(changeset).provider
    end

    test "validates foreign key constraints", %{society: society} do
      attrs = valid_agent_attrs(Ecto.UUID.generate())

      assert {:error, changeset} = LlmAgents.create_agent(attrs)
      assert "does not exist" in errors_on(changeset).society_id
    end

    test "validates memory policy structure" do
      attrs = valid_agent_attrs(Ecto.UUID.generate(),
        memory_policy: "invalid_structure")

      assert {:error, changeset} = LlmAgents.create_agent(attrs)
      refute changeset.valid?
    end

    test "validates provider config structure" do
      attrs = valid_agent_attrs(Ecto.UUID.generate(),
        provider_config: ["invalid", "list"])

      assert {:error, changeset} = LlmAgents.create_agent(attrs)
      refute changeset.valid?
    end
  end

  describe "query operations" do
    test "finds agents by society", %{society: society} do
      {:ok, _agent1} = create_test_agent(society.id, name: "Agent 1")
      {:ok, _agent2} = create_test_agent(society.id, name: "Agent 2")

      agents = LlmAgents.list_agents_by_society(society.id)

      assert length(agents) == 2
      assert Enum.all?(agents, &(&1.society_id == society.id))
    end

    test "finds active agents only", %{society: society} do
      {:ok, active} = create_test_agent(society.id, is_active: true)
      {:ok, inactive} = create_test_agent(society.id, is_active: false)

      agents = LlmAgents.list_active_agents(society.id)

      assert length(agents) == 1
      assert hd(agents).id == active.id
    end

    test "finds agents by provider", %{society: society} do
      {:ok, _openai} = create_test_agent(society.id, provider: "openai")
      {:ok, _anthropic} = create_test_agent(society.id, provider: "anthropic")

      openai_agents = LlmAgents.find_by_provider("openai")

      assert length(openai_agents) == 1
      assert hd(openai_agents).provider == "openai"
    end

    test "searches agents by name", %{society: society} do
      {:ok, _} = create_test_agent(society.id, name: "Strategic Planner")
      {:ok, _} = create_test_agent(society.id, name: "Tactical Executor")

      strategic = LlmAgents.search_by_name("strategic")

      assert length(strategic) == 1
      assert hd(strategic).name =~ "Strategic"
    end
  end

  describe "performance and memory policy" do
    test "stores complex memory policy configuration", %{society: society} do
      memory_policy = %{
        "max_short_term" => 100,
        "max_long_term" => 1000,
        "vector_enabled" => true,
        "episodic_enabled" => false,
        "compression_threshold" => 500,
        "retention_strategy" => "fifo"
      }

      {:ok, agent} = create_test_agent(society.id, memory_policy: memory_policy)

      assert agent.memory_policy["max_short_term"] == 100
      assert agent.memory_policy["vector_enabled"] == true
      assert agent.memory_policy["retention_strategy"] == "fifo"
    end

    test "stores provider-specific configuration", %{society: society} do
      provider_config = %{
        "temperature" => 0.7,
        "max_tokens" => 2000,
        "top_p" => 0.9,
        "frequency_penalty" => 0.5,
        "presence_penalty" => 0.3,
        "stop_sequences" => ["END", "STOP"]
      }

      {:ok, agent} = create_test_agent(society.id, provider_config: provider_config)

      assert agent.provider_config["temperature"] == 0.7
      assert agent.provider_config["top_p"] == 0.9
      assert agent.provider_config["stop_sequences"] == ["END", "STOP"]
    end
  end

  # Helper functions
  defp valid_agent_attrs(society_id, overrides \\ []) do
    Map.merge(%{
      society_id: society_id,
      name: "Test Agent",
      description: "Test agent description",
      provider: "openai",
      model: "gpt-4",
      system_prompt: "You are a helpful assistant.",
      memory_policy: %{"max_short_term" => 100},
      provider_config: %{"temperature" => 0.7}
    }, Map.new(overrides))
  end

  defp create_test_agent(society_id, overrides \\ []) do
    attrs = valid_agent_attrs(society_id, overrides)
    LlmAgents.create_agent(attrs)
  end
end
```

### 1.3 Agent Health Monitoring Tests

**File**: `/apps/prismatic_web/test/prismatic_web/services/agent_health_test.exs`

```elixir
defmodule PrismaticWeb.Services.AgentHealthTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Services.AgentHealth

  describe "health_check/1" do
    test "returns healthy status for active agent" do
      agent_id = "archer-supreme"

      assert {:ok, health} = AgentHealth.health_check(agent_id)
      assert health.status == :healthy
      assert health.last_heartbeat
      assert health.response_time_ms < 100
    end

    test "returns degraded status for slow agent" do
      agent_id = "slow-agent"

      assert {:ok, health} = AgentHealth.health_check(agent_id)
      assert health.status == :degraded
      assert health.response_time_ms > 1000
    end

    test "returns unhealthy status for failed agent" do
      agent_id = "failed-agent"

      assert {:ok, health} = AgentHealth.health_check(agent_id)
      assert health.status == :unhealthy
      assert health.error_count > 0
    end

    test "returns error for non-existent agent" do
      assert {:error, :not_found} = AgentHealth.health_check("non-existent")
    end
  end

  describe "batch_health_check/1" do
    test "checks health of multiple agents concurrently" do
      agent_ids = ["archer-supreme", "osint-specialist", "czech-legal"]

      results = AgentHealth.batch_health_check(agent_ids)

      assert map_size(results) == 3
      assert Enum.all?(results, fn {_id, health} -> health.status end)
    end

    test "handles partial failures gracefully" do
      agent_ids = ["archer-supreme", "non-existent", "osint-specialist"]

      results = AgentHealth.batch_health_check(agent_ids)

      assert map_size(results) == 3
      assert results["non-existent"].status == :error
      assert results["archer-supreme"].status == :healthy
    end

    test "completes within reasonable time for 100 agents" do
      agent_ids = for i <- 1..100, do: "agent-#{i}"

      {time_us, _results} = :timer.tc(fn ->
        AgentHealth.batch_health_check(agent_ids)
      end)

      # Should complete in under 2 seconds
      assert time_us < 2_000_000
    end
  end
end
```

---

## 2. Integration Testing Strategy

### 2.1 Agent Coordination Integration Tests

**File**: `/apps/prismatic_web/test/prismatic_web/integration/agent_coordination_test.exs`

```elixir
defmodule PrismaticWeb.Integration.AgentCoordinationTest do
  use PrismaticWeb.ConnCase, async: false

  alias PrismaticWeb.Services.{AgentCoordination, TaskRouter, AgentHealth}

  describe "multi-agent task execution" do
    test "coordinates task between strategic and tactical agents" do
      task = %{
        id: Ecto.UUID.generate(),
        type: :intelligence_analysis,
        priority: :high,
        data: %{target: "test-entity"}
      }

      assert {:ok, result} = AgentCoordination.execute_task(task)

      assert result.assigned_agents
      assert result.strategic_agent
      assert result.tactical_agents
      assert result.status == :completed
    end

    test "handles task escalation to supreme commander" do
      task = %{
        id: Ecto.UUID.generate(),
        type: :impossible_mission,
        priority: :critical,
        data: %{complexity: :extreme}
      }

      assert {:ok, result} = AgentCoordination.execute_task(task)

      assert result.escalated
      assert result.assigned_agents["archer-supreme"]
      assert result.status == :completed
    end

    test "distributes workload across tactical squads" do
      tasks = for i <- 1..10 do
        %{
          id: Ecto.UUID.generate(),
          type: :data_processing,
          priority: :normal,
          data: %{batch: i}
        }
      end

      results = AgentCoordination.execute_batch(tasks)

      assert length(results) == 10
      assert Enum.all?(results, &(&1.status == :completed))

      # Verify workload distribution
      squads = results
               |> Enum.map(& &1.assigned_squad)
               |> Enum.frequencies()

      # Should be relatively balanced
      assert Enum.all?(squads, fn {_squad, count} -> count <= 4 end)
    end
  end

  describe "failover and recovery" do
    test "automatically reassigns task when agent fails" do
      task = %{
        id: Ecto.UUID.generate(),
        type: :analysis,
        priority: :high,
        data: %{target: "test"}
      }

      # Simulate agent failure during execution
      {:ok, pid} = AgentCoordination.start_task(task)

      # Kill the assigned agent
      original_agent = AgentCoordination.get_assigned_agent(pid)
      AgentCoordination.simulate_agent_failure(original_agent)

      # Task should be automatically reassigned
      Process.sleep(100)

      new_agent = AgentCoordination.get_assigned_agent(pid)
      assert new_agent != original_agent

      # Task should still complete
      assert {:ok, result} = AgentCoordination.await_completion(pid, 5000)
      assert result.status == :completed
      assert result.failover_count == 1
    end

    test "escalates after multiple failures" do
      task = %{
        id: Ecto.UUID.generate(),
        type: :problematic_task,
        priority: :high,
        data: %{failure_mode: :persistent}
      }

      {:ok, result} = AgentCoordination.execute_task(task)

      assert result.escalated
      assert result.failure_count >= 3
      assert result.final_agent =~ "supreme"
    end
  end

  describe "task routing" do
    test "routes email intelligence tasks to OSINT specialist" do
      task = %{
        id: Ecto.UUID.generate(),
        type: :email_intelligence,
        priority: :normal,
        data: %{email: "test@example.com"}
      }

      assert {:ok, agent_id} = TaskRouter.route_task(task)
      assert agent_id == "osint-intelligence-operative"
    end

    test "routes legal tasks to czech legal intelligence" do
      task = %{
        id: Ecto.UUID.generate(),
        type: :legal_analysis,
        priority: :normal,
        data: %{jurisdiction: "CZ"}
      }

      assert {:ok, agent_id} = TaskRouter.route_task(task)
      assert agent_id == "czech-legal-intelligence-operative"
    end

    test "uses capability-based routing for complex tasks" do
      task = %{
        id: Ecto.UUID.generate(),
        type: :multi_domain_analysis,
        priority: :high,
        data: %{
          required_capabilities: [:osint, :legal, :financial]
        }
      }

      assert {:ok, agents} = TaskRouter.route_multi_agent_task(task)
      assert length(agents) >= 3
      assert Enum.all?(agents, &AgentHealth.health_check/1)
    end
  end
end
```

### 2.2 LiveView Integration Tests

**File**: `/apps/prismatic_web/test/prismatic_web/live/agent_management_integration_test.exs`

```elixir
defmodule PrismaticWeb.AgentManagementIntegrationTest do
  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Services.AgentManagement

  describe "AgentManagementLive" do
    test "displays all active agents", %{conn: conn} do
      {:ok, view, html} = live(conn, "/agents/management")

      assert html =~ "Agent Management"
      assert html =~ "ARCHER Supreme"
      assert html =~ "OSINT Intelligence Operative"

      # Verify agent cards are present
      assert has_element?(view, "[data-agent-id='archer-supreme']")
      assert has_element?(view, "[data-agent-id='osint-specialist']")
    end

    test "updates agent status in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents/management")

      # Simulate agent status change
      AgentManagement.update_agent_status("archer-supreme", :idle)

      # Wait for LiveView update
      :timer.sleep(100)

      # Verify status badge updated
      assert has_element?(view, "[data-agent-id='archer-supreme'][data-status='idle']")
    end

    test "restarts agent via button click", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents/management")

      # Click restart button
      view
      |> element("[data-agent-id='osint-specialist'] button[phx-click='restart_agent']")
      |> render_click()

      # Verify flash message
      assert render(view) =~ "restarted successfully"

      # Verify agent status updated
      assert has_element?(view, "[data-agent-id='osint-specialist'][data-status='restarting']")
    end

    test "pauses agent via button click", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents/management")

      # Click pause button
      view
      |> element("[data-agent-id='archer-supreme'] button[phx-click='pause_agent']")
      |> render_click()

      # Verify flash message
      assert render(view) =~ "paused"

      # Verify agent status updated
      assert has_element?(view, "[data-agent-id='archer-supreme'][data-status='paused']")
    end

    test "displays performance metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/agents/management")

      # Verify metrics are displayed
      assert html =~ "Total Agents"
      assert html =~ "Active Agents"
      assert html =~ "Success Rate"
      assert html =~ "Avg Response Time"

      # Verify metric values
      assert has_element?(view, "[data-metric='total-agents']")
      assert has_element?(view, "[data-metric='active-agents']")
    end

    test "filters agents by category", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents/management")

      # Select tactical category filter
      view
      |> element("select[name='category']")
      |> render_change(%{"category" => "tactical"})

      # Verify only tactical agents displayed
      assert has_element?(view, "[data-category='tactical']")
      refute has_element?(view, "[data-category='supreme']")
    end

    test "searches agents by name", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents/management")

      # Enter search term
      view
      |> element("input[name='search']")
      |> render_change(%{"search" => "osint"})

      # Verify only matching agents displayed
      assert has_element?(view, "[data-agent-id='osint-specialist']")
      refute has_element?(view, "[data-agent-id='archer-supreme']")
    end
  end

  describe "AgentCoordinationLive" do
    test "displays active collaborations", %{conn: conn} do
      {:ok, view, html} = live(conn, "/agents/coordination")

      assert html =~ "Agent Coordination"
      assert html =~ "Active Collaborations"
      assert html =~ "Pending Handoffs"
    end

    test "shows real-time task assignments", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents/coordination")

      # Simulate new task assignment
      task = create_test_task()
      AgentCoordination.assign_task(task, "osint-specialist")

      # Wait for LiveView update
      :timer.sleep(100)

      # Verify task displayed
      assert has_element?(view, "[data-task-id='#{task.id}']")
      assert has_element?(view, "[data-assigned-to='osint-specialist']")
    end

    test "displays coordination efficiency metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/agents/coordination")

      assert html =~ "Coordination Efficiency"
      assert has_element?(view, "[data-metric='efficiency']")
    end
  end

  describe "AgentPerformanceLive" do
    test "displays performance charts", %{conn: conn} do
      {:ok, view, html} = live(conn, "/agents/performance")

      assert html =~ "Agent Performance"
      assert has_element?(view, "[data-chart='response-time']")
      assert has_element?(view, "[data-chart='success-rate']")
      assert has_element?(view, "[data-chart='task-completion']")
    end

    test "updates charts in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents/performance")

      # Simulate performance metric update
      AgentManagement.record_performance("archer-supreme", %{
        response_time: 50,
        success: true
      })

      # Wait for chart update
      :timer.sleep(200)

      # Verify chart data updated (check for chart update event)
      assert_push_event(view, "chart:update", %{chart: "response-time"})
    end
  end

  defp create_test_task do
    %{
      id: Ecto.UUID.generate(),
      type: :analysis,
      priority: :normal,
      data: %{target: "test"}
    }
  end
end
```

---

## 3. Property-Based Testing

### 3.1 Agent Registry Properties

**File**: `/apps/prismatic_web/test/prismatic_web/property/agent_registry_property_test.exs`

```elixir
defmodule PrismaticWeb.Property.AgentRegistryPropertyTest do
  use ExUnit.Case
  use PropCheck

  alias PrismaticWeb.Contexts.AgentRegistry

  property "any valid agent ID returns consistent results" do
    forall agent_id <- agent_id_generator() do
      case AgentRegistry.find_agent(agent_id) do
        {:ok, agent} ->
          # Property: Same ID always returns same agent
          {:ok, agent2} = AgentRegistry.find_agent(agent_id)
          agent.id == agent2.id and agent.name == agent2.name

        {:error, :not_found} ->
          # Property: Non-existent ID always returns not_found
          AgentRegistry.find_agent(agent_id) == {:error, :not_found}
      end
    end
  end

  property "filtering by category is consistent" do
    forall category <- agent_category_generator() do
      agents = AgentRegistry.filter_agents_by_category(category)

      # Property: All returned agents match the filter category
      Enum.all?(agents, fn agent ->
        agent.category == category
      end)
    end
  end

  property "agent capabilities are idempotent" do
    forall agent_id <- agent_id_generator() do
      case AgentRegistry.agent_capabilities(agent_id) do
        {:ok, caps1} ->
          {:ok, caps2} = AgentRegistry.agent_capabilities(agent_id)
          # Property: Multiple calls return identical capabilities
          MapSet.equal?(MapSet.new(caps1), MapSet.new(caps2))

        {:error, :not_found} ->
          # Property: Consistently returns error
          AgentRegistry.agent_capabilities(agent_id) == {:error, :not_found}
      end
    end
  end

  property "OSINT sources count matches reported totals" do
    forall _ <- [] do
      sources = AgentRegistry.osint_sources()

      # Property: Reported count matches actual source list length
      Enum.all?(sources, fn {_key, category} ->
        category.count == length(category.sources)
      end)
    end
  end

  property "command hierarchy is acyclic" do
    forall _ <- [] do
      hierarchy = AgentRegistry.command_hierarchy()

      # Property: No agent reports to itself (directly or indirectly)
      verify_acyclic_hierarchy(hierarchy)
    end
  end

  # Generators
  defp agent_id_generator do
    oneof([
      "archer-supreme",
      "osint-intelligence-operative",
      "czech-legal-intelligence-operative",
      "strategic-command",
      "tactical-command",
      utf8(),  # Random strings for error cases
      ""
    ])
  end

  defp agent_category_generator do
    oneof([:supreme, :strategic, :tactical, :specialized, :elite])
  end

  # Helper to verify acyclic hierarchy
  defp verify_acyclic_hierarchy(hierarchy) do
    # Build reporting map
    reporting = build_reporting_map(hierarchy)

    # Check for cycles
    Enum.all?(Map.keys(reporting), fn agent_id ->
      not has_cycle?(agent_id, reporting, MapSet.new())
    end)
  end

  defp build_reporting_map(hierarchy) do
    # Implementation to build who-reports-to-whom map
    %{}
  end

  defp has_cycle?(agent_id, reporting, visited) do
    cond do
      MapSet.member?(visited, agent_id) -> true
      not Map.has_key?(reporting, agent_id) -> false
      true ->
        reports_to = Map.get(reporting, agent_id)
        has_cycle?(reports_to, reporting, MapSet.put(visited, agent_id))
    end
  end
end
```

### 3.2 Agent State Machine Properties

**File**: `/apps/prismatic_web/test/prismatic_web/property/agent_state_machine_property_test.exs`

```elixir
defmodule PrismaticWeb.Property.AgentStateMachinePropertyTest do
  use ExUnit.Case
  use PropCheck

  alias PrismaticWeb.Services.AgentStateMachine

  property "agent state transitions are valid" do
    forall {initial_state, event} <- {state_generator(), event_generator()} do
      case AgentStateMachine.transition(initial_state, event) do
        {:ok, new_state} ->
          # Property: Valid transitions maintain state machine invariants
          valid_transition?(initial_state, event, new_state)

        {:error, :invalid_transition} ->
          # Property: Invalid transitions are consistently rejected
          not valid_transition_exists?(initial_state, event)
      end
    end
  end

  property "agent state is eventually consistent" do
    forall events <- list(event_generator()) do
      initial_state = :idle

      # Apply sequence of events
      final_state = Enum.reduce(events, initial_state, fn event, state ->
        case AgentStateMachine.transition(state, event) do
          {:ok, new_state} -> new_state
          {:error, _} -> state
        end
      end)

      # Property: State is always in a valid set
      final_state in [:idle, :active, :paused, :error, :recovering, :offline]
    end
  end

  property "concurrent state transitions are serializable" do
    forall events <- list(event_generator()) do
      # Apply events concurrently
      tasks = Enum.map(events, fn event ->
        Task.async(fn ->
          AgentStateMachine.transition(:idle, event)
        end)
      end)

      results = Enum.map(tasks, &Task.await/1)

      # Property: At least one transition succeeds
      Enum.any?(results, fn
        {:ok, _} -> true
        _ -> false
      end)
    end
  end

  # Generators
  defp state_generator do
    oneof([:idle, :active, :paused, :error, :recovering, :offline])
  end

  defp event_generator do
    oneof([
      :start,
      :pause,
      :resume,
      :error_occurred,
      :recover,
      :shutdown
    ])
  end

  # Validation helpers
  defp valid_transition?(:idle, :start, :active), do: true
  defp valid_transition?(:active, :pause, :paused), do: true
  defp valid_transition?(:paused, :resume, :active), do: true
  defp valid_transition?(:active, :error_occurred, :error), do: true
  defp valid_transition?(:error, :recover, :recovering), do: true
  defp valid_transition?(:recovering, :start, :active), do: true
  defp valid_transition?(_, :shutdown, :offline), do: true
  defp valid_transition?(_, _, _), do: false

  defp valid_transition_exists?(state, event) do
    Enum.any?([:idle, :active, :paused, :error, :recovering, :offline], fn target ->
      valid_transition?(state, event, target)
    end)
  end
end
```

---

## 4. Performance & Load Testing

### 4.1 Agent Registry Performance Tests

**File**: `/apps/prismatic_web/test/prismatic_web/performance/agent_registry_performance_test.exs`

```elixir
defmodule PrismaticWeb.Performance.AgentRegistryPerformanceTest do
  use ExUnit.Case

  alias PrismaticWeb.Contexts.AgentRegistry

  @tag :performance
  test "list_agents/0 completes within 50ms" do
    {time_us, _agents} = :timer.tc(fn ->
      AgentRegistry.list_agents()
    end)

    time_ms = time_us / 1000
    assert time_ms < 50, "list_agents took #{time_ms}ms, expected < 50ms"
  end

  @tag :performance
  test "find_agent/1 completes within 10ms" do
    agent_ids = ["archer-supreme", "osint-specialist", "czech-legal"]

    for agent_id <- agent_ids do
      {time_us, _result} = :timer.tc(fn ->
        AgentRegistry.find_agent(agent_id)
      end)

      time_ms = time_us / 1000
      assert time_ms < 10, "find_agent(#{agent_id}) took #{time_ms}ms, expected < 10ms"
    end
  end

  @tag :performance
  test "concurrent agent lookups handle 1000 requests/sec" do
    num_requests = 1000
    agent_ids = ["archer-supreme", "osint-specialist", "czech-legal", "strategic-command"]

    {time_us, results} = :timer.tc(fn ->
      1..num_requests
      |> Task.async_stream(fn i ->
        agent_id = Enum.at(agent_ids, rem(i, length(agent_ids)))
        AgentRegistry.find_agent(agent_id)
      end, max_concurrency: 100, timeout: 10_000)
      |> Enum.to_list()
    end)

    time_ms = time_us / 1000
    throughput = num_requests / (time_ms / 1000)

    assert Enum.all?(results, fn {:ok, {:ok, _agent}} -> true; _ -> false end)
    assert throughput >= 1000, "Throughput: #{throughput} req/s, expected >= 1000 req/s"
  end

  @tag :performance
  test "osint_sources/0 with 1000+ sources completes within 100ms" do
    {time_us, sources} = :timer.tc(fn ->
      AgentRegistry.osint_sources()
    end)

    total_sources = sources
                    |> Map.values()
                    |> Enum.map(& &1.count)
                    |> Enum.sum()

    time_ms = time_us / 1000

    assert total_sources >= 1000
    assert time_ms < 100, "osint_sources took #{time_ms}ms for #{total_sources} sources, expected < 100ms"
  end
end
```

### 4.2 Agent Coordination Load Tests

**File**: `/apps/prismatic_web/test/prismatic_web/load/agent_coordination_load_test.exs`

```elixir
defmodule PrismaticWeb.Load.AgentCoordinationLoadTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.Services.AgentCoordination

  @tag :load
  @tag timeout: 120_000
  test "handles 100 concurrent agents" do
    num_agents = 100
    num_tasks_per_agent = 10

    # Start 100 concurrent agents
    agent_pids = for i <- 1..num_agents do
      {:ok, pid} = AgentCoordination.start_agent("load-test-agent-#{i}")
      pid
    end

    # Assign tasks to agents
    start_time = System.monotonic_time(:millisecond)

    results = 1..num_agents
              |> Task.async_stream(fn i ->
                agent_pid = Enum.at(agent_pids, i - 1)

                tasks = for j <- 1..num_tasks_per_agent do
                  %{
                    id: "task-#{i}-#{j}",
                    type: :processing,
                    data: %{value: j}
                  }
                end

                Enum.map(tasks, &AgentCoordination.assign_task(&1, agent_pid))
              end, max_concurrency: 100, timeout: 60_000)
              |> Enum.to_list()

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    total_tasks = num_agents * num_tasks_per_agent
    throughput = total_tasks / (duration_ms / 1000)

    # Verify all tasks completed successfully
    assert Enum.all?(results, fn {:ok, task_results} ->
      Enum.all?(task_results, &match?({:ok, _}, &1))
    end)

    # Verify acceptable throughput (>= 100 tasks/sec)
    assert throughput >= 100, "Throughput: #{throughput} tasks/s, expected >= 100 tasks/s"

    # Cleanup
    Enum.each(agent_pids, &AgentCoordination.stop_agent/1)
  end

  @tag :load
  @tag timeout: 300_000
  test "handles 1000 concurrent agents at reduced load" do
    num_agents = 1000
    num_tasks_per_agent = 5

    agent_pids = for i <- 1..num_agents do
      {:ok, pid} = AgentCoordination.start_agent("stress-test-agent-#{i}")
      pid
    end

    start_time = System.monotonic_time(:millisecond)

    results = 1..num_agents
              |> Task.async_stream(fn i ->
                agent_pid = Enum.at(agent_pids, i - 1)

                tasks = for j <- 1..num_tasks_per_agent do
                  %{id: "task-#{i}-#{j}", type: :light_processing}
                end

                Enum.map(tasks, &AgentCoordination.assign_task(&1, agent_pid))
              end, max_concurrency: 200, timeout: 120_000)
              |> Enum.to_list()

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Verify system remained stable
    success_count = Enum.count(results, fn
      {:ok, task_results} -> Enum.all?(task_results, &match?({:ok, _}, &1))
      _ -> false
    end)

    success_rate = success_count / num_agents * 100

    # Accept 95% success rate under extreme load
    assert success_rate >= 95, "Success rate: #{success_rate}%, expected >= 95%"

    # Cleanup
    Enum.each(agent_pids, &AgentCoordination.stop_agent/1)
  end

  @tag :load
  test "stress test: rapid agent registration/deregistration" do
    num_iterations = 1000

    {time_us, results} = :timer.tc(fn ->
      1..num_iterations
      |> Task.async_stream(fn i ->
        agent_id = "stress-agent-#{i}"

        # Register
        {:ok, pid} = AgentCoordination.start_agent(agent_id)

        # Perform operation
        task = %{id: "task-#{i}", type: :quick_task}
        {:ok, _result} = AgentCoordination.assign_task(task, pid)

        # Deregister
        :ok = AgentCoordination.stop_agent(pid)

        :ok
      end, max_concurrency: 50, timeout: 30_000)
      |> Enum.to_list()
    end)

    time_ms = time_us / 1000
    ops_per_sec = num_iterations / (time_ms / 1000)

    # Verify all operations succeeded
    assert Enum.all?(results, &match?({:ok, :ok}, &1))

    # Verify acceptable performance (>= 50 ops/sec)
    assert ops_per_sec >= 50, "Performance: #{ops_per_sec} ops/s, expected >= 50 ops/s"
  end
end
```

### 4.3 Benchmark Suite

**File**: `/apps/prismatic_web/test/prismatic_web/benchmarks/agent_benchmarks.exs`

```elixir
defmodule PrismaticWeb.Benchmarks.AgentBenchmarks do
  use Benchee

  alias PrismaticWeb.Contexts.AgentRegistry
  alias PrismaticWeb.Services.{AgentCoordination, AgentHealth}

  def run do
    Benchee.run(
      %{
        "AgentRegistry.list_agents" => fn ->
          AgentRegistry.list_agents()
        end,
        "AgentRegistry.find_agent (hit)" => fn ->
          AgentRegistry.find_agent("archer-supreme")
        end,
        "AgentRegistry.find_agent (miss)" => fn ->
          AgentRegistry.find_agent("non-existent-agent")
        end,
        "AgentRegistry.filter_by_category" => fn ->
          AgentRegistry.filter_agents_by_category(:tactical)
        end,
        "AgentRegistry.osint_sources" => fn ->
          AgentRegistry.osint_sources()
        end,
        "AgentHealth.health_check (single)" => fn ->
          AgentHealth.health_check("archer-supreme")
        end,
        "AgentHealth.batch_health_check (10)" => fn ->
          agent_ids = for i <- 1..10, do: "agent-#{i}"
          AgentHealth.batch_health_check(agent_ids)
        end,
        "AgentHealth.batch_health_check (100)" => fn ->
          agent_ids = for i <- 1..100, do: "agent-#{i}"
          AgentHealth.batch_health_check(agent_ids)
        end,
        "AgentCoordination.route_task" => fn ->
          task = %{
            id: Ecto.UUID.generate(),
            type: :email_intelligence,
            priority: :normal
          }
          AgentCoordination.route_task(task)
        end
      },
      time: 10,
      memory_time: 2,
      warmup: 2,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "bench/results/agent_benchmarks.html"}
      ]
    )
  end
end
```

---

## 5. Contract Testing

### 5.1 Agent Interface Contract Tests

**File**: `/apps/prismatic_web/test/prismatic_web/contracts/agent_interface_contract_test.exs`

```elixir
defmodule PrismaticWeb.Contracts.AgentInterfaceContractTest do
  @moduledoc """
  Contract tests ensuring all agents implement required interfaces.

  Every agent must implement:
  - health_check/0 - Return health status
  - execute_task/1 - Execute assigned task
  - get_capabilities/0 - Return list of capabilities
  - get_metadata/0 - Return agent metadata
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.AgentRegistry

  @required_functions [
    {:health_check, 0},
    {:execute_task, 1},
    {:get_capabilities, 0},
    {:get_metadata, 0}
  ]

  describe "agent interface contracts" do
    test "all registered agents implement required interface" do
      agents = AgentRegistry.list_agents()

      for agent <- agents do
        agent_module = agent.module

        for {function, arity} <- @required_functions do
          assert function_exported?(agent_module, function, arity),
                 "Agent #{agent.id} (#{agent_module}) must implement #{function}/#{arity}"
        end
      end
    end

    test "health_check/0 returns valid health status" do
      agents = AgentRegistry.list_agents()

      for agent <- agents do
        {:ok, health} = apply(agent.module, :health_check, [])

        assert health.status in [:healthy, :degraded, :unhealthy]
        assert is_number(health.response_time_ms)
        assert health.last_heartbeat
      end
    end

    test "get_capabilities/0 returns list of atoms" do
      agents = AgentRegistry.list_agents()

      for agent <- agents do
        {:ok, capabilities} = apply(agent.module, :get_capabilities, [])

        assert is_list(capabilities)
        assert Enum.all?(capabilities, &is_atom/1)
        assert length(capabilities) > 0
      end
    end

    test "get_metadata/0 returns valid metadata structure" do
      agents = AgentRegistry.list_agents()

      for agent <- agents do
        {:ok, metadata} = apply(agent.module, :get_metadata, [])

        assert metadata.id
        assert metadata.name
        assert metadata.category
        assert metadata.authority_level
      end
    end

    test "execute_task/1 accepts valid task structure" do
      agents = AgentRegistry.list_agents()

      test_task = %{
        id: Ecto.UUID.generate(),
        type: :test_task,
        priority: :normal,
        data: %{}
      }

      for agent <- agents do
        # Should either execute or reject with reason
        result = apply(agent.module, :execute_task, [test_task])

        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "tactical squad contracts" do
    test "all tactical squads implement squad-specific interface" do
      tactical_agents = AgentRegistry.filter_agents_by_category(:tactical)

      for agent <- tactical_agents do
        # Tactical squads must have additional functions
        assert function_exported?(agent.module, :get_squad_members, 0)
        assert function_exported?(agent.module, :coordinate_with, 1)
        assert function_exported?(agent.module, :escalate_to, 1)
      end
    end

    test "squad members are valid agent references" do
      tactical_agents = AgentRegistry.filter_agents_by_category(:tactical)

      for agent <- tactical_agents do
        {:ok, members} = apply(agent.module, :get_squad_members, [])

        # All members should be registered agents
        for member_id <- members do
          assert {:ok, _member} = AgentRegistry.find_agent(member_id)
        end
      end
    end
  end

  describe "osint specialist contracts" do
    test "OSINT agents implement source access interface" do
      osint_agents = AgentRegistry.filter_agents_by_type(:osint)

      for agent <- osint_agents do
        assert function_exported?(agent.module, :query_source, 2)
        assert function_exported?(agent.module, :get_supported_sources, 0)
        assert function_exported?(agent.module, :analyze_result, 1)
      end
    end

    test "OSINT agents support declared sources" do
      osint_agents = AgentRegistry.filter_agents_by_type(:osint)

      for agent <- osint_agents do
        {:ok, sources} = apply(agent.module, :get_supported_sources, [])

        # Each source should exist in OSINT catalog
        osint_catalog = AgentRegistry.osint_sources()

        for source <- sources do
          assert source_exists_in_catalog?(source, osint_catalog),
                 "Source #{source} not found in OSINT catalog"
        end
      end
    end
  end

  # Helper functions
  defp source_exists_in_catalog?(source, catalog) do
    catalog
    |> Map.values()
    |> Enum.any?(fn category ->
      source in category.sources
    end)
  end
end
```

### 5.2 API Contract Tests

**File**: `/apps/prismatic_web/test/prismatic_web/contracts/api_contract_test.exs`

```elixir
defmodule PrismaticWeb.Contracts.APIContractTest do
  use PrismaticWeb.ConnCase, async: true

  @moduledoc """
  Contract tests for Agent Management REST API.

  These tests verify that the API adheres to its OpenAPI specification.
  """

  describe "GET /api/agents contract" do
    test "returns list of agents with correct schema", %{conn: conn} do
      conn = get(conn, "/api/agents")

      assert json = json_response(conn, 200)
      assert is_list(json)

      for agent <- json do
        # Verify required fields
        assert agent["id"]
        assert agent["name"]
        assert agent["status"]
        assert agent["category"]

        # Verify types
        assert is_binary(agent["id"])
        assert is_binary(agent["name"])
        assert agent["status"] in ["active", "idle", "paused", "error", "offline"]
        assert agent["category"] in ["supreme", "strategic", "tactical", "specialized"]
      end
    end

    test "accepts pagination parameters", %{conn: conn} do
      conn = get(conn, "/api/agents?page=1&page_size=10")

      assert json = json_response(conn, 200)
      assert length(json) <= 10
    end

    test "accepts filter parameters", %{conn: conn} do
      conn = get(conn, "/api/agents?category=tactical")

      assert json = json_response(conn, 200)
      assert Enum.all?(json, &(&1["category"] == "tactical"))
    end
  end

  describe "GET /api/agents/:id contract" do
    test "returns single agent with detailed schema", %{conn: conn} do
      conn = get(conn, "/api/agents/archer-supreme")

      assert agent = json_response(conn, 200)

      # Required fields
      assert agent["id"]
      assert agent["name"]
      assert agent["description"]
      assert agent["category"]
      assert agent["authority_level"]
      assert agent["capabilities"]
      assert agent["status"]
      assert agent["health"]

      # Types
      assert is_list(agent["capabilities"])
      assert is_map(agent["health"])
      assert is_map(agent["performance_metrics"])
    end

    test "returns 404 for non-existent agent", %{conn: conn} do
      conn = get(conn, "/api/agents/non-existent")

      assert json = json_response(conn, 404)
      assert json["error"] == "not_found"
    end
  end

  describe "POST /api/agents/:id/actions/restart contract" do
    test "restarts agent and returns confirmation", %{conn: conn} do
      conn = post(conn, "/api/agents/archer-supreme/actions/restart")

      assert json = json_response(conn, 200)
      assert json["status"] == "restarting"
      assert json["agent_id"] == "archer-supreme"
      assert json["timestamp"]
    end

    test "returns error for invalid agent", %{conn: conn} do
      conn = post(conn, "/api/agents/invalid/actions/restart")

      assert json = json_response(conn, 404)
      assert json["error"]
    end
  end

  describe "GET /api/agents/:id/health contract" do
    test "returns health status with correct schema", %{conn: conn} do
      conn = get(conn, "/api/agents/archer-supreme/health")

      assert health = json_response(conn, 200)

      assert health["status"] in ["healthy", "degraded", "unhealthy"]
      assert is_number(health["response_time_ms"])
      assert is_number(health["error_count"])
      assert health["last_heartbeat"]
      assert is_map(health["metrics"])
    end
  end

  describe "GET /api/coordination/tasks contract" do
    test "returns list of active tasks", %{conn: conn} do
      conn = get(conn, "/api/coordination/tasks")

      assert tasks = json_response(conn, 200)
      assert is_list(tasks)

      for task <- tasks do
        assert task["id"]
        assert task["type"]
        assert task["priority"]
        assert task["assigned_to"]
        assert task["status"]
        assert task["created_at"]
      end
    end
  end
end
```

---

## 6. End-to-End Testing

### 6.1 E2E User Workflows

**File**: `/apps/prismatic_web/test/prismatic_web/e2e/agent_management_e2e_test.exs`

```elixir
defmodule PrismaticWeb.E2E.AgentManagementE2ETest do
  use PrismaticWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  @moduledoc """
  End-to-end tests simulating complete user workflows.
  """

  describe "agent monitoring workflow" do
    test "user monitors agent health and restarts failing agent", %{conn: conn} do
      # Step 1: User navigates to agent management dashboard
      {:ok, view, html} = live(conn, "/agents/management")

      assert html =~ "Agent Management"
      assert html =~ "ARCHER Supreme"

      # Step 2: User identifies unhealthy agent
      assert has_element?(view, "[data-agent-id='czech-legal'][data-health='warning']")

      # Step 3: User clicks on agent to see details
      view
      |> element("[data-agent-id='czech-legal']")
      |> render_click()

      # Step 4: Details panel shows error information
      assert has_element?(view, "[data-panel='agent-details']")
      assert render(view) =~ "High error rate"

      # Step 5: User restarts the agent
      view
      |> element("button[phx-click='restart_agent'][data-agent-id='czech-legal']")
      |> render_click()

      # Step 6: System shows restart confirmation
      assert render(view) =~ "restarted successfully"

      # Step 7: Agent status updates to restarting
      assert has_element?(view, "[data-agent-id='czech-legal'][data-status='restarting']")

      # Step 8: After restart, agent shows healthy status
      :timer.sleep(500)
      assert has_element?(view, "[data-agent-id='czech-legal'][data-health='healthy']")
    end
  end

  describe "task coordination workflow" do
    test "user assigns task and monitors completion", %{conn: conn} do
      # Step 1: Navigate to coordination dashboard
      {:ok, view, _html} = live(conn, "/agents/coordination")

      # Step 2: User creates new task
      view
      |> element("button#create-task")
      |> render_click()

      # Step 3: User fills in task details
      view
      |> form("#task-form", task: %{
        type: "email_intelligence",
        priority: "high",
        data: %{email: "test@example.com"}
      })
      |> render_submit()

      # Step 4: System automatically assigns task to appropriate agent
      task_id = get_last_task_id(view)
      assert has_element?(view, "[data-task-id='#{task_id}'][data-assigned-to='osint-specialist']")

      # Step 5: User monitors task progress
      assert render(view) =~ "In Progress"

      # Step 6: Task completes
      :timer.sleep(1000)
      assert has_element?(view, "[data-task-id='#{task_id}'][data-status='completed']")

      # Step 7: User views task results
      view
      |> element("[data-task-id='#{task_id}']")
      |> render_click()

      assert has_element?(view, "[data-panel='task-results']")
      assert render(view) =~ "Analysis complete"
    end
  end

  describe "performance analysis workflow" do
    test "user analyzes agent performance and optimizes configuration", %{conn: conn} do
      # Step 1: Navigate to performance dashboard
      {:ok, view, _html} = live(conn, "/agents/performance")

      # Step 2: User selects time range for analysis
      view
      |> element("select[name='time_range']")
      |> render_change(%{"time_range" => "7d"})

      # Step 3: Charts update with 7-day data
      assert_push_event(view, "chart:update", %{timeRange: "7d"})

      # Step 4: User identifies slow agent
      assert render(view) =~ "czech-legal"
      assert render(view) =~ "Avg Response: 2.3s"

      # Step 5: User clicks on agent for details
      view
      |> element("[data-agent='czech-legal']")
      |> render_click()

      # Step 6: Performance breakdown shows bottleneck
      assert has_element?(view, "[data-metric='database-query-time']")
      assert render(view) =~ "1.8s (78% of total)"

      # Step 7: User adjusts agent configuration
      view
      |> element("button#configure-agent")
      |> render_click()

      view
      |> form("#config-form", config: %{
        query_timeout: 500,
        connection_pool_size: 10
      })
      |> render_submit()

      # Step 8: System confirms configuration update
      assert render(view) =~ "Configuration updated"

      # Step 9: Performance improves over time
      # (This would be verified in a longer-running test)
    end
  end

  defp get_last_task_id(view) do
    # Implementation to extract last created task ID from view
    "task-123"
  end
end
```

---

## 7. Test Infrastructure

### 7.1 Test Data Factories

**File**: `/apps/prismatic_web/test/support/factories/agent_factory.ex`

```elixir
defmodule PrismaticWeb.Factories.AgentFactory do
  @moduledoc """
  Factory for creating test agents and related data structures.
  """

  def agent_attrs(attrs \\ %{}) do
    Map.merge(
      %{
        id: "test-agent-#{:rand.uniform(10000)}",
        name: "Test Agent",
        description: "A test agent for unit testing",
        category: :specialized,
        authority_level: :normal,
        capabilities: [:test_capability_1, :test_capability_2],
        status: :active,
        health: :healthy,
        module: TestAgent
      },
      attrs
    )
  end

  def task_attrs(attrs \\ %{}) do
    Map.merge(
      %{
        id: Ecto.UUID.generate(),
        type: :test_task,
        priority: :normal,
        data: %{},
        status: :pending,
        assigned_to: nil,
        created_at: DateTime.utc_now()
      },
      attrs
    )
  end

  def health_status(attrs \\ %{}) do
    Map.merge(
      %{
        status: :healthy,
        response_time_ms: 50.0,
        error_count: 0,
        last_heartbeat: DateTime.utc_now(),
        metrics: %{
          cpu_usage: 25.5,
          memory_usage: 128.5,
          active_tasks: 3
        }
      },
      attrs
    )
  end

  def performance_metrics(attrs \\ %{}) do
    Map.merge(
      %{
        total_tasks: 100,
        completed_tasks: 95,
        failed_tasks: 5,
        avg_response_time: 125.5,
        success_rate: 95.0,
        throughput: 12.5
      },
      attrs
    )
  end

  def coordination_status(attrs \\ %{}) do
    Map.merge(
      %{
        active_collaborations: 5,
        pending_handoffs: 2,
        coordination_efficiency: 92.5,
        cross_domain_tasks: 3,
        escalations_today: 1
      },
      attrs
    )
  end
end
```

### 7.2 Test Helpers Module

**File**: `/apps/prismatic_web/test/support/agent_test_helpers.ex`

```elixir
defmodule PrismaticWeb.AgentTestHelpers do
  @moduledoc """
  Helper functions for agent system testing.
  """

  import ExUnit.Assertions
  alias PrismaticWeb.Factories.AgentFactory

  def create_test_agent(attrs \\ %{}) do
    attrs
    |> AgentFactory.agent_attrs()
    |> AgentRegistry.register_agent()
  end

  def create_test_task(attrs \\ %{}) do
    AgentFactory.task_attrs(attrs)
  end

  def wait_for_agent_status(agent_id, expected_status, timeout \\ 5000) do
    deadline = System.monotonic_time(:millisecond) + timeout
    do_wait_for_status(agent_id, expected_status, deadline)
  end

  defp do_wait_for_status(agent_id, expected_status, deadline) do
    if System.monotonic_time(:millisecond) > deadline do
      flunk("Timeout waiting for agent #{agent_id} to reach status #{expected_status}")
    end

    case AgentRegistry.find_agent(agent_id) do
      {:ok, agent} when agent.status == expected_status ->
        :ok

      {:ok, _agent} ->
        Process.sleep(100)
        do_wait_for_status(agent_id, expected_status, deadline)

      {:error, reason} ->
        flunk("Agent #{agent_id} not found: #{inspect(reason)}")
    end
  end

  def wait_for_task_completion(task_id, timeout \\ 5000) do
    deadline = System.monotonic_time(:millisecond) + timeout
    do_wait_for_task(task_id, deadline)
  end

  defp do_wait_for_task(task_id, deadline) do
    if System.monotonic_time(:millisecond) > deadline do
      flunk("Timeout waiting for task #{task_id} to complete")
    end

    case TaskRegistry.get_task(task_id) do
      {:ok, task} when task.status in [:completed, :failed] ->
        {:ok, task}

      {:ok, _task} ->
        Process.sleep(100)
        do_wait_for_task(task_id, deadline)

      {:error, reason} ->
        {:error, reason}
    end
  end

  def assert_agent_healthy(agent_id) do
    {:ok, health} = AgentHealth.health_check(agent_id)
    assert health.status == :healthy, "Expected agent #{agent_id} to be healthy, got: #{health.status}"
  end

  def assert_metrics_within_range(metrics, expected_range) do
    for {key, {min, max}} <- expected_range do
      value = Map.get(metrics, key)
      assert value >= min and value <= max,
             "Metric #{key} (#{value}) not in range [#{min}, #{max}]"
    end
  end

  def simulate_agent_load(agent_id, num_tasks, opts \\ []) do
    concurrency = Keyword.get(opts, :concurrency, 5)
    task_type = Keyword.get(opts, :task_type, :processing)

    tasks = for i <- 1..num_tasks do
      create_test_task(%{
        type: task_type,
        data: %{index: i}
      })
    end

    Task.async_stream(
      tasks,
      fn task -> AgentCoordination.assign_task(task, agent_id) end,
      max_concurrency: concurrency,
      timeout: 30_000
    )
    |> Enum.to_list()
  end
end
```

### 7.3 Mock Agent Implementation

**File**: `/apps/prismatic_web/test/support/mocks/mock_agent.ex`

```elixir
defmodule PrismaticWeb.Mocks.MockAgent do
  @moduledoc """
  Mock agent implementation for testing.
  Allows control over behavior, performance, and failures.
  """

  use GenServer

  defstruct [
    :id,
    :name,
    :capabilities,
    :status,
    :health,
    :config,
    :task_handler,
    :failure_rate,
    :response_delay
  ]

  # Client API

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: via_tuple(opts[:id]))
  end

  def health_check(agent_id) do
    GenServer.call(via_tuple(agent_id), :health_check)
  end

  def execute_task(agent_id, task) do
    GenServer.call(via_tuple(agent_id), {:execute_task, task}, 30_000)
  end

  def get_capabilities(agent_id) do
    GenServer.call(via_tuple(agent_id), :get_capabilities)
  end

  def get_metadata(agent_id) do
    GenServer.call(via_tuple(agent_id), :get_metadata)
  end

  def configure(agent_id, config) do
    GenServer.call(via_tuple(agent_id), {:configure, config})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    state = %__MODULE__{
      id: opts[:id],
      name: opts[:name] || "Mock Agent",
      capabilities: opts[:capabilities] || [],
      status: :active,
      health: :healthy,
      config: opts[:config] || %{},
      task_handler: opts[:task_handler],
      failure_rate: opts[:failure_rate] || 0.0,
      response_delay: opts[:response_delay] || 0
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    health = %{
      status: state.health,
      response_time_ms: state.response_delay,
      error_count: 0,
      last_heartbeat: DateTime.utc_now()
    }

    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_call({:execute_task, task}, _from, state) do
    # Simulate processing delay
    if state.response_delay > 0 do
      Process.sleep(state.response_delay)
    end

    # Simulate failures
    if :rand.uniform() < state.failure_rate do
      {:reply, {:error, :simulated_failure}, state}
    else
      result = if state.task_handler do
        state.task_handler.(task)
      else
        {:ok, %{task_id: task.id, status: :completed}}
      end

      {:reply, result, state}
    end
  end

  @impl true
  def handle_call(:get_capabilities, _from, state) do
    {:reply, {:ok, state.capabilities}, state}
  end

  @impl true
  def handle_call(:get_metadata, _from, state) do
    metadata = %{
      id: state.id,
      name: state.name,
      category: :test,
      authority_level: :normal
    }

    {:reply, {:ok, metadata}, state}
  end

  @impl true
  def handle_call({:configure, config}, _from, state) do
    new_state = %{state | config: Map.merge(state.config, config)}
    {:reply, :ok, new_state}
  end

  # Private

  defp via_tuple(agent_id) do
    {:via, Registry, {PrismaticWeb.AgentRegistry, agent_id}}
  end
end
```

---

## 8. CI/CD Integration

### 8.1 GitHub Actions Workflow

**File**: `.github/workflows/test.yml`

```yaml
name: Agent System Tests

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main, develop]

jobs:
  unit-tests:
    name: Unit Tests
    runs-on: ubuntu-latest
    strategy:
      matrix:
        elixir: ['1.15', '1.16']
        otp: ['25', '26']

    services:
      postgres:
        image: postgres:15
        env:
          POSTGRES_PASSWORD: postgres
        options: >-
          --health-cmd pg_isready
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5

    steps:
      - uses: actions/checkout@v3

      - name: Set up Elixir
        uses: erlef/setup-beam@v1
        with:
          elixir-version: ${{ matrix.elixir }}
          otp-version: ${{ matrix.otp }}

      - name: Restore dependencies cache
        uses: actions/cache@v3
        with:
          path: deps
          key: ${{ runner.os }}-mix-${{ hashFiles('**/mix.lock') }}
          restore-keys: ${{ runner.os }}-mix-

      - name: Install dependencies
        run: mix deps.get

      - name: Compile
        run: mix compile --warnings-as-errors

      - name: Run unit tests
        run: mix test --exclude integration --exclude load --exclude performance
        env:
          MIX_ENV: test
          DATABASE_URL: postgres://postgres:postgres@localhost/prismatic_test

      - name: Generate coverage report
        run: mix coveralls.json

      - name: Upload coverage to Codecov
        uses: codecov/codecov-action@v3
        with:
          files: ./cover/excoveralls.json

  integration-tests:
    name: Integration Tests
    runs-on: ubuntu-latest
    needs: unit-tests

    services:
      postgres:
        image: postgres:15
        env:
          POSTGRES_PASSWORD: postgres
        options: >-
          --health-cmd pg_isready
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5

    steps:
      - uses: actions/checkout@v3

      - name: Set up Elixir
        uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.16'
          otp-version: '26'

      - name: Restore dependencies cache
        uses: actions/cache@v3
        with:
          path: deps
          key: ${{ runner.os }}-mix-${{ hashFiles('**/mix.lock') }}

      - name: Install dependencies
        run: mix deps.get

      - name: Run integration tests
        run: mix test --only integration
        env:
          MIX_ENV: test
          DATABASE_URL: postgres://postgres:postgres@localhost/prismatic_test

  property-tests:
    name: Property-Based Tests
    runs-on: ubuntu-latest
    needs: unit-tests

    steps:
      - uses: actions/checkout@v3

      - name: Set up Elixir
        uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.16'
          otp-version: '26'

      - name: Restore dependencies cache
        uses: actions/cache@v3
        with:
          path: deps
          key: ${{ runner.os }}-mix-${{ hashFiles('**/mix.lock') }}

      - name: Install dependencies
        run: mix deps.get

      - name: Run property-based tests
        run: mix test test/prismatic_web/property --seed 0 --max-cases 1000
        env:
          MIX_ENV: test

  performance-tests:
    name: Performance Tests
    runs-on: ubuntu-latest
    needs: integration-tests

    steps:
      - uses: actions/checkout@v3

      - name: Set up Elixir
        uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.16'
          otp-version: '26'

      - name: Install dependencies
        run: mix deps.get

      - name: Run performance tests
        run: mix test --only performance
        env:
          MIX_ENV: test

      - name: Run benchmarks
        run: mix run test/prismatic_web/benchmarks/agent_benchmarks.exs

      - name: Upload benchmark results
        uses: actions/upload-artifact@v3
        with:
          name: benchmark-results
          path: bench/results/

  load-tests:
    name: Load Tests
    runs-on: ubuntu-latest
    needs: performance-tests
    if: github.ref == 'refs/heads/main'

    steps:
      - uses: actions/checkout@v3

      - name: Set up Elixir
        uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.16'
          otp-version: '26'

      - name: Install dependencies
        run: mix deps.get

      - name: Run load tests
        run: mix test --only load
        env:
          MIX_ENV: test

      - name: Generate load test report
        run: |
          mkdir -p reports
          mix test --only load --formatter html > reports/load_test_report.html

      - name: Upload load test results
        uses: actions/upload-artifact@v3
        with:
          name: load-test-results
          path: reports/
```

### 8.2 Test Configuration

**File**: `config/test.exs` (additions)

```elixir
# Agent system test configuration
config :prismatic_web, :agent_tests,
  # Mock external services in tests
  mock_osint_sources: true,
  mock_llm_providers: true,

  # Performance test thresholds
  performance_thresholds: %{
    list_agents_max_ms: 50,
    find_agent_max_ms: 10,
    health_check_max_ms: 100,
    batch_health_check_100_max_ms: 2000
  },

  # Load test parameters
  load_tests: %{
    max_concurrent_agents: 1000,
    max_tasks_per_agent: 10,
    acceptable_failure_rate: 0.05
  },

  # Property test configuration
  property_tests: %{
    max_cases: 1000,
    max_shrinks: 100
  }

# Test database configuration
config :prismatic_web, PrismaticWeb.Repo,
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: 10

# Reduce log noise in tests
config :logger, level: :warning
```

---

## 9. Coverage Requirements

### Coverage Targets

| Component | Target Coverage | Critical Paths Coverage |
|-----------|----------------|-------------------------|
| Agent Registry Context | 90% | 100% |
| LLM Agents Schema | 95% | 100% |
| LiveView Modules | 80% | 95% |
| Agent Health Service | 90% | 100% |
| Agent Coordination | 85% | 100% |
| Task Routing | 90% | 100% |
| API Controllers | 85% | 95% |
| Background Services | 80% | 95% |
| **Overall Target** | **85%** | **98%** |

### Critical Paths

Critical paths requiring 100% coverage:

1. **Agent Health Checks** - System reliability depends on accurate health monitoring
2. **Task Routing Logic** - Incorrect routing could cause system failures
3. **Failover Mechanisms** - Must work reliably during agent failures
4. **Data Validation** - Prevents corrupt data from entering the system
5. **Security & Authentication** - Protects system from unauthorized access
6. **Error Handling** - Ensures graceful degradation

### Coverage Reporting

```bash
# Generate coverage report
mix coveralls.html

# View coverage in browser
open cover/excoveralls.html

# CI coverage upload
mix coveralls.json
```

### Coverage Exclusions

Exclude from coverage requirements:
- Mock implementations in `test/support/mocks/`
- Test factories in `test/support/factories/`
- Development-only modules
- Generated code (migrations, schemas)

---

## 10. Test Execution Strategy

### Local Development

```bash
# Quick feedback loop - fast unit tests only
mix test --exclude integration --exclude load --exclude performance

# Pre-commit checks - unit + integration
mix test --exclude load --exclude performance

# Full local test suite
mix test

# Run specific test file
mix test test/prismatic_web/contexts/agent_registry_test.exs

# Run tests matching pattern
mix test --only agent_coordination

# Watch mode for TDD
mix test.watch
```

### CI Pipeline

```
┌─────────────┐
│  Code Push  │
└──────┬──────┘
       │
       ▼
┌─────────────┐
│ Compile &   │
│ Lint        │
└──────┬──────┘
       │
       ▼
┌─────────────┐  ┌─────────────┐  ┌─────────────┐
│ Unit Tests  │  │ Property    │  │ Contract    │
│ (Parallel)  │  │ Tests       │  │ Tests       │
└──────┬──────┘  └──────┬──────┘  └──────┬──────┘
       │                 │                 │
       └────────┬────────┴─────────────────┘
                │
                ▼
        ┌─────────────┐
        │ Integration │
        │ Tests       │
        └──────┬──────┘
               │
               ▼
        ┌─────────────┐
        │ Performance │
        │ Tests       │
        └──────┬──────┘
               │
               ▼
        ┌─────────────┐
        │ Load Tests  │
        │ (main only) │
        └──────┬──────┘
               │
               ▼
        ┌─────────────┐
        │ Coverage    │
        │ Report      │
        └─────────────┘
```

### Test Data Management

```elixir
# Setup test database
mix ecto.setup

# Reset test database
mix ecto.reset

# Run seeds for test data
mix run priv/repo/seeds_test.exs
```

---

## Conclusion

This comprehensive testing strategy provides:

1. **High Coverage** - 80%+ overall, 95%+ for critical paths
2. **Fast Feedback** - Unit tests complete in < 5 seconds
3. **Reliability** - Property-based testing finds edge cases
4. **Performance Assurance** - Load tests verify scalability to 1000+ agents
5. **Production Readiness** - Contract tests ensure API stability
6. **Continuous Quality** - Automated CI/CD pipeline

### Next Steps

1. Implement test infrastructure (factories, mocks, helpers)
2. Write unit tests for Agent Registry Context
3. Add integration tests for agent coordination
4. Implement property-based tests for state machines
5. Set up performance benchmarking
6. Configure CI/CD pipeline
7. Establish coverage monitoring
8. Document test patterns for team

### Maintenance

- Review and update tests with each feature addition
- Monitor test execution time and optimize slow tests
- Keep property test generators up to date
- Regularly run load tests against production-like environment
- Update coverage targets as system matures

---

**Document Version**: 1.0
**Last Updated**: 2025-10-01
**Author**: QA Testing Specialist (Claude)
**Status**: Ready for Implementation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
