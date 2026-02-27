defmodule Prismatic.Orchestrator.ExecutionPlanBuilder do
  @moduledoc """
  Translates IR specifications and investigation requests into executable job DAGs.

  This module bridges the gap between high-level orchestration requests and the
  low-level job execution pipeline. It generates deterministic, dependency-aware
  job graphs that can be executed by DAGScheduler.

  ## Features

  - **Plan Types** - Pre-defined execution plans for common workflows
  - **IR Translation** - Convert IR nodes to jobs with dependencies
  - **Dynamic Plans** - Generate plans based on request content
  - **Dependency Resolution** - Automatic dependency chain generation
  - **Deterministic Output** - Same input always produces same job DAG

  ## Plan Types

  - `:osint_basic` - Basic OSINT investigation (3 jobs: collect → analyze → report)
  - `:osint_deep` - Deep OSINT with parallel sources (5+ jobs)
  - `:ir_analysis` - Single IR Engine analysis
  - `:pvm_workflow` - PVM workflow execution
  - `:hybrid_investigation` - Combined IR + PVM pipeline
  - `:custom` - Dynamic plan from IR specification

  ## Usage

      # Generate basic OSINT plan
      {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, %{
        identifier: "target@example.com",
        identifier_type: :email
      })

      # Generate plan from IR specification
      {:ok, jobs} = ExecutionPlanBuilder.from_ir_spec(session, ir_specification)

      # Execute generated plan
      state = %{session: session, jobs: jobs, artifacts: [], completed_jobs: [], errors: []}
      {:ok, result} = DAGScheduler.execute(state)

  """

  require Logger

  alias Prismatic.Orchestrator.{Job, Session}

  @type plan_type ::
          :osint_basic
          | :osint_deep
          | :ir_analysis
          | :pvm_workflow
          | :hybrid_investigation
          | :custom

  @type plan_options :: %{
          optional(:identifier) => String.t(),
          optional(:identifier_type) => atom(),
          optional(:agents) => [String.t()],
          optional(:depth) => :shallow | :medium | :deep,
          optional(:ir_spec) => map(),
          optional(:metadata) => map()
        }

  @doc """
  Build execution plan of specified type for a session.

  ## Parameters

  - `plan_type` - Type of plan to generate (see plan_type())
  - `session` - Session struct for job context
  - `options` - Plan-specific options

  ## Returns

  `{:ok, [Job.t()]}` with ordered jobs, or `{:error, reason}`.

  ## Examples

      iex> session = Session.new(%{type: "osint"}, %{}, %{})
      iex> {:ok, jobs} = ExecutionPlanBuilder.build_plan(:osint_basic, session, %{
      ...>   identifier: "test@example.com",
      ...>   identifier_type: :email
      ...> })
      iex> length(jobs)
      3
      iex> hd(jobs).type
      :ir_analysis

  """
  @spec build_plan(plan_type(), Session.t(), plan_options()) ::
          {:ok, [Job.t()]} | {:error, term()}
  def build_plan(plan_type, session, options \\ %{})

  def build_plan(:osint_basic, session, options) do
    build_osint_basic_plan(session, options)
  end

  def build_plan(:osint_deep, session, options) do
    build_osint_deep_plan(session, options)
  end

  def build_plan(:ir_analysis, session, options) do
    build_ir_analysis_plan(session, options)
  end

  def build_plan(:pvm_workflow, session, options) do
    build_pvm_workflow_plan(session, options)
  end

  def build_plan(:hybrid_investigation, session, options) do
    build_hybrid_investigation_plan(session, options)
  end

  def build_plan(:custom, session, options) do
    case Map.get(options, :ir_spec) do
      nil -> {:error, :ir_spec_required_for_custom_plan}
      ir_spec -> from_ir_spec(session, ir_spec)
    end
  end

  def build_plan(unknown_type, _session, _options) do
    {:error, {:unknown_plan_type, unknown_type}}
  end

  @doc """
  Generate execution plan from IR specification.

  Translates an IR node graph into an executable job DAG with proper
  dependency ordering.

  ## Parameters

  - `session` - Session struct for job context
  - `ir_spec` - IR specification map with nodes and dependencies

  ## IR Specification Format

      %{
        nodes: [
          %{id: "node-1", type: :data_source, config: %{...}},
          %{id: "node-2", type: :analysis, config: %{...}, depends_on: ["node-1"]},
          %{id: "node-3", type: :output, config: %{...}, depends_on: ["node-2"]}
        ],
        metadata: %{...}
      }

  ## Returns

  `{:ok, [Job.t()]}` with jobs in dependency order.

  """
  @spec from_ir_spec(Session.t(), map()) :: {:ok, [Job.t()]} | {:error, term()}
  def from_ir_spec(session, ir_spec) when is_map(ir_spec) do
    nodes = Map.get(ir_spec, :nodes, [])

    if Enum.empty?(nodes) do
      {:error, :empty_ir_specification}
    else
      jobs =
        nodes
        |> Enum.with_index(1)
        |> Enum.map(fn {node, seq} ->
          translate_ir_node_to_job(session, node, seq)
        end)

      {:ok, jobs}
    end
  end

  @doc """
  Get available plan types with descriptions.

  ## Examples

      iex> plans = ExecutionPlanBuilder.available_plans()
      iex> Map.has_key?(plans, :osint_basic)
      true

  """
  @spec available_plans() :: %{plan_type() => String.t()}
  def available_plans do
    %{
      osint_basic: "Basic OSINT investigation (3 jobs: collect → analyze → report)",
      osint_deep: "Deep OSINT with parallel sources (5+ jobs)",
      ir_analysis: "Single IR Engine analysis job",
      pvm_workflow: "PVM workflow execution",
      hybrid_investigation: "Combined IR + PVM pipeline",
      custom: "Dynamic plan from IR specification"
    }
  end

  @doc """
  Validate plan options for a given plan type.

  ## Returns

  `:ok` if valid, `{:error, reason}` if invalid.

  """
  @spec validate_options(plan_type(), plan_options()) :: :ok | {:error, term()}
  def validate_options(:osint_basic, options) do
    if Map.has_key?(options, :identifier) do
      :ok
    else
      {:error, :identifier_required}
    end
  end

  def validate_options(:osint_deep, options) do
    with :ok <- validate_options(:osint_basic, options) do
      :ok
    end
  end

  def validate_options(:custom, options) do
    if Map.has_key?(options, :ir_spec) do
      :ok
    else
      {:error, :ir_spec_required}
    end
  end

  def validate_options(_plan_type, _options), do: :ok

  # === Private Plan Builders ===

  @spec build_osint_basic_plan(Session.t(), plan_options()) :: {:ok, [Job.t()]}
  defp build_osint_basic_plan(session, options) do
    identifier = Map.get(options, :identifier, "unknown")
    identifier_type = Map.get(options, :identifier_type, :generic)

    # Job 1: OSINT Data Collection (no dependencies)
    job_1 =
      Job.new(session.id, 1, :ir_analysis, %{
        operation: :osint_collection,
        identifier: identifier,
        identifier_type: identifier_type,
        sources: ["public_records", "social_media", "domain_info"]
      })

    # Job 2: Analysis (depends on job 1)
    job_2 =
      Job.new(
        session.id,
        2,
        :ir_analysis,
        %{
          operation: :risk_analysis,
          input_source: :previous_job
        },
        dependencies: [job_1.id]
      )

    # Job 3: Report Generation (depends on job 2)
    job_3 =
      Job.new(
        session.id,
        3,
        :knowledge_saver,
        %{
          operation: :report_synthesis,
          format: :markdown
        },
        dependencies: [job_2.id]
      )

    {:ok, [job_1, job_2, job_3]}
  end

  @spec build_osint_deep_plan(Session.t(), plan_options()) :: {:ok, [Job.t()]}
  defp build_osint_deep_plan(session, options) do
    identifier = Map.get(options, :identifier, "unknown")
    identifier_type = Map.get(options, :identifier_type, :generic)
    agents = Map.get(options, :agents, default_osint_agents())

    # Job 1: Initial reconnaissance (no dependencies)
    job_1 =
      Job.new(session.id, 1, :ir_analysis, %{
        operation: :reconnaissance,
        identifier: identifier,
        identifier_type: identifier_type
      })

    # Jobs 2-N: Parallel source collection (all depend on job 1)
    source_jobs =
      agents
      |> Enum.with_index(2)
      |> Enum.map(fn {agent, seq} ->
        Job.new(
          session.id,
          seq,
          :ir_analysis,
          %{
            operation: :source_collection,
            agent: agent,
            identifier: identifier
          },
          dependencies: [job_1.id]
        )
      end)

    # Final job: Synthesis (depends on all source jobs)
    synthesis_seq = length(agents) + 2
    source_job_ids = Enum.map(source_jobs, & &1.id)

    synthesis_job =
      Job.new(
        session.id,
        synthesis_seq,
        :knowledge_saver,
        %{
          operation: :deep_synthesis,
          format: :comprehensive_report
        },
        dependencies: source_job_ids
      )

    {:ok, [job_1 | source_jobs] ++ [synthesis_job]}
  end

  @spec build_ir_analysis_plan(Session.t(), plan_options()) :: {:ok, [Job.t()]}
  defp build_ir_analysis_plan(session, options) do
    payload = Map.get(options, :ir_spec, %{operation: :generic_analysis})

    job =
      Job.new(session.id, 1, :ir_analysis, payload, metadata: Map.get(options, :metadata, %{}))

    {:ok, [job]}
  end

  @spec build_pvm_workflow_plan(Session.t(), plan_options()) :: {:ok, [Job.t()]}
  defp build_pvm_workflow_plan(session, options) do
    payload = Map.get(options, :ir_spec, %{workflow: :default})

    job =
      Job.new(session.id, 1, :pvm_workflow, payload, metadata: Map.get(options, :metadata, %{}))

    {:ok, [job]}
  end

  @spec build_hybrid_investigation_plan(Session.t(), plan_options()) :: {:ok, [Job.t()]}
  defp build_hybrid_investigation_plan(session, options) do
    identifier = Map.get(options, :identifier, "unknown")

    # Job 1: IR Analysis (no dependencies)
    job_1 =
      Job.new(session.id, 1, :ir_analysis, %{
        operation: :initial_analysis,
        identifier: identifier
      })

    # Job 2: PVM Workflow (depends on IR)
    job_2 =
      Job.new(
        session.id,
        2,
        :pvm_workflow,
        %{
          workflow: :investigation_workflow,
          input_source: :previous_job
        },
        dependencies: [job_1.id]
      )

    # Job 3: Blackboard Coordination (depends on PVM)
    job_3 =
      Job.new(
        session.id,
        3,
        :blackboard_operation,
        %{
          operation: :coordinate_results
        },
        dependencies: [job_2.id]
      )

    # Job 4: Final Synthesis (depends on blackboard)
    job_4 =
      Job.new(
        session.id,
        4,
        :knowledge_saver,
        %{
          operation: :final_synthesis,
          format: :investigation_report
        },
        dependencies: [job_3.id]
      )

    {:ok, [job_1, job_2, job_3, job_4]}
  end

  @spec translate_ir_node_to_job(Session.t(), map(), pos_integer()) :: Job.t()
  defp translate_ir_node_to_job(session, node, seq) do
    node_type = Map.get(node, :type, :generic)
    config = Map.get(node, :config, %{})
    depends_on = Map.get(node, :depends_on, [])

    job_type = ir_node_type_to_job_type(node_type)

    Job.new(
      session.id,
      seq,
      job_type,
      config,
      dependencies: depends_on,
      metadata: %{
        ir_node_id: Map.get(node, :id),
        ir_node_type: node_type
      }
    )
  end

  @spec ir_node_type_to_job_type(atom()) :: Job.job_type()
  defp ir_node_type_to_job_type(:data_source), do: :ir_analysis
  defp ir_node_type_to_job_type(:analysis), do: :ir_analysis
  defp ir_node_type_to_job_type(:transform), do: :ir_analysis
  defp ir_node_type_to_job_type(:workflow), do: :pvm_workflow
  defp ir_node_type_to_job_type(:output), do: :knowledge_saver
  defp ir_node_type_to_job_type(:coordination), do: :blackboard_operation
  defp ir_node_type_to_job_type(_), do: :hybrid_execution

  @spec default_osint_agents() :: [String.t()]
  defp default_osint_agents do
    [
      "email-intelligence-specialist",
      "osint-engines-specialist",
      "risk-intelligence-commander"
    ]
  end
end
