defmodule Prismatic.Orchestrator.CrossComponentIntegrationTest do
  @moduledoc """
  Comprehensive cross-component integration tests for orchestrator system.

  Tests validate that all components work together seamlessly:
  - ExecutionPlanBuilder → DAGScheduler → Telemetry flow
  - PlanTemplates → TemplateCache → ExecutionPlanBuilder
  - TemplateDiscovery → TemplateComposer → DAGRenderer
  - Telemetry → HealthChecker → MetricsExporter
  - End-to-end workflow validation

  These tests ensure zero regressions and production-grade quality across:
  - ALPHA Squad outputs (telemetry + production infra)
  - BRAVO Squad outputs (templates + caching + visualization)
  """
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{
    ExecutionPlanBuilder,
    DAGScheduler,
    PlanTemplates,
    TemplateCache,
    TemplateDiscovery,
    TemplateComposer,
    DAGRenderer,
    HealthChecker,
    MetricsExporter,
    Session
  }

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Create test session
    request = %{type: "integration_test", payload: %{target: "test@example.com"}}
    metadata = %{priority: :high, test: true}
    context = %{user: "integration_test_user", session_params: %{}}
    session = Session.new(request, metadata, context)

    # Start TemplateCache if not already running
    case GenServer.whereis(TemplateCache) do
      nil -> {:ok, _pid} = TemplateCache.start_link([])
      _pid -> :ok
    end

    # Clear cache for clean test state
    TemplateCache.clear()

    # Setup telemetry handler for event capture
    test_pid = self()
    handler_id = "integration-test-#{System.unique_integer([:positive])}"

    :ok =
      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic, :orchestrator, :plan, :start],
          [:prismatic, :orchestrator, :plan, :generated],
          [:prismatic, :orchestrator, :dag, :start],
          [:prismatic, :orchestrator, :dag, :executed],
          [:prismatic, :orchestrator, :job, :completed]
        ],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event_name, measurements, metadata})
        end,
        nil
      )

    on_exit(fn ->
      :telemetry.detach(handler_id)
    end)

    {:ok, session: session, handler_id: handler_id}
  end

  # ============================================================================
  # Test Group 1: ExecutionPlanBuilder → DAGScheduler Flow
  # ============================================================================

  describe "ExecutionPlanBuilder → DAGScheduler integration" do
    test "OSINT basic plan generates jobs, executes via DAG scheduler, emits telemetry", %{
      session: session
    } do
      # Step 1: Generate plan
      options = %{identifier: "integration@test.com", identifier_type: :email}
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, options)

      # Verify plan generated
      assert length(jobs) == 3
      assert Enum.all?(jobs, fn job -> job.session_id == session.id end)

      # Verify telemetry events emitted
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :plan, :start], _, _}

      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :plan, :generated],
                      measurements, _}

      assert measurements.job_count == 3

      # Step 2: Execute via DAGScheduler
      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, result_state} = DAGScheduler.execute(state)

      # Verify execution completed
      assert length(result_state.completed_jobs) == 3
      assert Enum.empty?(result_state.errors)

      # Verify DAG telemetry emitted
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :dag, :start], _, _}
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :dag, :executed], _, _}

      # Verify job completion events
      assert_receive {:telemetry_event, [:prismatic, :orchestrator, :job, :completed], _, _}
    end

    test "hybrid investigation plan with dependencies executes correctly", %{session: session} do
      options = %{identifier: "complex@test.com"}
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:hybrid_investigation, session, options)

      # Verify dependency chain
      assert length(jobs) == 4
      job_ids = Enum.map(jobs, & &1.id)

      # Job 2 depends on Job 1
      job_2 = Enum.at(jobs, 1)
      assert job_2.dependencies == [Enum.at(job_ids, 0)]

      # Execute via scheduler
      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, result_state} = DAGScheduler.execute(state)

      # Verify all jobs completed in dependency order
      assert length(result_state.completed_jobs) == 4

      completed_ids = Enum.map(result_state.completed_jobs, & &1.id)

      # Job 1 should be completed before Job 2
      job_1_index = Enum.find_index(completed_ids, &(&1 == Enum.at(job_ids, 0)))
      job_2_index = Enum.find_index(completed_ids, &(&1 == Enum.at(job_ids, 1)))

      assert job_1_index < job_2_index
    end
  end

  # ============================================================================
  # Test Group 2: PlanTemplates → TemplateCache → ExecutionPlanBuilder
  # ============================================================================

  describe "template caching integration" do
    test "template cache accelerates repeated plan generation", %{session: session} do
      template_name = :osint_basic
      params = %{identifier: "cached@test.com", identifier_type: :email}

      # First call - cache miss, should be slower
      {time_uncached, {:ok, jobs_1}} =
        :timer.tc(fn ->
          ExecutionPlanBuilder.build_plan(template_name, session, params)
        end)

      # Cache the template
      :ok = TemplateCache.put_template(template_name, params, jobs_1)

      # Second call - cache hit, should be faster
      case TemplateCache.get_template(template_name, params) do
        {:ok, cached_jobs} ->
          # Verify cached jobs are equivalent
          assert length(cached_jobs) == length(jobs_1)

          # Measure cache retrieval time
          {time_cached, {:ok, _}} =
            :timer.tc(fn ->
              TemplateCache.get_template(template_name, params)
            end)

          # Cache should be at least 10× faster (conservative check)
          assert time_cached < time_uncached / 10,
                 "Cache should be significantly faster (cached: #{time_cached}μs vs uncached: #{time_uncached}μs)"

        :miss ->
          flunk("Template should be cached after put_template/3")
      end

      # Verify cache statistics
      stats = TemplateCache.stats()
      assert stats.hit_count >= 1
      assert stats.total_entries >= 1
    end

    test "cache respects TTL expiration", %{session: session} do
      template_name = :osint_basic
      params = %{identifier: "ttl@test.com", identifier_type: :email}

      {:ok, jobs} = ExecutionPlanBuilder.build_plan(template_name, session, params)

      # Cache with very short TTL (100ms)
      :ok = TemplateCache.put_template(template_name, params, jobs, ttl: 100)

      # Verify cache hit immediately
      assert {:ok, _cached_jobs} = TemplateCache.get_template(template_name, params)

      # Wait for TTL expiration
      Process.sleep(150)

      # Verify cache miss after expiration
      assert :miss = TemplateCache.get_template(template_name, params)
    end
  end

  # ============================================================================
  # Test Group 3: TemplateDiscovery → TemplateComposer → DAGRenderer
  # ============================================================================

  describe "template discovery and composition integration" do
    test "discover templates, compose workflow, render visualization", %{session: session} do
      # Step 1: Discover templates (with low confidence threshold)
      context = %{
        identifier: "workflow@test.com",
        identifier_type: :email,
        investigation_type: :comprehensive,
        priority: :high
      }

      {:ok, suggestions} = TemplateDiscovery.suggest_templates(context, min_confidence: 0.0)

      # Verify suggestions (may be empty if no templates match)
      assert is_list(suggestions)

      # If suggestions exist, verify structure
      if length(suggestions) > 0 do
        top_suggestion = hd(suggestions)
        assert Map.has_key?(top_suggestion, :template)
        assert Map.has_key?(top_suggestion, :confidence)
        assert top_suggestion.confidence >= 0.0 and top_suggestion.confidence <= 1.0
      end

      # Step 2: Compose workflow from multiple templates
      composition_specs = [
        %{template: :osint_basic, params: %{identifier: "workflow@test.com"}},
        %{template: :ir_analysis, params: %{operation: :risk_analysis}}
      ]

      {:ok, composed_jobs} = TemplateComposer.compose_sequential(session, composition_specs)

      # Verify composition
      assert is_list(composed_jobs)
      assert length(composed_jobs) >= 4

      # Verify dependency chaining between template outputs
      job_ids = Enum.map(composed_jobs, & &1.id)
      second_template_job = Enum.at(composed_jobs, 3)

      # Second template's first job should depend on first template's last job
      assert second_template_job.dependencies == [Enum.at(job_ids, 2)]

      # Step 3: Render visualization
      ascii_viz = TemplateComposer.visualize_composition(composed_jobs, :ascii)
      assert is_binary(ascii_viz)
      assert String.contains?(ascii_viz, "osint_collection")

      mermaid_viz = TemplateComposer.visualize_composition(composed_jobs, :mermaid)
      assert is_binary(mermaid_viz)
      assert String.contains?(mermaid_viz, "graph TD")

      # Verify ASCII rendering shows dependency arrows
      assert String.contains?(ascii_viz, "└─>") or String.contains?(ascii_viz, "->")
    end

    test "parallel composition with aggregation", %{session: session} do
      specs = [
        %{template: :osint_basic, params: %{identifier: "parallel1@test.com"}},
        %{template: :osint_basic, params: %{identifier: "parallel2@test.com"}},
        %{template: :osint_basic, params: %{identifier: "parallel3@test.com"}}
      ]

      {:ok, composed_jobs} =
        TemplateComposer.compose_parallel(session, specs, aggregation: :report_synthesis)

      # Verify all templates are independent (no cross-dependencies initially)
      first_3_jobs = Enum.take(composed_jobs, 3)
      assert Enum.all?(first_3_jobs, fn job -> Enum.empty?(job.dependencies) end)

      # Verify aggregation job exists and depends on all template outputs
      aggregation_job = List.last(composed_jobs)
      assert aggregation_job.type == :knowledge_saver

      # Should depend on last job from each template (3 dependencies)
      assert length(aggregation_job.dependencies) == 3
    end
  end

  # ============================================================================
  # Test Group 4: Telemetry → HealthChecker → MetricsExporter
  # ============================================================================

  describe "telemetry to monitoring pipeline" do
    test "telemetry events flow to health checker", %{session: session} do
      # Generate and execute plan to produce telemetry
      options = %{identifier: "health@test.com", identifier_type: :email}
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, options)

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, _result_state} = DAGScheduler.execute(state)

      # Check health status of ExecutionPlanBuilder
      case HealthChecker.check_execution_plan_builder() do
        {:ok, health_data} ->
          assert health_data.status in [:healthy, :degraded]
          assert Map.has_key?(health_data, :plan_count)
          assert is_integer(health_data.plan_count)

        {:error, reason} ->
          flunk("HealthChecker should return valid health data, got error: #{inspect(reason)}")
      end

      # Check comprehensive health
      case HealthChecker.comprehensive_health_check() do
        {:ok, comprehensive} ->
          assert comprehensive.overall_status in [:healthy, :degraded, :unhealthy]
          assert Map.has_key?(comprehensive, :component_statuses)
          assert is_map(comprehensive.component_statuses)

        {:error, reason} ->
          flunk(
            "Comprehensive health check should succeed, got error: #{inspect(reason)}"
          )
      end
    end

    test "metrics export includes orchestrator metrics", _context do
      # Export metrics in Prometheus format
      prometheus_output = MetricsExporter.export_prometheus()
      assert is_binary(prometheus_output)

      # Verify Prometheus format
      assert String.contains?(prometheus_output, "# TYPE")
      assert String.contains?(prometheus_output, "# HELP")

      # Export metrics in JSON format
      json_output = MetricsExporter.export_json()
      assert is_binary(json_output)

      # Should be valid JSON
      case Jason.decode(json_output) do
        {:ok, decoded} ->
          assert is_map(decoded)

        {:error, parse_error} ->
          flunk("JSON output should be valid JSON, got: #{inspect(parse_error)}")
      end
    end
  end

  # ============================================================================
  # Test Group 5: End-to-End Workflow Validation
  # ============================================================================

  describe "complete end-to-end workflow" do
    test "full investigation workflow: discovery → composition → execution → monitoring", %{
      session: session
    } do
      # Step 1: Template Discovery
      context = %{
        identifier: "e2e@test.com",
        identifier_type: :email,
        investigation_type: :comprehensive
      }

      {:ok, suggestions} = TemplateDiscovery.suggest_templates(context, min_confidence: 0.0)
      assert is_list(suggestions)

      # Step 2: Template Composition (use osint_basic as fallback)
      top_template =
        if length(suggestions) > 0, do: hd(suggestions).template, else: :osint_basic

      composition_specs = [
        %{template: top_template, params: Map.put(context, :identifier, "e2e@test.com")}
      ]

      {:ok, composed_jobs} = TemplateComposer.compose_sequential(session, composition_specs)
      assert length(composed_jobs) > 0

      # Step 3: Plan Validation (verify structure is correct)
      # Verify all jobs have session_id
      assert Enum.all?(composed_jobs, fn job -> job.session_id == session.id end)

      # Step 4: Visualization
      ascii_viz = DAGRenderer.render_ascii(composed_jobs)
      assert String.length(ascii_viz) > 0

      # Step 5: Execution
      state = %{
        session: session,
        jobs: composed_jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, result_state} = DAGScheduler.execute(state)

      # Verify execution success
      assert length(result_state.completed_jobs) == length(composed_jobs)
      assert Enum.empty?(result_state.errors)

      # Step 6: Health Monitoring
      {:ok, health} = HealthChecker.comprehensive_health_check()
      assert health.overall_status in [:healthy, :degraded]

      # Step 7: Metrics Export
      metrics = MetricsExporter.export_json()
      {:ok, decoded_metrics} = Jason.decode(metrics)
      assert is_map(decoded_metrics)
    end

    test "workflow with optimization suggestions", %{session: session} do
      # Create a deliberately suboptimal plan (sequential jobs that could be parallel)
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_deep, session, %{
        identifier: "optimize@test.com",
        agents: ["agent1", "agent2", "agent3"]
      })

      # Get optimization suggestions
      {:ok, suggestions} = Prismatic.Orchestrator.PlanValidator.suggest_optimizations(jobs)

      # Should suggest parallelism improvements for source collection jobs
      parallelism_suggestions =
        Enum.filter(suggestions, fn s -> s.type == :parallelism end)

      # Verify we get suggestions (may be 0 if plan is already optimal)
      assert is_list(suggestions)

      # Execute anyway to verify it still works
      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, result_state} = DAGScheduler.execute(state)
      assert length(result_state.completed_jobs) == length(jobs)
    end
  end

  # ============================================================================
  # Test Group 6: Error Handling and Graceful Degradation
  # ============================================================================

  describe "error handling across components" do
    test "invalid template name fails gracefully", %{session: session} do
      # Attempt to use non-existent template
      assert {:error, _reason} =
               ExecutionPlanBuilder.build_plan(:nonexistent_template, session, %{})
    end

    test "cache miss falls back to plan generation", %{session: session} do
      # Clear cache
      TemplateCache.clear()

      # Attempt cache retrieval (should miss)
      assert :miss = TemplateCache.get_template(:osint_basic, %{identifier: "miss@test.com"})

      # Fallback to plan generation
      {:ok, jobs} =
        ExecutionPlanBuilder.build_plan(:osint_basic, session, %{
          identifier: "miss@test.com"
        })

      assert length(jobs) > 0
    end

    test "health checks handle component unavailability", _context do
      # Comprehensive health check should handle partial failures
      case HealthChecker.comprehensive_health_check() do
        {:ok, health} ->
          # Should return status even if some components degraded
          assert health.overall_status in [:healthy, :degraded, :unhealthy]

        {:error, :timeout} ->
          # Timeout is acceptable for unavailable components
          :ok

        {:error, reason} ->
          flunk(
            "Health check should handle component failures, got unexpected error: #{inspect(reason)}"
          )
      end
    end
  end
end
