defmodule IRPipeline do
  @moduledoc """
  Complete IR transformation pipeline: HIR → MIR → LIR → PVM → Execution.

  This module orchestrates the entire compilation and execution process,
  from high-level user intent to low-level bytecode execution.

  ## Pipeline Stages

  ```
  Natural Language (LLM)
       ↓
  HIR.Workflow (Intent + Strategy)
       ↓ [HIR.Compiler]
  MIR.Plan (Phases + Operations)
       ↓ [MIR.Compiler]
  LIR.Case (DAG: Nodes + Edges)
       ↓ [PVM.Compiler]
  PVM.Program (Bytecode Instructions)
       ↓ [PVM.Runtime]
  Execution Results
  ```

  ## Usage

  ### Full Pipeline (Natural Language → Results)

  ```elixir
  # From natural language intent
  {:ok, results} = IRPipeline.execute_from_intent(
    "Investigate email security risks",
    strategy: :comprehensive,
    inputs: [email: "target@example.com"],
    constraints: %{max_cost_usd: 5.0, max_time_ms: 300_000}
  )
  ```

  ### Staged Compilation (for debugging/optimization)

  ```elixir
  # Stage 1: Intent → HIR
  {:ok, hir} = IRPipeline.compile_intent_to_hir(intent_text, opts)

  # Stage 2: HIR → MIR
  {:ok, mir} = IRPipeline.compile_hir_to_mir(hir)

  # Stage 3: MIR → LIR
  {:ok, lir} = IRPipeline.compile_mir_to_lir(mir)

  # Stage 4: LIR → PVM
  {:ok, pvm} = IRPipeline.compile_lir_to_pvm(lir)

  # Stage 5: Execute PVM
  {:ok, results} = IRPipeline.execute_pvm(pvm)
  ```

  ### Direct Execution (existing IR.Case)

  ```elixir
  # Execute existing IR.Case
  ir_case = IR.Case.new(...)
  {:ok, results} = IRPipeline.execute_ir_case(ir_case)
  ```

  ## Mycelium Integration

  The pipeline integrates with mycelium for:
  - Agent coordination (AgentSociety)
  - MCP communication (MCPBridge)
  - Resource optimization (ResourceOptimizer)

  ## Error Handling

  Each stage can fail independently:
  - Validation errors return `{:error, reasons}`
  - Compilation errors return `{:error, reason}`
  - Execution errors return `{:error, execution_error}`

  All errors include stage information for debugging.
  """

  require Logger

  alias HIR.Workflow
  alias MIR.Plan
  alias LIR.Case
  alias PVM.Program

  # ============================================================================
  # Full Pipeline Execution
  # ============================================================================

  @doc """
  Executes complete pipeline from natural language intent to results.

  ## Options

  - `:strategy` - Execution strategy (`:comprehensive`, `:quick`, etc.)
  - `:inputs` - Keyword list of inputs (e.g., `[email: "test@example.com"]`)
  - `:constraints` - Execution constraints map
  - `:mycelium` - Enable mycelium integration (default: true)
  - `:trace` - Enable pipeline tracing (default: false)

  ## Returns

  - `{:ok, results}` - Successful execution with results
  - `{:error, {stage, reason}}` - Failure at specific stage
  """
  @spec execute_from_intent(String.t(), keyword()) :: {:ok, map()} | {:error, {atom(), any()}}
  @doc """
  Executes from intent given intent text.

    iex> IRPipeline.execute_from_intent(arg_1, arg_1)
    result

    iex> IRPipeline.execute_from_intent(arg_2, arg_2)
    result

    iex> IRPipeline.execute_from_intent(arg_3, arg_3)
    result
  """
  def execute_from_intent(intent_text, opts \\ []) do
    trace = Keyword.get(opts, :trace, false)

    with {:ok, hir} <- compile_intent_to_hir(intent_text, opts),
         :ok <- maybe_trace(:hir, hir, trace),
         {:ok, mir} <- compile_hir_to_mir(hir),
         :ok <- maybe_trace(:mir, mir, trace),
         {:ok, lir} <- compile_mir_to_lir(mir),
         :ok <- maybe_trace(:lir, lir, trace),
         {:ok, pvm} <- compile_lir_to_pvm(lir),
         :ok <- maybe_trace(:pvm, pvm, trace),
         {:ok, results} <- execute_pvm(pvm, opts) do
      {:ok, results}
    else
      {:error, reason} ->
        Logger.error("Pipeline execution failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # Stage 1: Intent → HIR
  # ============================================================================

  @doc """
  Compiles natural language intent to HIR.Workflow.

  This stage uses LLM to extract intent, strategy, inputs, and outputs.
  """
  @spec compile_intent_to_hir(String.t(), keyword()) ::
          {:ok, Workflow.t()} | {:error, {:hir_generation, String.t()}}
  def compile_intent_to_hir(intent_text, opts) do
    Logger.info("Compiling intent to HIR: #{String.slice(intent_text, 0..50)}...")

    strategy = Keyword.get(opts, :strategy, :comprehensive)
    inputs = Keyword.get(opts, :inputs, [])
    constraints = Keyword.get(opts, :constraints, %{})

    # Extract inputs from keyword list
    input_specs =
      Enum.map(inputs, fn {name, value} ->
        %{
          name: to_string(name),
          type: infer_input_type(value),
          value: value,
          required: true
        }
      end)

    # For now, create HIR directly (later: use LLM for intent extraction)
    hir = %Workflow{
      id: "hir-#{generate_id()}",
      version: "1.0.0",
      goal: intent_text,
      description: "Generated from natural language intent",
      strategy: strategy,
      constraints: constraints,
      inputs: input_specs,
      outputs: [
        %{name: "risk_report", type: :risk_report, description: "Security risk assessment"},
        %{name: "entity_graph", type: :knowledge_graph, description: "Entity relationship graph"}
      ],
      metadata: %{
        author: :llm,
        model: "claude-3-opus-20240229",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        tags: ["auto_generated"],
        priority: :medium
      },
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    case Workflow.validate(hir) do
      :ok ->
        Logger.info("HIR compilation successful: #{hir.id}")
        {:ok, hir}

      {:error, reasons} ->
        {:error, {:hir_generation, Enum.join(reasons, ", ")}}
    end
  end

  # ============================================================================
  # Stage 2: HIR → MIR
  # ============================================================================

  @doc """
  Compiles HIR.Workflow to MIR.Plan.
  """
  @spec compile_hir_to_mir(Workflow.t()) :: {:ok, Plan.t()} | {:error, {:mir_compilation, String.t()}}
  @doc """
  Executes compile hir to mir.

    iex> IRPipeline.compile_hir_to_mir(match_1)
    result

    iex> IRPipeline.compile_hir_to_mir(match_2)
    result

    iex> IRPipeline.compile_hir_to_mir(match_3)
    result
  """
  def compile_hir_to_mir(%Workflow{} = hir) do
    Logger.info("Compiling HIR to MIR: #{hir.id}")

    case Workflow.compile_to_mir(hir) do
      {:ok, mir} ->
        Logger.info("MIR compilation successful: #{mir.id}")
        {:ok, mir}

      {:error, reason} ->
        {:error, {:mir_compilation, reason}}
    end
  end

  # ============================================================================
  # Stage 3: MIR → LIR
  # ============================================================================

  @doc """
  Compiles MIR.Plan to LIR.Case.
  """
  @spec compile_mir_to_lir(Plan.t()) :: {:ok, Case.t()} | {:error, {:lir_compilation, String.t()}}
  @doc """
  Executes compile mir to lir.

    iex> IRPipeline.compile_mir_to_lir(match_1)
    result

    iex> IRPipeline.compile_mir_to_lir(match_2)
    result

    iex> IRPipeline.compile_mir_to_lir(match_3)
    result
  """
  def compile_mir_to_lir(%Plan{} = mir) do
    Logger.info("Compiling MIR to LIR: #{mir.id}")

    case Plan.compile_to_lir(mir) do
      {:ok, lir} ->
        Logger.info("LIR compilation successful: #{lir.id}")
        {:ok, lir}

      {:error, reason} ->
        {:error, {:lir_compilation, reason}}
    end
  end

  # ============================================================================
  # Stage 4: LIR → PVM
  # ============================================================================

  @doc """
  Compiles LIR.Case to PVM.Program.
  """
  @spec compile_lir_to_pvm(Case.t()) :: {:ok, Program.t()} | {:error, {:pvm_compilation, String.t()}}
  @doc """
  Executes compile lir to pvm.

    iex> IRPipeline.compile_lir_to_pvm(match_1)
    result

    iex> IRPipeline.compile_lir_to_pvm(match_2)
    result

    iex> IRPipeline.compile_lir_to_pvm(match_3)
    result
  """
  def compile_lir_to_pvm(%Case{} = lir) do
    Logger.info("Compiling LIR to PVM: #{lir.id}")

    case Case.compile_to_pvm(lir) do
      {:ok, pvm} ->
        Logger.info("PVM compilation successful: #{Map.get(pvm, :id, "unknown")}")
        {:ok, pvm}

      {:error, reason} ->
        {:error, {:pvm_compilation, reason}}
    end
  end

  # ============================================================================
  # Stage 5: Execute PVM
  # ============================================================================

  @doc """
  Executes PVM.Program and returns results.
  """
  @spec execute_pvm(Program.t(), keyword()) :: {:ok, map()} | {:error, {:execution, any()}}
  @doc """
  Executes pvm.

    iex> IRPipeline.execute_pvm(match_1, arg_1)
    result

    iex> IRPipeline.execute_pvm(match_2, arg_2)
    result

    iex> IRPipeline.execute_pvm(match_3, arg_3)
    result
  """
  def execute_pvm(%Program{} = pvm, opts \\ []) do
    Logger.info("Executing PVM program")

    mycelium_enabled = Keyword.get(opts, :mycelium, true)

    # Initialize mycelium coordination if enabled
    if mycelium_enabled do
      initialize_mycelium_coordination(pvm)
    end

    # Execute using existing PVM.Runtime
    case PVM.Runtime.execute(pvm) do
      {:ok, results} ->
        Logger.info("PVM execution successful")
        {:ok, results}

      {:error, reason} ->
        Logger.error("PVM execution failed: #{inspect(reason)}")
        {:error, {:execution, reason}}
    end
  end

  # ============================================================================
  # Direct IR.Case Execution (backward compatibility)
  # ============================================================================

  @doc """
  Executes existing IR.Case directly (bypass HIR/MIR stages).

  This provides backward compatibility with existing IR cases.
  """
  @spec execute_ir_case(IR.Case.t(), keyword()) :: {:ok, map()} | {:error, {:execution, any()}}
  @doc """
  Executes ir case.

    iex> IRPipeline.execute_ir_case(match_1, arg_1)
    result

    iex> IRPipeline.execute_ir_case(match_2, arg_2)
    result

    iex> IRPipeline.execute_ir_case(match_3, arg_3)
    result
  """
  def execute_ir_case(%IR.Case{} = ir_case, opts \\ []) do
    Logger.info("Executing IR.Case directly: #{ir_case.case_id}")

    # Convert IR.Case → LIR.Case → PVM → Execute
    lir = Case.from_ir_case(ir_case)

    with {:ok, pvm} <- compile_lir_to_pvm(lir),
         {:ok, results} <- execute_pvm(pvm, opts) do
      {:ok, results}
    end
  end

  # ============================================================================
  # Pipeline Introspection
  # ============================================================================

  @doc """
  Compiles through all stages without executing.

  Useful for validation and cost estimation.
  """
  @spec compile_only(String.t(), keyword()) ::
          {:ok, %{hir: Workflow.t(), mir: Plan.t(), lir: Case.t(), pvm: Program.t()}}
          | {:error, {atom(), any()}}
  def compile_only(intent_text, opts \\ []) do
    with {:ok, hir} <- compile_intent_to_hir(intent_text, opts),
         {:ok, mir} <- compile_hir_to_mir(hir),
         {:ok, lir} <- compile_mir_to_lir(mir),
         {:ok, pvm} <- compile_lir_to_pvm(lir) do
      {:ok, %{hir: hir, mir: mir, lir: lir, pvm: pvm}}
    end
  end

  @doc """
  Estimates cost and time without executing.
  """
  @spec estimate(String.t(), keyword()) ::
          {:ok, %{cost_usd: float(), time_ms: pos_integer()}} | {:error, any()}
  def estimate(intent_text, opts \\ []) do
    with {:ok, %{mir: mir}} <- compile_only(intent_text, opts) do
      estimate = mir.cost_estimate

      {:ok,
       %{
         cost_usd: estimate.total_cost_usd,
         time_ms: estimate.estimated_time_ms,
         operation_count: estimate.operation_count,
         within_budget: estimate.within_budget,
         within_time: estimate.within_time
       }}
    end
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp generate_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp infer_input_type(value) when is_binary(value) do
    cond do
      String.contains?(value, "@") -> :email_address
      String.match?(value, ~r/^\d+\.\d+\.\d+\.\d+$/) -> :ip_address
      String.match?(value, ~r/^\+?\d+$/) -> :phone_number
      true -> :text
    end
  end

  defp infer_input_type(_), do: :text

  defp maybe_trace(stage, data, true) do
    Logger.info("Pipeline trace [#{stage}]: #{inspect(data, limit: 5, printable_limit: 100)}")
    :ok
  end

  defp maybe_trace(_, _, false), do: :ok

  defp initialize_mycelium_coordination(pvm) do
    # Extract coordination context from PVM metadata
    coordination_id = get_in(pvm, [:metadata, :coordination_id])

    if coordination_id do
      Logger.info("Mycelium coordination active: #{coordination_id}")

      # Initialize ETS table if not exists
      unless :ets.info(:investigation_contexts) != :undefined do
        :ets.new(:investigation_contexts, [:set, :public, :named_table])
      end

      :ok
    else
      Logger.debug("No mycelium coordination required")
      :ok
    end
  end

  @doc """
  Full pipeline with mycelium coordination enabled.

  This is the recommended entry point for investigations requiring
  multi-agent coordination.
  """
  @spec execute_with_mycelium(String.t(), keyword()) ::
          {:ok, %{results: map(), coordination_id: String.t()}} | {:error, {atom(), any()}}
  def execute_with_mycelium(intent_text, opts \\ []) do
    Logger.info("[IRPipeline] Executing with full mycelium orchestration")

    with {:ok, hir} <- compile_intent_to_hir(intent_text, opts),
         {:ok, coord_id} <- IRPipeline.MyceliumCoordinator.init_investigation(hir),
         {:ok, mir} <- compile_hir_to_mir(hir),
         {:ok, _agents} <- IRPipeline.MyceliumCoordinator.allocate_agents(mir, coord_id),
         {:ok, lir} <- compile_mir_to_lir(mir),
         {:ok, pvm} <- compile_lir_to_pvm(lir),
         pvm_with_coord <- put_in(pvm, [:metadata, :coordination_id], coord_id),
         # Use PVM.Mycelium.Orchestrator for distributed execution
         {:ok, results} <- PVM.Mycelium.Orchestrator.execute(pvm_with_coord, opts),
         :ok <- IRPipeline.MyceliumCoordinator.track_execution(lir, results, coord_id),
         :ok <- IRPipeline.MyceliumCoordinator.complete_investigation(results, coord_id) do
      Logger.info("[IRPipeline] Mycelium orchestrated execution completed successfully")
      {:ok, %{results: results, coordination_id: coord_id}}
    end
  end

  @doc """
  Execute PVM program with full mycelium orchestration (direct PVM input).

  This variant accepts a PVM.Program directly and orchestrates distributed
  execution via the mycelium network.

  ## Options

  - `:strategy` - Execution strategy (`:sequential`, `:parallel`, `:adaptive`)
  - `:max_agents` - Maximum agents to allocate
  - `:priority` - Execution priority (`:low`, `:normal`, `:high`, `:critical`)
  - `:cache_results` - Enable result caching (default: true)
  - `:timeout` - Overall execution timeout in ms

  ## Returns

  - `{:ok, results}` - Execution completed via mycelium orchestration
  - `{:error, reason}` - Execution failed

  ## Examples

      # Adaptive execution (recommended)
      {:ok, results} = IRPipeline.execute_pvm_with_mycelium(pvm,
        strategy: :adaptive,
        cache_results: true
      )

      # High-priority parallel execution
      {:ok, results} = IRPipeline.execute_pvm_with_mycelium(pvm,
        strategy: :parallel,
        max_agents: 10,
        priority: :high
      )
  """
  @spec execute_pvm_with_mycelium(Program.t(), keyword()) :: {:ok, map()} | {:error, any()}
  @doc """
  Executes pvm with mycelium.

    iex> IRPipeline.execute_pvm_with_mycelium(match_1, arg_1)
    result

    iex> IRPipeline.execute_pvm_with_mycelium(match_2, arg_2)
    result

    iex> IRPipeline.execute_pvm_with_mycelium(match_3, arg_3)
    result
  """
  def execute_pvm_with_mycelium(%Program{} = pvm, opts \\ []) do
    Logger.info("[IRPipeline] Executing PVM with mycelium orchestration: #{pvm.id}")
    PVM.Mycelium.Orchestrator.execute(pvm, opts)
  end
end
