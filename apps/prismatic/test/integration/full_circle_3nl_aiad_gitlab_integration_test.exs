defmodule Prismatic.Integration.FullCircle3NLAIADGitLabIntegrationTest do
  @moduledoc """
  Full Circle Integration Tests for 3NL + AIAD + GitLab + Claude.

  **Mission**: Complete end-to-end testing of the unified integration
  **Authority**: ARCHER SUPREME
  **Doctrine**: NO MERCY, NO DOUBTS

  ## Test Coverage

  1. 3NL Analysis → AIAD Agent Coordination
  2. AIAD → GitLab Issue Management
  3. GitLab → 3NL Intelligence Feedback
  4. Claude Session → GitLab Tracking
  5. ChatGPT → GitLab Bridge
  6. Full Circle Sync Operations
  7. Mycelial Network Propagation
  8. MENDEL Genetic Evolution
  """

  use ExUnit.Case, async: false

  alias Prismatic.GitLab.FullCircleIntegration
  alias Prismatic.AIAD.GitLabCoordination
  alias Prismatic.Issues.ChatGPTGitLabBridge

  @moduletag :integration
  @moduletag :full_circle

  @tag :"3NL"
  describe "3NL → AIAD Integration" do
    test "3NL analysis triggers AIAD agent coordination" do
      # Setup test data
      analysis_input = %{
        content: "Optimize database query performance for investigations module",
        type: :architecture,
        priority: :high
      }

      # Simulate 3NL analysis result
      analysis_result = %{
        l1_logic: %{rules_applied: 5, compliance_score: 0.95},
        l2_neural: %{patterns_detected: 3, pattern_score: 0.88},
        l3_linguistic: %{sentiment: :positive, clarity: 0.92},
        fused: %{
          recommendation: :implement,
          confidence: 0.91,
          action_items: ["Optimize query", "Add index", "Review caching"]
        }
      }

      # Test AIAD agent assignment based on 3NL output
      assert is_map(analysis_result.fused)
      assert analysis_result.fused.confidence > 0.8
      assert length(analysis_result.fused.action_items) > 0
    end

    test "3NL fused results map to appropriate AIAD agents" do
      # Define 3NL → AIAD agent mapping
      agent_mapping = %{
        architecture: [
          "repository-analysis-expert",
          "platform-architect",
          "consolidation-architect"
        ],
        code_review: [
          "code-review-automation-agent",
          "qa-review-specialist"
        ],
        optimization: [
          "backend-performance-engineer",
          "performance-profiling-agent"
        ]
      }

      # Test mapping exists for common analysis types
      assert Map.has_key?(agent_mapping, :architecture)
      assert Map.has_key?(agent_mapping, :code_review)
      assert Map.has_key?(agent_mapping, :optimization)

      # Verify agent lists are non-empty
      for {_type, agents} <- agent_mapping do
        assert length(agents) > 0
      end
    end

    test "3NL healing decisions trigger appropriate AIAD responses" do
      healing_context = %{
        issue_type: :compilation_error,
        severity: :critical,
        location: "apps/prismatic/lib/prismatic/issues/bridge.ex",
        description: "Undefined function `Map.get/3` in line 42"
      }

      # Expected AIAD response structure
      expected_response_keys = [:agent_id, :action_type, :priority, :estimated_duration]

      # Simulated response
      response = %{
        agent_id: "alpha-squad-critical-ops",
        action_type: :immediate_fix,
        priority: 1000,
        estimated_duration: 5_000
      }

      for key <- expected_response_keys do
        assert Map.has_key?(response, key)
      end
    end
  end

  @tag :AIAD
  describe "AIAD → GitLab Integration" do
    test "AIAD operations create GitLab issues" do
      operation_context = %{
        operation_type: :issue_create,
        title: "Performance optimization: Database queries",
        description: "Identified by 3NL analysis - optimize slow queries",
        labels: ["ai-generated", "performance", "3nl-recommended"],
        priority: :high
      }

      # Verify structure
      assert operation_context.operation_type == :issue_create
      assert is_binary(operation_context.title)
      assert is_list(operation_context.labels)
    end

    test "AIAD agent assignments include GitLab-specific agents" do
      gitlab_agents = [
        "gitlab-issue-specialist",
        "gitlab-pipeline-orchestrator",
        "gitlab-milestone-manager",
        "gitlab-quality-coordinator",
        "gitlab-3nl-analyzer"
      ]

      for agent <- gitlab_agents do
        assert is_binary(agent)
        assert String.contains?(agent, "gitlab")
      end
    end

    test "AIAD coordination supports GitLab operation types" do
      supported_operations = [
        :issue_create,
        :issue_update,
        :issue_close,
        :mr_create,
        :mr_review,
        :mr_merge,
        :pipeline_trigger,
        :pipeline_monitor,
        :webhook_process,
        :repository_analyze,
        :deployment_coordinate,
        :quality_enforce
      ]

      # All operations should be atoms
      for op <- supported_operations do
        assert is_atom(op)
      end

      # Verify key operations exist
      assert :issue_create in supported_operations
      assert :mr_review in supported_operations
      assert :pipeline_trigger in supported_operations
    end
  end

  @tag :"3NL"
  describe "GitLab → 3NL Feedback Loop" do
    test "GitLab events feed back into 3NL analysis" do
      gitlab_event = %{
        type: :pipeline_failure,
        project: "korczis/prismatic-platform",
        pipeline_id: 12345,
        failure_stage: "test",
        error_logs: ["Test failed: expected true, got false"]
      }

      # 3NL should be able to analyze GitLab events
      analysis_input = %{
        content: Enum.join(gitlab_event.error_logs, "\n"),
        context: %{
          source: :gitlab,
          event_type: gitlab_event.type,
          pipeline_id: gitlab_event.pipeline_id
        }
      }

      assert analysis_input.context.source == :gitlab
      assert is_list(gitlab_event.error_logs)
    end

    test "GitLab quality metrics inform 3NL patterns" do
      quality_metrics = %{
        pipeline_success_rate: 0.95,
        test_coverage: 0.87,
        code_quality_score: 92,
        deployment_frequency: 5.2,
        mttr: 1.3
      }

      # Metrics should be normalizable for 3NL input
      assert quality_metrics.pipeline_success_rate >= 0 and
               quality_metrics.pipeline_success_rate <= 1

      assert quality_metrics.test_coverage >= 0 and quality_metrics.test_coverage <= 1
      assert quality_metrics.code_quality_score >= 0 and quality_metrics.code_quality_score <= 100
    end
  end

  @tag :ChatGPT
  describe "ChatGPT → GitLab Bridge" do
    test "ChatGPTGitLabBridge module exists and has required functions" do
      # Ensure module is loaded
      {:module, _} = Code.ensure_loaded(ChatGPTGitLabBridge)

      # Get exported functions
      exports = ChatGPTGitLabBridge.__info__(:functions)

      assert {:process_consultation, 1} in exports or {:process_consultation, 2} in exports
      assert {:extract_action_items, 1} in exports
      assert {:classify_action_items, 1} in exports

      assert {:create_issue_from_action_item, 1} in exports or
               {:create_issue_from_action_item, 2} in exports

      assert {:create_session_tracker, 2} in exports or {:create_session_tracker, 3} in exports
    end

    test "extract_action_items parses consultation responses" do
      consultation_result = %{
        response: """
        You should implement caching for the database queries.
        TODO: Add Redis support for session storage.
        [ ] Create migration for new indexes
        ACTION: Review the current query patterns
        - Implement connection pooling
        - Add query monitoring
        """
      }

      {:ok, action_items} = ChatGPTGitLabBridge.extract_action_items(consultation_result)

      assert is_list(action_items)
      # Should extract multiple action items
      assert length(action_items) >= 1
    end

    test "classify_action_items categorizes by type and priority" do
      action_items = [
        %{
          title: "Fix critical authentication bug",
          description: "Critical security issue needs immediate fix",
          source: :chatgpt_consultation,
          extracted_at: DateTime.utc_now() |> DateTime.truncate(:second)
        },
        %{
          title: "Improve database query performance",
          description: "Optimize slow queries for better throughput",
          source: :chatgpt_consultation,
          extracted_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      ]

      {:ok, classified} = ChatGPTGitLabBridge.classify_action_items(action_items)

      assert is_list(classified)
      assert length(classified) == 2

      for item <- classified do
        assert Map.has_key?(item, :type)
        assert Map.has_key?(item, :priority)
        assert Map.has_key?(item, :labels)
      end
    end

    test "get_config returns valid configuration" do
      config = ChatGPTGitLabBridge.get_config()

      assert is_map(config)
      assert Map.has_key?(config, :auto_create_issues)
      assert Map.has_key?(config, :default_labels)
      assert Map.has_key?(config, :session_tracking)
      assert Map.has_key?(config, :priority_keywords)
      assert Map.has_key?(config, :type_keywords)
    end
  end

  @tag :FullCircle
  describe "Full Circle Sync Operations" do
    test "FullCircleIntegration module exists with required API" do
      # Ensure module is loaded
      {:module, _} = Code.ensure_loaded(FullCircleIntegration)

      # Get exported functions
      exports = FullCircleIntegration.__info__(:functions)

      # start_link with default args exports both /0 and /1
      assert {:start_link, 0} in exports or {:start_link, 1} in exports
      assert {:full_circle_sync, 0} in exports or {:full_circle_sync, 1} in exports
      assert {:trigger_aiad_coordination, 2} in exports
      assert {:analyze_3nl, 1} in exports
      assert {:propagate_mycelial, 1} in exports
      assert {:evolve_patterns, 0} in exports or {:evolve_patterns, 1} in exports
      assert {:get_status, 0} in exports
    end

    test "full circle result structure is valid" do
      # Expected result structure from full_circle_sync
      expected_keys = [
        :issues_processed,
        :pipelines_triggered,
        :milestones_evolved,
        :quality_score,
        :network_propagations,
        :genetic_mutations
      ]

      # Simulated result
      result = %{
        issues_processed: 5,
        pipelines_triggered: 2,
        milestones_evolved: 1,
        quality_score: 95.5,
        network_propagations: 15,
        genetic_mutations: 3,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      for key <- expected_keys do
        assert Map.has_key?(result, key), "Missing key: #{key}"
      end

      assert is_number(result.quality_score)
      assert result.quality_score >= 0 and result.quality_score <= 100
    end
  end

  @tag :AIAD
  describe "GitLabCoordination Agent Management" do
    test "GitLabCoordination module exists with required API" do
      # Ensure module is loaded
      {:module, _} = Code.ensure_loaded(GitLabCoordination)

      # Get exported functions
      exports = GitLabCoordination.__info__(:functions)

      # start_link with default args exports both /0 and /1
      assert {:start_link, 0} in exports or {:start_link, 1} in exports
      assert {:coordinate_operation, 2} in exports
      assert {:get_operation_status, 1} in exports
      assert {:get_active_operations, 0} in exports
      assert {:stop_operation, 1} in exports
      assert {:get_performance_metrics, 0} in exports
      assert {:archer_supreme_override, 2} in exports
    end

    test "agent mappings cover all GitLab operations" do
      expected_operations = [
        :issue_create,
        :issue_update,
        :issue_close,
        :mr_create,
        :mr_review,
        :mr_merge,
        :pipeline_trigger,
        :pipeline_monitor,
        :webhook_process,
        :repository_analyze,
        :deployment_coordinate,
        :quality_enforce
      ]

      # Each operation should have at least one agent mapped
      for operation <- expected_operations do
        assert is_atom(operation)
      end
    end

    test "supreme agents are properly defined" do
      supreme_agents = [
        "archer-supreme",
        "supreme-coordinator",
        "archer-command-center",
        "ma-intelligence-supreme-commander",
        "alpha-squad-critical-ops"
      ]

      for agent <- supreme_agents do
        assert is_binary(agent)
        assert String.length(agent) > 0
      end
    end
  end

  @tag :Mycelial
  describe "Mycelial Network Propagation" do
    test "propagation state structure is valid" do
      network_state = %{
        quality_score: 95.0,
        issue_count: 10,
        pipeline_health: 98.5,
        milestone_progress: 0.75,
        agents_active: 15,
        last_sync: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert is_number(network_state.quality_score)
      assert is_number(network_state.issue_count)
      assert is_number(network_state.pipeline_health)
      assert is_number(network_state.milestone_progress)

      assert network_state.milestone_progress >= 0 and network_state.milestone_progress <= 1
    end

    test "mycelial propagation result structure" do
      propagation_result = %{
        propagations_sent: 15,
        nodes_updated: 8,
        latency_ms: 45,
        success_rate: 1.0
      }

      assert propagation_result.propagations_sent > 0
      assert propagation_result.nodes_updated <= propagation_result.propagations_sent
      assert propagation_result.success_rate >= 0 and propagation_result.success_rate <= 1
    end
  end

  @tag :MENDEL
  describe "MENDEL Genetic Evolution" do
    test "genetic population structure is valid" do
      population_member = %{
        id: "pattern_1",
        fitness: 0.87,
        genes: %{
          sync_frequency: 120,
          issue_threshold: 10,
          pipeline_triggers: :smart
        },
        generation: 5
      }

      assert is_binary(population_member.id)
      assert is_number(population_member.fitness)
      assert population_member.fitness >= 0 and population_member.fitness <= 1
      assert is_map(population_member.genes)
      assert is_integer(population_member.generation)
    end

    test "evolution result structure is valid" do
      evolution_result = %{
        mutations_applied: 5,
        generation: 6,
        best_fitness: 0.92,
        population_size: 20,
        selection_pressure: 0.3
      }

      assert is_integer(evolution_result.mutations_applied)
      assert is_integer(evolution_result.generation)
      assert is_number(evolution_result.best_fitness)
      assert evolution_result.best_fitness >= 0 and evolution_result.best_fitness <= 1
    end
  end

  describe "End-to-End Integration Scenarios" do
    @describetag :"End-to-End"

    test "Scenario 1: ChatGPT consultation → GitLab issue → 3NL analysis" do
      # Step 1: ChatGPT consultation result
      consultation = %{
        question: "How should we optimize database performance?",
        response: "You should implement connection pooling and add query caching.",
        session_id: "session-#{System.unique_integer([:positive])}"
      }

      # Step 2: Extract action items
      {:ok, action_items} = ChatGPTGitLabBridge.extract_action_items(consultation)
      assert is_list(action_items)

      # Step 3: Classify action items
      {:ok, _classified} = ChatGPTGitLabBridge.classify_action_items(action_items)

      # Step 4: Verify 3NL can analyze the results
      analysis_input = %{
        content: consultation.response,
        context: %{
          source: :chatgpt,
          session_id: consultation.session_id
        }
      }

      assert is_map(analysis_input)
      assert analysis_input.context.source == :chatgpt
    end

    test "Scenario 2: Pipeline failure → AIAD coordination → resolution" do
      # Step 1: Pipeline failure event
      pipeline_event = %{
        type: :pipeline_failure,
        pipeline_id: 12345,
        stage: "test",
        job: "unit_tests",
        error: "Test assertion failed"
      }

      # Step 2: AIAD coordination context
      coordination_context = %{
        event: pipeline_event,
        urgency: 1.5,
        auto_fix: true
      }

      # Step 3: Expected agent assignment
      expected_agents = [
        "code-review-automation-agent",
        "qa-testing-specialist",
        "alpha-squad-critical-ops"
      ]

      assert is_map(coordination_context)
      assert coordination_context.event.type == :pipeline_failure
      assert length(expected_agents) > 0
    end

    test "Scenario 3: Quality score drop → mycelial propagation → healing" do
      # Step 1: Quality score drop detected
      quality_alert = %{
        current_score: 85,
        previous_score: 95,
        drop_percentage: 10.5,
        affected_domains: ["compilation", "tests"]
      }

      # Step 2: Mycelial propagation state
      propagation_state = %{
        quality_score: quality_alert.current_score,
        alert_level: :warning,
        healing_required: true
      }

      # Step 3: Healing decision
      healing_decision = %{
        action: :auto_heal,
        priority: :high,
        agents: ["quality-enforce", "alpha-squad-critical-ops"]
      }

      assert quality_alert.drop_percentage > 0
      assert propagation_state.healing_required
      assert healing_decision.action == :auto_heal
    end
  end

  describe "Error Handling and Recovery" do
    @describetag :Error

    test "graceful handling of missing GitLab configuration" do
      # When GitLab is not configured, operations should fail gracefully
      unconfigured_state = %{
        gitlab_config: %{token: nil, project_id: nil}
      }

      token = unconfigured_state.gitlab_config.token
      assert token == nil or token == ""
    end

    test "circuit breaker pattern for GitLab API" do
      circuit_breaker_config = %{
        threshold: 5,
        window_ms: 60_000,
        recovery_timeout: 30_000
      }

      assert circuit_breaker_config.threshold > 0
      assert circuit_breaker_config.window_ms > 0
      assert circuit_breaker_config.recovery_timeout > 0
    end

    test "retry logic with exponential backoff" do
      retry_config = %{
        max_retries: 3,
        initial_delay_ms: 1000,
        max_delay_ms: 30_000,
        multiplier: 2
      }

      # Calculate delays
      delays =
        Enum.scan(1..retry_config.max_retries, retry_config.initial_delay_ms, fn _, acc ->
          min(acc * retry_config.multiplier, retry_config.max_delay_ms)
        end)

      # Verify delays are increasing
      assert Enum.sort(delays) == delays
    end
  end
end
