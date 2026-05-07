defmodule Prismatic.Orchestrator.ExecutionPlanBuilderTest do
  @moduledoc """
  Comprehensive integration tests for ExecutionPlanBuilder with existing P0 components.

  Tests all 6 plan types and verifies integration with:
  - Session.new/3
  - Job structs with dependencies
  - DependencyGraph.execution_levels/1
  - DAGScheduler.execute/2
  - Artifact creation

  Focus: Integration correctness and dependency resolution validation.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{
    Artifact,
    DAGScheduler,
    DependencyGraph,
    ExecutionPlanBuilder,
    Job,
    Session
  }

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Create test session for each test
    request = %{type: "test_investigation", payload: %{target: "test@example.com"}}
    metadata = %{priority: :high, test: true}
    context = %{user: "test_user", session_params: %{}}
    session = Session.new(request, metadata, context)

    {:ok, session: session}
  end

  # ============================================================================
  # Test: Plan Type :osint_basic (3 jobs: collect → analyze → report)
  # ============================================================================

  describe "build_plan/3 :osint_basic" do
    test "generates 3-job linear pipeline with correct dependencies", %{session: session} do
      options = %{identifier: "test@example.com", identifier_type: :email}

      assert {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, options)

      # Verify job count
      assert length(jobs) == 3

      # Extract jobs
      [job_1, job_2, job_3] = jobs

      # Job 1: OSINT Collection (no dependencies)
      assert job_1.session_id == session.id
      assert job_1.seq == 1
      assert job_1.type == :ir_analysis
      assert job_1.payload.operation == :osint_collection
      assert job_1.payload.identifier == "test@example.com"
      assert job_1.payload.identifier_type == :email
      assert job_1.dependencies == []

      # Job 2: Analysis (depends on job 1)
      assert job_2.session_id == session.id
      assert job_2.seq == 2
      assert job_2.type == :ir_analysis
      assert job_2.payload.operation == :risk_analysis
      assert job_2.dependencies == [job_1.id]

      # Job 3: Report Generation (depends on job 2)
      assert job_3.session_id == session.id
      assert job_3.seq == 3
      assert job_3.type == :knowledge_saver
      assert job_3.payload.operation == :report_synthesis
      assert job_3.dependencies == [job_2.id]
    end

    test "generates deterministic job IDs", %{session: session} do
      options = %{identifier: "test@example.com", identifier_type: :email}

      # Generate plan twice
      {:ok, jobs_1} = ExecutionPlanBuilder.build_plan(:osint_basic, session, options)
      {:ok, jobs_2} = ExecutionPlanBuilder.build_plan(:osint_basic, session, options)

      # Job IDs should be deterministic based on session + sequence
      assert Enum.map(jobs_1, & &1.id) == Enum.map(jobs_2, & &1.id)
    end

    test "works with DependencyGraph.execution_levels/1", %{session: session} do
      options = %{identifier: "test@example.com", identifier_type: :email}
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, options)

      # Verify DependencyGraph can process these jobs
      assert {:ok, levels} = DependencyGraph.execution_levels(jobs)

      # Should have 3 levels (linear chain)
      assert length(levels) == 3

      # Level 0: job 1 only
      assert length(Enum.at(levels, 0)) == 1
      # Level 1: job 2 only
      assert length(Enum.at(levels, 1)) == 1
      # Level 2: job 3 only
      assert length(Enum.at(levels, 2)) == 1
    end

    test "validates options - requires identifier", %{session: _session} do
      # Missing identifier
      assert {:error, :identifier_required} =
               ExecutionPlanBuilder.validate_options(:osint_basic, %{})

      # With identifier
      assert :ok =
               ExecutionPlanBuilder.validate_options(:osint_basic, %{
                 identifier: "test@example.com"
               })
    end
  end

  # ============================================================================
  # Test: Plan Type :osint_deep (5+ parallel source collection)
  # ============================================================================

  describe "build_plan/3 :osint_deep" do
    test "generates parallel collection jobs after reconnaissance", %{session: session} do
      options = %{
        identifier: "test@example.com",
        identifier_type: :email,
        agents: ["agent-1", "agent-2", "agent-3"]
      }

      assert {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_deep, session, options)

      # Expected: 1 recon + 3 parallel sources + 1 synthesis = 5 jobs
      assert length(jobs) == 5

      [recon_job | rest_jobs] = jobs
      [source_1, source_2, source_3, synthesis_job] = rest_jobs

      # Reconnaissance job (no dependencies)
      assert recon_job.seq == 1
      assert recon_job.type == :ir_analysis
      assert recon_job.payload.operation == :reconnaissance
      assert recon_job.dependencies == []

      # Parallel source collection jobs (all depend on recon)
      assert source_1.seq == 2
      assert source_1.type == :ir_analysis
      assert source_1.payload.operation == :source_collection
      assert source_1.payload.agent == "agent-1"
      assert source_1.dependencies == [recon_job.id]

      assert source_2.seq == 3
      assert source_2.payload.agent == "agent-2"
      assert source_2.dependencies == [recon_job.id]

      assert source_3.seq == 4
      assert source_3.payload.agent == "agent-3"
      assert source_3.dependencies == [recon_job.id]

      # Synthesis job (depends on all sources)
      assert synthesis_job.seq == 5
      assert synthesis_job.type == :knowledge_saver
      assert synthesis_job.payload.operation == :deep_synthesis
      assert synthesis_job.dependencies == [source_1.id, source_2.id, source_3.id]
    end

    test "uses default agents when not provided", %{session: session} do
      options = %{identifier: "test@example.com", identifier_type: :email}

      assert {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_deep, session, options)

      # Should use default agents (3 agents)
      # Expected: 1 recon + 3 sources + 1 synthesis = 5 jobs
      assert length(jobs) == 5
    end

    test "creates valid parallel execution levels", %{session: session} do
      options = %{
        identifier: "test@example.com",
        identifier_type: :email,
        agents: ["agent-1", "agent-2", "agent-3", "agent-4"]
      }

      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_deep, session, options)
      {:ok, levels} = DependencyGraph.execution_levels(jobs)

      # Level 0: reconnaissance job
      assert length(Enum.at(levels, 0)) == 1

      # Level 1: 4 parallel source jobs
      assert length(Enum.at(levels, 1)) == 4

      # Level 2: synthesis job
      assert length(Enum.at(levels, 2)) == 1
    end
  end

  # ============================================================================
  # Test: Plan Type :ir_analysis (single IR job)
  # ============================================================================

  describe "build_plan/3 :ir_analysis" do
    test "generates single IR job with no dependencies", %{session: session} do
      options = %{
        ir_spec: %{operation: :threat_analysis, target: "example.com"},
        metadata: %{priority: :high}
      }

      assert {:ok, jobs} = ExecutionPlanBuilder.build_plan(:ir_analysis, session, options)

      assert length(jobs) == 1
      [job] = jobs

      assert job.session_id == session.id
      assert job.seq == 1
      assert job.type == :ir_analysis
      assert job.payload.operation == :threat_analysis
      assert job.dependencies == []
      assert job.metadata.priority == :high
    end

    test "creates job that can be executed independently", %{session: session} do
      options = %{ir_spec: %{operation: :generic_analysis}}

      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:ir_analysis, session, options)

      # Verify no dependencies
      [job] = jobs
      assert Job.ready_to_execute?(job, []) == true

      # Verify can be processed by DependencyGraph
      {:ok, levels} = DependencyGraph.execution_levels(jobs)
      assert length(levels) == 1
      assert Enum.at(levels, 0) == [job.id]
    end
  end

  # ============================================================================
  # Test: Plan Type :pvm_workflow (PVM execution)
  # ============================================================================

  describe "build_plan/3 :pvm_workflow" do
    test "generates single PVM workflow job", %{session: session} do
      options = %{
        ir_spec: %{workflow: :investigation_workflow, steps: ["step1", "step2"]},
        metadata: %{timeout: 30_000}
      }

      assert {:ok, jobs} = ExecutionPlanBuilder.build_plan(:pvm_workflow, session, options)

      assert length(jobs) == 1
      [job] = jobs

      assert job.session_id == session.id
      assert job.seq == 1
      assert job.type == :pvm_workflow
      assert job.payload.workflow == :investigation_workflow
      assert job.dependencies == []
      assert job.metadata.timeout == 30_000
    end

    test "creates valid single-level execution plan", %{session: session} do
      options = %{ir_spec: %{workflow: :default}}

      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:pvm_workflow, session, options)
      {:ok, levels} = DependencyGraph.execution_levels(jobs)

      assert length(levels) == 1
      assert length(Enum.at(levels, 0)) == 1
    end
  end

  # ============================================================================
  # Test: Plan Type :hybrid_investigation (IR + PVM + coordination + synthesis)
  # ============================================================================

  describe "build_plan/3 :hybrid_investigation" do
    test "generates 4-job hybrid pipeline", %{session: session} do
      options = %{identifier: "test@example.com"}

      assert {:ok, jobs} =
               ExecutionPlanBuilder.build_plan(:hybrid_investigation, session, options)

      assert length(jobs) == 4
      [ir_job, pvm_job, blackboard_job, synthesis_job] = jobs

      # Job 1: IR Analysis (no dependencies)
      assert ir_job.seq == 1
      assert ir_job.type == :ir_analysis
      assert ir_job.payload.operation == :initial_analysis
      assert ir_job.dependencies == []

      # Job 2: PVM Workflow (depends on IR)
      assert pvm_job.seq == 2
      assert pvm_job.type == :pvm_workflow
      assert pvm_job.payload.workflow == :investigation_workflow
      assert pvm_job.dependencies == [ir_job.id]

      # Job 3: Blackboard Coordination (depends on PVM)
      assert blackboard_job.seq == 3
      assert blackboard_job.type == :blackboard_operation
      assert blackboard_job.payload.operation == :coordinate_results
      assert blackboard_job.dependencies == [pvm_job.id]

      # Job 4: Final Synthesis (depends on blackboard)
      assert synthesis_job.seq == 4
      assert synthesis_job.type == :knowledge_saver
      assert synthesis_job.payload.operation == :final_synthesis
      assert synthesis_job.dependencies == [blackboard_job.id]
    end

    test "creates 4-level linear execution plan", %{session: session} do
      options = %{identifier: "test@example.com"}

      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:hybrid_investigation, session, options)
      {:ok, levels} = DependencyGraph.execution_levels(jobs)

      # Linear chain: 4 levels with 1 job each
      assert length(levels) == 4
      assert Enum.all?(levels, fn level -> length(level) == 1 end)
    end
  end

  # ============================================================================
  # Test: Plan Type :custom (IR spec to DAG translation)
  # ============================================================================

  describe "build_plan/3 :custom" do
    test "requires ir_spec option", %{session: session} do
      # Missing ir_spec
      assert {:error, :ir_spec_required_for_custom_plan} =
               ExecutionPlanBuilder.build_plan(:custom, session, %{})

      # With ir_spec
      ir_spec = %{nodes: [%{id: "node-1", type: :data_source, config: %{}}]}
      assert {:ok, _jobs} = ExecutionPlanBuilder.build_plan(:custom, session, %{ir_spec: ir_spec})
    end

    test "translates simple IR spec to jobs", %{session: session} do
      ir_spec = %{
        nodes: [
          %{id: "node-1", type: :data_source, config: %{source: "api"}},
          %{id: "node-2", type: :analysis, config: %{model: "ml"}, depends_on: ["node-1"]},
          %{id: "node-3", type: :output, config: %{format: "json"}, depends_on: ["node-2"]}
        ]
      }

      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:custom, session, %{ir_spec: ir_spec})

      assert length(jobs) == 3
      [job_1, job_2, job_3] = jobs

      # Verify IR node type mapping
      assert job_1.type == :ir_analysis
      assert job_1.metadata.ir_node_id == "node-1"
      assert job_1.dependencies == []

      assert job_2.type == :ir_analysis
      assert job_2.metadata.ir_node_id == "node-2"
      assert job_2.dependencies == ["node-1"]

      assert job_3.type == :knowledge_saver
      assert job_3.metadata.ir_node_id == "node-3"
      assert job_3.dependencies == ["node-2"]
    end

    test "handles complex dependency graph", %{session: session} do
      ir_spec = %{
        nodes: [
          %{id: "node-1", type: :data_source, config: %{}},
          %{id: "node-2", type: :data_source, config: %{}},
          %{id: "node-3", type: :analysis, config: %{}, depends_on: ["node-1", "node-2"]},
          %{id: "node-4", type: :output, config: %{}, depends_on: ["node-3"]}
        ]
      }

      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:custom, session, %{ir_spec: ir_spec})

      assert length(jobs) == 4
      [job_1, job_2, job_3, job_4] = jobs

      # Verify parallel structure
      assert job_1.dependencies == []
      assert job_2.dependencies == []
      assert job_3.dependencies == ["node-1", "node-2"]
      assert job_4.dependencies == ["node-3"]
    end

    test "validates options - requires ir_spec", %{session: _session} do
      assert {:error, :ir_spec_required} =
               ExecutionPlanBuilder.validate_options(:custom, %{})

      assert :ok =
               ExecutionPlanBuilder.validate_options(:custom, %{ir_spec: %{nodes: []}})
    end
  end

  # ============================================================================
  # Test: from_ir_spec/2 with various IR specifications
  # ============================================================================

  describe "from_ir_spec/2" do
    test "rejects empty IR specification", %{session: session} do
      ir_spec = %{nodes: []}

      assert {:error, :empty_ir_specification} =
               ExecutionPlanBuilder.from_ir_spec(session, ir_spec)
    end

    test "handles single node IR spec", %{session: session} do
      ir_spec = %{
        nodes: [
          %{id: "node-1", type: :data_source, config: %{source: "test"}}
        ]
      }

      {:ok, jobs} = ExecutionPlanBuilder.from_ir_spec(session, ir_spec)

      assert length(jobs) == 1
      [job] = jobs

      assert job.session_id == session.id
      assert job.seq == 1
      assert job.type == :ir_analysis
      assert job.payload.source == "test"
      assert job.dependencies == []
    end

    test "maps IR node types to job types correctly", %{session: session} do
      ir_spec = %{
        nodes: [
          %{id: "ds", type: :data_source, config: %{}},
          %{id: "an", type: :analysis, config: %{}},
          %{id: "tr", type: :transform, config: %{}},
          %{id: "wf", type: :workflow, config: %{}},
          %{id: "out", type: :output, config: %{}},
          %{id: "co", type: :coordination, config: %{}}
        ]
      }

      {:ok, jobs} = ExecutionPlanBuilder.from_ir_spec(session, ir_spec)

      # Verify type mappings
      job_types = Enum.map(jobs, & &1.type)

      assert :ir_analysis in job_types
      assert :pvm_workflow in job_types
      assert :knowledge_saver in job_types
      assert :blackboard_operation in job_types
    end

    test "preserves IR node metadata in jobs", %{session: session} do
      ir_spec = %{
        nodes: [
          %{
            id: "node-1",
            type: :data_source,
            config: %{source: "api", endpoint: "/data"}
          }
        ]
      }

      {:ok, jobs} = ExecutionPlanBuilder.from_ir_spec(session, ir_spec)
      [job] = jobs

      assert job.metadata.ir_node_id == "node-1"
      assert job.metadata.ir_node_type == :data_source
      assert job.payload.source == "api"
      assert job.payload.endpoint == "/data"
    end
  end

  # ============================================================================
  # Test: Integration with Session
  # ============================================================================

  describe "integration with Session" do
    test "all plan types use session ID correctly" do
      request = %{type: "test", payload: %{}}
      metadata = %{test: true}
      context = %{user: "test"}
      session = Session.new(request, metadata, context)

      plan_types = [:osint_basic, :osint_deep, :ir_analysis, :pvm_workflow, :hybrid_investigation]

      for plan_type <- plan_types do
        options =
          case plan_type do
            :custom ->
              %{ir_spec: %{nodes: [%{id: "n1", type: :data_source, config: %{}}]}}

            type when type in [:osint_basic, :osint_deep, :hybrid_investigation] ->
              %{identifier: "test"}

            _ ->
              %{}
          end

        {:ok, jobs} = ExecutionPlanBuilder.build_plan(plan_type, session, options)

        # All jobs should have correct session_id
        assert Enum.all?(jobs, fn job -> job.session_id == session.id end)
      end
    end

    test "jobs inherit session context", %{session: session} do
      options = %{identifier: "test@example.com"}

      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, options)

      # All jobs should be traceable to session
      assert Enum.all?(jobs, fn job ->
               job.session_id == session.id and
                 is_binary(job.id) and
                 String.starts_with?(job.id, "job-")
             end)
    end
  end

  # ============================================================================
  # Test: Integration with Job structs
  # ============================================================================

  describe "integration with Job structs" do
    test "all generated jobs have valid structure", %{session: session} do
      {:ok, jobs} =
        ExecutionPlanBuilder.build_plan(:hybrid_investigation, session, %{identifier: "test"})

      for job <- jobs do
        # Verify required fields
        assert is_binary(job.id)
        assert job.session_id == session.id
        assert is_integer(job.seq)
        assert is_atom(job.type)
        assert is_list(job.dependencies)
        assert is_map(job.payload)
        assert job.status == :pending
      end
    end

    test "jobs have deterministic IDs based on sequence", %{session: session} do
      {:ok, jobs_1} =
        ExecutionPlanBuilder.build_plan(:osint_basic, session, %{identifier: "test"})

      {:ok, jobs_2} =
        ExecutionPlanBuilder.build_plan(:osint_basic, session, %{identifier: "test"})

      # Same sequence should produce same IDs
      Enum.zip(jobs_1, jobs_2)
      |> Enum.each(fn {job_1, job_2} ->
        assert job_1.id == job_2.id
        assert job_1.seq == job_2.seq
      end)
    end

    test "Job.ready_to_execute? works with plan dependencies", %{session: session} do
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, %{identifier: "test"})
      [job_1, job_2, job_3] = jobs

      # Job 1 ready immediately
      assert Job.ready_to_execute?(job_1, [])

      # Job 2 not ready until job 1 complete
      assert Job.ready_to_execute?(job_2, []) == false
      assert Job.ready_to_execute?(job_2, [job_1.id]) == true

      # Job 3 not ready until job 2 complete
      assert Job.ready_to_execute?(job_3, [job_1.id]) == false
      assert Job.ready_to_execute?(job_3, [job_1.id, job_2.id]) == true
    end
  end

  # ============================================================================
  # Test: Integration with DependencyGraph
  # ============================================================================

  describe "integration with DependencyGraph" do
    test "all plan types produce valid dependency graphs", %{session: session} do
      plan_configs = [
        {:osint_basic, %{identifier: "test"}},
        {:osint_deep, %{identifier: "test"}},
        {:ir_analysis, %{}},
        {:pvm_workflow, %{}},
        {:hybrid_investigation, %{identifier: "test"}},
        {:custom, %{ir_spec: %{nodes: [%{id: "n1", type: :data_source, config: %{}}]}}}
      ]

      for {plan_type, options} <- plan_configs do
        {:ok, jobs} = ExecutionPlanBuilder.build_plan(plan_type, session, options)

        # Build dependency graph
        assert {:ok, graph} = DependencyGraph.build(jobs)

        # Validate graph (no cycles)
        assert :ok = DependencyGraph.validate(graph)
      end
    end

    test "topological sort produces valid job order", %{session: session} do
      {:ok, jobs} =
        ExecutionPlanBuilder.build_plan(:hybrid_investigation, session, %{identifier: "test"})

      {:ok, sorted_job_ids} = DependencyGraph.topological_sort(jobs)

      # All job IDs should be present
      assert length(sorted_job_ids) == length(jobs)

      # Verify dependency order (dependencies before dependents)
      job_id_to_index = sorted_job_ids |> Enum.with_index() |> Map.new()

      for job <- jobs do
        job_index = job_id_to_index[job.id]

        # All dependencies should appear before this job
        for dep_id <- job.dependencies do
          dep_index = job_id_to_index[dep_id]
          assert dep_index < job_index, "Dependency #{dep_id} should come before #{job.id}"
        end
      end
    end

    test "execution_levels groups jobs correctly", %{session: session} do
      {:ok, jobs} =
        ExecutionPlanBuilder.build_plan(:osint_deep, session, %{
          identifier: "test",
          agents: ["a1", "a2", "a3"]
        })

      {:ok, levels} = DependencyGraph.execution_levels(jobs)

      # Level 0: reconnaissance (1 job)
      assert length(Enum.at(levels, 0)) == 1

      # Level 1: parallel sources (3 jobs)
      assert length(Enum.at(levels, 1)) == 3

      # Level 2: synthesis (1 job)
      assert length(Enum.at(levels, 2)) == 1
    end

    test "ready_jobs identifies executable jobs correctly", %{session: session} do
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, %{identifier: "test"})
      [job_1, job_2, _job_3] = jobs

      # Initially only job 1 is ready
      ready = DependencyGraph.ready_jobs(jobs, MapSet.new())
      assert ready == [job_1.id]

      # After job 1 completes, job 2 is ready
      ready = DependencyGraph.ready_jobs(jobs, MapSet.new([job_1.id]))
      assert ready == [job_2.id]

      # After job 2 completes, job 3 is ready
      ready = DependencyGraph.ready_jobs(jobs, MapSet.new([job_1.id, job_2.id]))
      assert length(ready) == 1
    end
  end

  # ============================================================================
  # Test: Integration with DAGScheduler
  # ============================================================================

  describe "integration with DAGScheduler" do
    test "DAGScheduler can process osint_basic plan", %{session: session} do
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, %{identifier: "test"})

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      # Verify DAGScheduler can process the plan
      {:ok, final_state} = DAGScheduler.execute(state, max_concurrency: 2)

      # All jobs should complete
      assert length(final_state.completed_jobs) == 3
      assert Enum.all?(final_state.completed_jobs, fn job -> job.status == :completed end)
    end

    test "DAGScheduler processes osint_deep plan with parallelism", %{session: session} do
      {:ok, jobs} =
        ExecutionPlanBuilder.build_plan(:osint_deep, session, %{
          identifier: "test",
          agents: ["agent-1", "agent-2"]
        })

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGScheduler.execute(state, max_concurrency: 4)

      # All 4 jobs should complete (1 recon + 2 sources + 1 synthesis)
      assert length(final_state.completed_jobs) == 4
    end

    test "DAGScheduler execution creates artifacts", %{session: session} do
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:ir_analysis, session, %{})

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGScheduler.execute(state)

      # Should have created at least one artifact
      assert !Enum.empty?(final_state.artifacts)

      # Verify artifacts are valid
      for artifact <- final_state.artifacts do
        assert :ok = Artifact.validate(artifact)
      end
    end

    test "execution statistics are correct", %{session: session} do
      {:ok, jobs} =
        ExecutionPlanBuilder.build_plan(:hybrid_investigation, session, %{identifier: "test"})

      state = %{
        session: session,
        jobs: jobs,
        artifacts: [],
        completed_jobs: [],
        errors: []
      }

      {:ok, final_state} = DAGScheduler.execute(state)
      stats = DAGScheduler.execution_stats(final_state)

      assert stats.total_jobs == 4
      assert stats.completed_jobs == 4
      assert stats.failed_jobs == 0
      assert stats.pending_jobs == 0
      assert stats.success_rate == 100.0
    end
  end

  # ============================================================================
  # Test: Validation and Error Handling
  # ============================================================================

  describe "validation and error handling" do
    test "rejects unknown plan types", %{session: session} do
      assert {:error, {:unknown_plan_type, :invalid_type}} =
               ExecutionPlanBuilder.build_plan(:invalid_type, session, %{})
    end

    test "validates option requirements for each plan type", %{session: _session} do
      # osint_basic requires identifier
      assert {:error, :identifier_required} =
               ExecutionPlanBuilder.validate_options(:osint_basic, %{})

      # osint_deep requires identifier
      assert {:error, :identifier_required} =
               ExecutionPlanBuilder.validate_options(:osint_deep, %{})

      # custom requires ir_spec
      assert {:error, :ir_spec_required} =
               ExecutionPlanBuilder.validate_options(:custom, %{})

      # ir_analysis and pvm_workflow accept any options
      assert :ok = ExecutionPlanBuilder.validate_options(:ir_analysis, %{})
      assert :ok = ExecutionPlanBuilder.validate_options(:pvm_workflow, %{})
    end

    test "available_plans returns all plan types", %{session: _session} do
      plans = ExecutionPlanBuilder.available_plans()

      assert Map.has_key?(plans, :osint_basic)
      assert Map.has_key?(plans, :osint_deep)
      assert Map.has_key?(plans, :ir_analysis)
      assert Map.has_key?(plans, :pvm_workflow)
      assert Map.has_key?(plans, :hybrid_investigation)
      assert Map.has_key?(plans, :custom)

      # All descriptions should be strings
      assert Enum.all?(plans, fn {_type, desc} -> is_binary(desc) end)
    end
  end

  # ============================================================================
  # Test: Dependency Ordering Correctness
  # ============================================================================

  describe "dependency ordering correctness" do
    test "no job depends on itself", %{session: session} do
      plan_configs = [
        {:osint_basic, %{identifier: "test"}},
        {:osint_deep, %{identifier: "test"}},
        {:hybrid_investigation, %{identifier: "test"}},
        {:custom,
         %{
           ir_spec: %{
             nodes: [
               %{id: "n1", type: :data_source, config: %{}},
               %{id: "n2", type: :analysis, config: %{}, depends_on: ["n1"]}
             ]
           }
         }}
      ]

      for {plan_type, options} <- plan_configs do
        {:ok, jobs} = ExecutionPlanBuilder.build_plan(plan_type, session, options)

        # No job should have itself as a dependency
        for job <- jobs do
          assert job.id not in job.dependencies
        end
      end
    end

    test "no circular dependencies in any plan", %{session: session} do
      plan_configs = [
        {:osint_basic, %{identifier: "test"}},
        {:osint_deep, %{identifier: "test"}},
        {:ir_analysis, %{}},
        {:pvm_workflow, %{}},
        {:hybrid_investigation, %{identifier: "test"}},
        {:custom, %{ir_spec: %{nodes: [%{id: "n1", type: :data_source, config: %{}}]}}}
      ]

      for {plan_type, options} <- plan_configs do
        {:ok, jobs} = ExecutionPlanBuilder.build_plan(plan_type, session, options)
        {:ok, graph} = DependencyGraph.build(jobs)

        # Validation should pass (no cycles)
        assert :ok = DependencyGraph.validate(graph)
      end
    end

    test "all dependencies exist as valid job IDs", %{session: session} do
      {:ok, jobs} =
        ExecutionPlanBuilder.build_plan(:hybrid_investigation, session, %{identifier: "test"})

      job_ids = MapSet.new(jobs, & &1.id)

      # All dependencies should reference existing jobs
      for job <- jobs do
        for dep_id <- job.dependencies do
          assert MapSet.member?(job_ids, dep_id),
                 "Job #{job.id} depends on non-existent job #{dep_id}"
        end
      end
    end
  end

  # ============================================================================
  # Test: Deterministic UUID Generation
  # ============================================================================

  describe "deterministic UUID generation" do
    test "same session and sequence produce same job IDs", %{session: session} do
      # Generate same plan twice
      {:ok, jobs_1} =
        ExecutionPlanBuilder.build_plan(:osint_basic, session, %{identifier: "test"})

      {:ok, jobs_2} =
        ExecutionPlanBuilder.build_plan(:osint_basic, session, %{identifier: "test"})

      # Job IDs should be identical
      job_ids_1 = Enum.map(jobs_1, & &1.id)
      job_ids_2 = Enum.map(jobs_2, & &1.id)

      assert job_ids_1 == job_ids_2
    end

    test "all job IDs follow deterministic UUID format", %{session: session} do
      {:ok, jobs} =
        ExecutionPlanBuilder.build_plan(:hybrid_investigation, session, %{identifier: "test"})

      for job <- jobs do
        # Should be a string starting with "job-"
        assert is_binary(job.id)
        assert String.starts_with?(job.id, "job-")

        # Should have UUID-like structure
        assert String.length(job.id) > 10
      end
    end
  end
end
