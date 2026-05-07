defmodule IRPipeline.UnifiedPipeline do
  @moduledoc """
  Unified IR Pipeline - Complete HIR -> MIR -> LIR -> PVM transformation chain.

  This module provides the complete end-to-end pipeline for transforming
  high-level investigation workflows into executable PVM programs.

  ## Pipeline Stages

  ```
  HIR.Workflow (User Intent)
       |
       v
  HIR.Compiler.compile_to_mir/1
       |
       v
  MIR.Plan (Execution Plan)
       |
       v
  MIR.Compiler.compile_to_lir/1
       |
       v
  LIR.Case (DAG)
       |
       v
  LIR.Case.compile_to_pvm/1
       |
       v
  PVM.Program (Executable)
       |
       v
  PVM.Mycelium.Orchestrator.execute/2
       |
       v
  Results + Artifacts
  ```

  ## Usage

  ```elixir
  # Create workflow from user intent
  workflow = IRPipeline.UnifiedPipeline.create_workflow(%{
    goal: "Investigate email for security risks",
    strategy: :comprehensive,
    inputs: [%{name: "email", type: :email_address, value: "target@example.com"}],
    outputs: [%{name: "risk_report", type: :risk_report}]
  })

  # Compile and execute full pipeline
  {:ok, results} = IRPipeline.UnifiedPipeline.execute(workflow)

  # Or compile in stages for debugging
  {:ok, mir} = IRPipeline.UnifiedPipeline.compile_to_mir(workflow)
  {:ok, lir} = IRPipeline.UnifiedPipeline.compile_to_lir(mir)
  {:ok, pvm} = IRPipeline.UnifiedPipeline.compile_to_pvm(lir)
  {:ok, results} = IRPipeline.UnifiedPipeline.execute_pvm(pvm)
  ```

  ## Blackboard Integration

  The pipeline integrates with the MCP Blackboard for:
  - Progress tracking during compilation
  - Artifact caching between stages
  - Result persistence after execution
  - Cross-system coordination

  ## Telemetry

  Emits comprehensive telemetry events:
  - `[:ir_pipeline, :unified, :compile, :start]`
  - `[:ir_pipeline, :unified, :compile, :stop]`
  - `[:ir_pipeline, :unified, :execute, :start]`
  - `[:ir_pipeline, :unified, :execute, :stop]`
  """

  require Logger

  alias HIR.Compiler, as: HIRCompiler
  alias HIR.Workflow
  alias LIR.Case
  alias MIR.Compiler, as: MIRCompiler
  alias MIR.Plan
  alias PVM.Mycelium.Orchestrator
  alias PVM.Program

  @type pipeline_opts :: [
          strategy: atom(),
          cache: boolean(),
          blackboard_frame: String.t(),
          timeout: pos_integer(),
          execution_opts: keyword()
        ]

  @type compilation_result :: %{
          workflow: Workflow.t(),
          mir: Plan.t(),
          lir: Case.t(),
          pvm: Program.t(),
          compilation_time_ms: pos_integer(),
          metadata: map()
        }

  @default_opts [
    strategy: :comprehensive,
    cache: true,
    blackboard_frame: "ir_pipeline",
    timeout: 300_000,
    execution_opts: []
  ]

  # ============================================================================
  # Public API - Workflow Creation
  # ============================================================================

  @doc """
  Create an HIR workflow from parameters.

  ## Parameters

  - `:goal` - High-level goal description (required)
  - `:strategy` - Execution strategy (default: :comprehensive)
  - `:inputs` - List of input specs with name, type, and optional value
  - `:outputs` - List of output specs with name and type
  - `:constraints` - Optional constraints (max_cost_usd, max_time_ms)

  ## Strategies

  - `:comprehensive` - Full investigation with all sources
  - `:quick` - Fast, shallow investigation
  - `:cost_optimized` - Minimize API costs
  - `:stealth` - Minimize footprint
  - `:targeted` - Focus on specific aspects

  ## Examples

      workflow = create_workflow(%{
        goal: "Investigate email security",
        strategy: :comprehensive,
        inputs: [
          %{name: "email", type: :email_address, value: "user@example.com"}
        ],
        outputs: [
          %{name: "risk_report", type: :risk_report}
        ]
      })
  """
  @spec create_workflow(map()) :: Workflow.t()
  def create_workflow(params) do
    %Workflow{
      id: generate_workflow_id(),
      version: "1.0.0",
      goal: Map.fetch!(params, :goal),
      strategy: Map.get(params, :strategy, :comprehensive),
      inputs: Map.get(params, :inputs, []),
      outputs: Map.get(params, :outputs, []),
      constraints: Map.get(params, :constraints, %{}),
      metadata: %{
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        source: :unified_pipeline,
        params: params
      }
    }
  end

  # ============================================================================
  # Public API - Full Pipeline Execution
  # ============================================================================

  @doc """
  Execute the full pipeline from workflow to results.

  This is the primary entry point for end-to-end execution:
  1. Compile HIR workflow to MIR plan
  2. Compile MIR plan to LIR DAG
  3. Compile LIR DAG to PVM program
  4. Execute PVM program via Mycelium orchestrator
  5. Return results with artifacts

  ## Options

  - `:cache` - Cache intermediate artifacts (default: true)
  - `:blackboard_frame` - Blackboard frame for tracking (default: "ir_pipeline")
  - `:timeout` - Overall execution timeout in ms (default: 300_000)
  - `:execution_opts` - Options passed to PVM executor

  ## Examples

      workflow = create_workflow(%{goal: "Investigate email", ...})
      {:ok, results} = execute(workflow)
      # => %{results: [...], execution_time_ms: 5432, artifacts: [...]}
  """
  @spec execute(Workflow.t(), pipeline_opts()) ::
          {:ok, map()} | {:error, term()}
  def execute(%Workflow{} = workflow, opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)
    start_time = System.monotonic_time(:millisecond)

    emit_telemetry(:execute, :start, %{workflow_id: workflow.id, strategy: workflow.strategy})

    result =
      with {:ok, compilation} <- compile_full(workflow, opts),
           {:ok, execution_result} <- execute_pvm(compilation.pvm, opts) do
        total_time = System.monotonic_time(:millisecond) - start_time

        final_result = %{
          results: execution_result,
          compilation: compilation,
          total_time_ms: total_time,
          workflow_id: workflow.id,
          strategy: workflow.strategy
        }

        # Cache results if enabled
        if Map.get(opts, :cache) do
          cache_results(workflow.id, final_result, opts)
        end

        emit_telemetry(:execute, :stop, %{
          workflow_id: workflow.id,
          success: true,
          total_time_ms: total_time
        })

        {:ok, final_result}
      else
        {:error, {stage, reason}} = error ->
          emit_telemetry(:execute, :stop, %{
            workflow_id: workflow.id,
            success: false,
            error_stage: stage,
            error: reason
          })

          error

        {:error, reason} = error ->
          emit_telemetry(:execute, :stop, %{
            workflow_id: workflow.id,
            success: false,
            error: reason
          })

          error
      end

    result
  end

  @doc """
  Compile workflow through all stages without execution.

  Returns the compiled artifacts for inspection or later execution.
  """
  @spec compile_full(Workflow.t(), pipeline_opts()) ::
          {:ok, compilation_result()} | {:error, term()}
  def compile_full(%Workflow{} = workflow, opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)
    start_time = System.monotonic_time(:millisecond)

    emit_telemetry(:compile, :start, %{workflow_id: workflow.id})

    result =
      with {:ok, mir} <- compile_to_mir(workflow, opts),
           {:ok, lir} <- compile_to_lir(mir, opts),
           {:ok, pvm} <- compile_to_pvm(lir, opts) do
        compilation_time = System.monotonic_time(:millisecond) - start_time

        compilation = %{
          workflow: workflow,
          mir: mir,
          lir: lir,
          pvm: pvm,
          compilation_time_ms: compilation_time,
          metadata: %{
            compiled_at: DateTime.utc_now() |> DateTime.truncate(:second),
            mir_operations: length(mir.operations),
            lir_nodes: length(lir.nodes),
            pvm_instructions: length(pvm.instructions)
          }
        }

        emit_telemetry(:compile, :stop, %{
          workflow_id: workflow.id,
          success: true,
          compilation_time_ms: compilation_time
        })

        {:ok, compilation}
      else
        error ->
          emit_telemetry(:compile, :stop, %{
            workflow_id: workflow.id,
            success: false
          })

          error
      end

    result
  end

  # ============================================================================
  # Public API - Individual Stage Compilation
  # ============================================================================

  @doc """
  Compile HIR workflow to MIR plan.

  Transforms high-level user intent into a concrete execution plan
  with phases, operations, and cost estimates.
  """
  @spec compile_to_mir(Workflow.t(), keyword()) ::
          {:ok, Plan.t()} | {:error, term()}
  def compile_to_mir(%Workflow{} = workflow, opts \\ []) do
    Logger.info("[UnifiedPipeline] Compiling HIR to MIR: #{workflow.id}")

    case HIRCompiler.compile_to_mir(workflow) do
      {:ok, mir} = success ->
        if Map.get(opts, :cache) do
          cache_artifact(workflow.id, :mir, mir, opts)
        end

        success

      {:error, reason} ->
        {:error, {:hir_compilation, reason}}
    end
  end

  @doc """
  Compile MIR plan to LIR DAG.

  Transforms the execution plan into a directed acyclic graph
  suitable for parallel execution.
  """
  @spec compile_to_lir(Plan.t(), keyword()) ::
          {:ok, Case.t()} | {:error, term()}
  def compile_to_lir(%Plan{} = plan, opts \\ []) do
    Logger.info("[UnifiedPipeline] Compiling MIR to LIR: #{plan.id}")

    case MIRCompiler.compile_to_lir(plan) do
      {:ok, lir} = success ->
        if Map.get(opts, :cache) do
          cache_artifact(plan.hir_id, :lir, lir, opts)
        end

        success

      {:error, reason} ->
        {:error, {:mir_compilation, reason}}
    end
  end

  @doc """
  Compile LIR DAG to PVM program.

  Final compilation stage producing executable bytecode.
  """
  @spec compile_to_pvm(Case.t(), keyword()) ::
          {:ok, Program.t()} | {:error, term()}
  def compile_to_pvm(%Case{} = lir_case, opts \\ []) do
    Logger.info("[UnifiedPipeline] Compiling LIR to PVM: #{lir_case.id}")

    case Case.compile_to_pvm(lir_case) do
      {:ok, pvm} = success ->
        if Map.get(opts, :cache) do
          cache_artifact(lir_case.mir_id, :pvm, pvm, opts)
        end

        success

      {:error, reason} ->
        {:error, {:lir_compilation, reason}}
    end
  end

  # ============================================================================
  # Public API - PVM Execution
  # ============================================================================

  @doc """
  Execute a compiled PVM program via the Mycelium orchestrator.

  Uses the full mycelium infrastructure for:
  - Distributed execution across agents
  - Blackboard coordination
  - Progress tracking
  - Result aggregation
  """
  @spec execute_pvm(Program.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def execute_pvm(%Program{} = program, opts \\ []) do
    Logger.info("[UnifiedPipeline] Executing PVM program: #{program.id}")

    execution_opts =
      opts
      |> Keyword.get(:execution_opts, [])
      |> Keyword.merge(
        strategy: :adaptive,
        cache_results: true,
        timeout: Keyword.get(opts, :timeout, 300_000)
      )

    Orchestrator.execute(program, execution_opts)
  end

  # ============================================================================
  # Public API - Utility Functions
  # ============================================================================

  @doc """
  Get cached artifacts for a workflow.
  """
  @spec get_cached_artifacts(String.t(), keyword()) ::
          {:ok, map()} | {:error, :not_found}
  def get_cached_artifacts(workflow_id, opts \\ []) do
    frame = Keyword.get(opts, :blackboard_frame, "ir_pipeline")

    with {:ok, mir} <- get_cached_artifact(workflow_id, :mir, frame),
         {:ok, lir} <- get_cached_artifact(workflow_id, :lir, frame),
         {:ok, pvm} <- get_cached_artifact(workflow_id, :pvm, frame) do
      {:ok, %{mir: mir, lir: lir, pvm: pvm}}
    end
  end

  @doc """
  Clear cached artifacts for a workflow.
  """
  @spec clear_cached_artifacts(String.t(), keyword()) :: :ok
  def clear_cached_artifacts(workflow_id, opts \\ []) do
    frame = Keyword.get(opts, :blackboard_frame, "ir_pipeline")

    Enum.each([:mir, :lir, :pvm, :results], fn stage ->
      key = "#{workflow_id}:#{stage}"

      case PrismaticKernel.MCPSafe.blackboard_delete(frame, key) do
        :ok -> :ok
        {:error, :mcp_disabled} -> :ok
        {:error, :blackboard_not_running} -> :ok
        {:error, _reason} -> :ok
      end
    end)

    :ok
  end

  @doc """
  Get pipeline statistics.
  """
  @spec stats(keyword()) :: map()
  def stats(opts \\ []) do
    frame = Keyword.get(opts, :blackboard_frame, "ir_pipeline")

    case PrismaticKernel.MCPSafe.blackboard_frame_stats(frame) do
      {:ok, stats} ->
        stats

      {:error, :mcp_disabled} ->
        %{frame: frame, count: 0, status: :mcp_disabled}

      {:error, :blackboard_not_running} ->
        %{frame: frame, count: 0, status: :blackboard_not_running}

      {:error, _} ->
        %{frame: frame, count: 0, status: :unknown}
    end
  end

  # ============================================================================
  # Private - Caching
  # ============================================================================

  defp cache_artifact(workflow_id, stage, artifact, opts) do
    frame = Keyword.get(opts, :blackboard_frame, "ir_pipeline")
    key = "#{workflow_id}:#{stage}"

    case PrismaticKernel.MCPSafe.blackboard_put(frame, key, artifact, ttl: 7200) do
      {:ok, _} -> :ok
      {:error, :mcp_disabled} ->
        Logger.debug("[UnifiedPipeline] Skipping artifact cache (MCP disabled): #{key}")
        :ok
      {:error, :blackboard_not_running} ->
        Logger.debug("[UnifiedPipeline] Skipping artifact cache (Blackboard down): #{key}")
        :ok
      {:error, reason} ->
        Logger.debug("[UnifiedPipeline] Failed to cache artifact: #{key} - #{inspect(reason)}")
        :ok
    end
  end

  defp cache_results(workflow_id, results, opts) do
    frame = Keyword.get(opts, :blackboard_frame, "ir_pipeline")
    key = "#{workflow_id}:results"

    case PrismaticKernel.MCPSafe.blackboard_put(frame, key, results, ttl: 7200) do
      {:ok, _} -> :ok
      {:error, :mcp_disabled} ->
        Logger.debug("[UnifiedPipeline] Skipping results cache (MCP disabled): #{key}")
        :ok
      {:error, :blackboard_not_running} ->
        Logger.debug("[UnifiedPipeline] Skipping results cache (Blackboard down): #{key}")
        :ok
      {:error, reason} ->
        Logger.debug("[UnifiedPipeline] Failed to cache results: #{key} - #{inspect(reason)}")
        :ok
    end
  end

  defp get_cached_artifact(workflow_id, stage, frame) do
    key = "#{workflow_id}:#{stage}"

    case PrismaticKernel.MCPSafe.blackboard_get(frame, key) do
      {:ok, %{value: artifact}} -> {:ok, artifact}
      {:ok, artifact} -> {:ok, artifact}  # Handle direct value return
      {:error, :not_found} -> {:error, :not_found}
      {:error, :mcp_disabled} -> {:error, :not_found}
      {:error, :blackboard_not_running} -> {:error, :not_found}
      {:error, _reason} -> {:error, :not_found}
    end
  end

  # ============================================================================
  # Private - Utilities
  # ============================================================================

  defp generate_workflow_id do
    timestamp = System.system_time(:millisecond)
    random = :rand.uniform(100_000)
    "workflow_#{timestamp}_#{random}"
  end

  defp emit_telemetry(operation, stage, metadata) do
    :telemetry.execute(
      [:ir_pipeline, :unified, operation, stage],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
