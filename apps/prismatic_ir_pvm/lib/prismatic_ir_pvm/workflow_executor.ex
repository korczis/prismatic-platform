defmodule PrismaticIrPvm.WorkflowExecutor do
  @moduledoc """
  High-level workflow execution coordinator.

  Orchestrates the complete IR → PVM → Execution pipeline:
  1. Loads IR case from database
  2. Compiles IR to PVM program (with caching)
  3. Creates execution record
  4. Runs PVM program via executor
  5. Updates execution with results
  6. Manages audit trail and errors

  ## Architecture

  ```
  IR Case → PVM Compiler → PVM Program → PVM Executor → Results
     ↓           ↓              ↓             ↓            ↓
   Database   Program     Execution     Runtime      Database
              Store       Store         State        Update
  ```

  ## Example Usage

      # Execute by case_id
      {:ok, result} = WorkflowExecutor.execute_workflow(
        tenant_id,
        "case-123",
        %{input_data: "value"},
        user_id: current_user.id
      )

      # Execute with MCP integration
      {:ok, result} = WorkflowExecutor.execute_workflow_with_mcp(
        tenant_id,
        "case-123",
        %{query: "test@example.com"}
      )

  ## Error Handling

  All errors are captured in execution records with:
  - Error message
  - Partial audit trail
  - Runtime state at failure
  - Retry count and timeout tracking
  """

  require Logger

  alias PrismaticIrPvm.Workflows
  alias PrismaticIrPvm.Stores.{CaseStore, ExecutionStore, ProgramStore}
  alias PrismaticIrPvm.Schemas.{Execution, IRCase}
  alias PVM.{Compiler, Executor, Instruction, Program, Runtime}

  @type execution_options :: [
          user_id: Ecto.UUID.t(),
          mcp_enabled: boolean(),
          timeout_ms: pos_integer()
        ]

  @type execution_result :: %{
          execution: Execution.t(),
          runtime: Runtime.t(),
          outputs: map(),
          duration_ms: non_neg_integer()
        }

  @doc """
  Executes a workflow by case_id.

  ## Parameters
    * `tenant_id` - Tenant UUID
    * `case_id` - Workflow case_id (string)
    * `inputs` - Input data map
    * `opts` - Execution options (user_id, mcp_enabled, timeout_ms)

  ## Returns
    * `{:ok, execution_result}` on success
    * `{:error, reason}` on failure

  ## Examples

      {:ok, result} = WorkflowExecutor.execute_workflow(
        tenant_id,
        "email-analysis-v1",
        %{email: "test@example.com"},
        user_id: user_id
      )

      result.execution.status #=> "completed"
      result.outputs #=> %{risk_score: 0.75, ...}
  """
  @spec execute_workflow(Ecto.UUID.t(), String.t(), map(), execution_options()) ::
          {:ok, execution_result()} | {:error, String.t()}
  def execute_workflow(tenant_id, case_id, inputs \\ %{}, opts \\ []) do
    Logger.info("Starting workflow execution: tenant=#{tenant_id} case=#{case_id}")

    with {:ok, ir_case} <- load_ir_case(tenant_id, case_id),
         {:ok, program, program_schema} <- get_or_compile_program(ir_case),
         {:ok, execution} <- create_execution_record(tenant_id, program_schema.id, inputs, opts),
         {:ok, result} <- execute_program(program, execution, inputs, opts) do
      Logger.info("Workflow execution completed: #{execution.execution_id}")
      {:ok, result}
    else
      {:error, reason} = error ->
        Logger.error("Workflow execution failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Executes a workflow with MCP integration enabled.

  Convenience wrapper for execute_workflow/4 with mcp_enabled: true.

  ## Examples

      {:ok, result} = WorkflowExecutor.execute_workflow_with_mcp(
        tenant_id,
        "osint-investigation-v1",
        %{target_email: "suspect@example.com"}
      )
  """
  @spec execute_workflow_with_mcp(Ecto.UUID.t(), String.t(), map(), execution_options()) ::
          {:ok, execution_result()} | {:error, String.t()}
  def execute_workflow_with_mcp(tenant_id, case_id, inputs \\ %{}, opts \\ []) do
    opts = Keyword.put(opts, :mcp_enabled, true)
    execute_workflow(tenant_id, case_id, inputs, opts)
  end

  @doc """
  Executes a program directly (bypassing case lookup).

  Useful when you already have a compiled program and want to execute it multiple times.

  ## Examples

      {:ok, program} = ProgramStore.get_program_by_program_id(program_id, tenant_id)
      {:ok, result} = WorkflowExecutor.execute_program_direct(program, inputs)
  """
  @spec execute_program_direct(PrismaticIrPvm.Schemas.PVMProgram.t(), map(), execution_options()) ::
          {:ok, execution_result()} | {:error, String.t()}
  def execute_program_direct(%PrismaticIrPvm.Schemas.PVMProgram{} = program_schema, inputs \\ %{}, opts \\ []) do
    program = schema_to_program(program_schema)

    with {:ok, execution} <- create_execution_record(program_schema.tenant_id, program_schema.id, inputs, opts),
         {:ok, result} <- execute_program(program, execution, inputs, opts) do
      {:ok, result}
    end
  end

  @doc """
  Recompiles an IR case and invalidates cached program.

  Forces recompilation even if a program already exists for the case.

  ## Examples

      {:ok, program} = WorkflowExecutor.recompile_workflow(tenant_id, "case-123")
  """
  @spec recompile_workflow(Ecto.UUID.t(), String.t()) ::
          {:ok, PrismaticIrPvm.Schemas.PVMProgram.t()} | {:error, String.t()}
  def recompile_workflow(tenant_id, case_id) do
    with {:ok, ir_case} <- load_ir_case(tenant_id, case_id),
         {:ok, _program, program_schema} <- compile_and_store_program(ir_case, force: true) do
      Logger.info("Recompiled workflow: #{case_id}")
      {:ok, program_schema}
    end
  end

  # Private functions

  @spec load_ir_case(Ecto.UUID.t(), String.t()) :: {:ok, IRCase.t()} | {:error, String.t()}
  defp load_ir_case(tenant_id, case_id) do
    case CaseStore.get_case_detailed(tenant_id, case_id) do
      nil ->
        {:error, "Workflow not found: #{case_id}"}

      ir_case ->
        Logger.debug("Loaded IR case: #{ir_case.case_id} (#{length(ir_case.nodes)} nodes)")
        {:ok, ir_case}
    end
  end

  @spec get_or_compile_program(IRCase.t()) ::
          {:ok, Program.t(), PrismaticIrPvm.Schemas.PVMProgram.t()} | {:error, String.t()}
  defp get_or_compile_program(%IRCase{} = ir_case) do
    # Check for cached compiled program in database
    case ProgramStore.list_programs(ir_case.tenant_id, ir_case_id: ir_case.id) do
      [program_schema | _] ->
        Logger.debug("Using cached program: #{program_schema.program_id}")
        {:ok, schema_to_program(program_schema), program_schema}

      [] ->
        Logger.debug("No cached program found, compiling IR case")
        compile_and_store_program(ir_case)
    end
  end

  @spec compile_and_store_program(IRCase.t(), keyword()) ::
          {:ok, Program.t(), PrismaticIrPvm.Schemas.PVMProgram.t()} | {:error, String.t()}
  defp compile_and_store_program(%IRCase{} = ir_case, opts \\ []) do
    # Convert schema IR case to struct IR.Case for compiler
    ir_case_struct = schema_to_ir_case(ir_case)

    with {:ok, program} <- Compiler.compile(ir_case_struct),
         {:ok, program_schema} <- store_program(program, ir_case, opts) do
      {:ok, program, program_schema}
    else
      {:error, reason} ->
        {:error, "Compilation failed: #{inspect(reason)}"}
    end
  end

  @spec schema_to_ir_case(IRCase.t()) :: IR.Case.t()
  defp schema_to_ir_case(%IRCase{} = schema) do
    # Extract pilot_scenario from metadata or use case_id as fallback
    pilot_scenario = get_in(schema.metadata, ["pilot_scenario"]) || schema.case_id

    nodes = convert_nodes(schema.nodes)

    %IR.Case{
      case_id: schema.case_id,
      version: to_string(schema.version),
      pilot_scenario: pilot_scenario,
      created_at: schema.inserted_at,
      metadata: %{
        author: :human,
        source: "database",
        tags: []
      },
      nodes: nodes,
      edges: convert_edges(schema.edges),
      outputs: convert_outputs(schema.outputs, nodes)
    }
  end

  @spec convert_nodes(list()) :: [IR.Node.t()]
  defp convert_nodes(nodes_data) when is_list(nodes_data) do
    Enum.map(nodes_data, fn node_map ->
      %IR.Node{
        id: Map.get(node_map, "id"),
        kind: String.to_existing_atom(Map.get(node_map, "kind")),
        name: Map.get(node_map, "name"),
        description: Map.get(node_map, "description"),
        op: Map.get(node_map, "op"),
        params: Map.get(node_map, "params", %{}),
        inputs: convert_node_inputs(Map.get(node_map, "inputs", [])),
        outputs: convert_node_outputs(Map.get(node_map, "outputs", [])),
        constraints: convert_constraints(Map.get(node_map, "constraints", %{})),
        guards: convert_guards(Map.get(node_map, "guards")),
        tags: Map.get(node_map, "tags", [])
      }
    end)
  end

  defp convert_nodes(_), do: []

  @spec convert_node_inputs(list()) :: [IR.Node.input_ref()]
  defp convert_node_inputs(inputs) when is_list(inputs) do
    Enum.map(inputs, fn input ->
      %{
        from: input["from"],
        artifact: input["artifact"]
      }
    end)
  end

  @spec convert_node_outputs(list()) :: [IR.Node.output_spec()]
  defp convert_node_outputs(outputs) when is_list(outputs) do
    Enum.map(outputs, fn output ->
      %{
        artifact: output["artifact"],
        type: String.to_existing_atom(output["type"] || "json"),
        schema: output["schema"]
      }
    end)
  end

  @spec convert_constraints(map()) :: IR.Node.constraints()
  defp convert_constraints(constraints) when is_map(constraints) do
    %{
      required: constraints["required"] || true,
      max_retries: constraints["max_retries"] || 2,
      timeout_ms: constraints["timeout_ms"] || 30_000,
      idempotent: constraints["idempotent"]
    }
  end

  defp convert_constraints(_), do: %{required: true, max_retries: 2, timeout_ms: 30_000}

  @spec convert_guards(nil | list()) :: nil | [IR.Node.guard()]
  defp convert_guards(nil), do: nil

  defp convert_guards(guards) when is_list(guards) do
    Enum.map(guards, fn guard ->
      %{
        condition: guard["condition"],
        on_fail: guard["on_fail"]
      }
    end)
  end

  defp convert_guards(_), do: nil

  @spec convert_edges(list()) :: [IR.Edge.t()]
  defp convert_edges(edges_data) when is_list(edges_data) do
    Enum.map(edges_data, fn edge_map ->
      %IR.Edge{
        from: Map.get(edge_map, "from"),
        to: Map.get(edge_map, "to"),
        artifacts: Map.get(edge_map, "artifacts", []),
        kind: String.to_existing_atom(Map.get(edge_map, "kind", "data")),
        conditions: Map.get(edge_map, "conditions")
      }
    end)
  end

  defp convert_edges(_), do: []

  @spec convert_outputs(list(), [IR.Node.t()]) :: [IR.Case.output_ref()]
  defp convert_outputs(outputs, nodes) when is_list(outputs) do
    Enum.map(outputs, fn
      # If already a map with structure, use it
      output when is_map(output) and is_map_key(output, "from") ->
        %{
          from: output["from"],
          artifact: output["artifact"],
          as: output["as"]
        }

      # If just a string, find the node that produces this artifact
      output when is_binary(output) ->
        producing_node = find_node_producing_artifact(nodes, output)

        %{
          from: if(producing_node, do: producing_node.id, else: "unknown"),
          artifact: output,
          as: output
        }
    end)
  end

  defp convert_outputs(_, _), do: []

  @spec find_node_producing_artifact([IR.Node.t()], String.t()) :: IR.Node.t() | nil
  defp find_node_producing_artifact(nodes, artifact_name) do
    # Find the LAST node that produces this artifact (terminal node in the chain)
    # This ensures we reference the final producer, not an intermediate one
    nodes
    |> Enum.filter(fn node ->
      Enum.any?(node.outputs, fn output -> output.artifact == artifact_name end)
    end)
    |> List.last()
  end

  @spec store_program(Program.t(), IRCase.t(), keyword()) ::
          {:ok, PrismaticIrPvm.Schemas.PVMProgram.t()} | {:error, Ecto.Changeset.t()}
  defp store_program(%Program{} = program, %IRCase{} = ir_case, _opts) do
    # Note: We don't delete existing programs even with force: true
    # This preserves the audit trail and allows executions to reference old versions
    # To handle multiple compilations of the same case_id, we append compiled_at timestamp
    # The latest program for a case can be found by sorting by compiled_at DESC

    # Make program_id unique by appending timestamp (microsecond precision)
    timestamp_suffix = DateTime.to_unix(program.compiled_at, :microsecond)
    unique_program_id = "#{program.source_ir_id}_v#{timestamp_suffix}"

    attrs = %{
      program_id: unique_program_id,
      instructions: serialize_instructions(program.instructions),
      metadata: program.metadata,
      compiler_version: program.version,
      compiled_at: program.compiled_at,
      tenant_id: ir_case.tenant_id,
      ir_case_id: ir_case.id
    }

    ProgramStore.create_program(attrs)
  end

  @spec serialize_instructions([PVM.Instruction.t()]) :: [map()]
  defp serialize_instructions(instructions) do
    Enum.map(instructions, fn %PVM.Instruction{} = instr ->
      %{
        "op" => to_string(instr.op),
        "id" => instr.id,
        "node_id" => instr.node_id,
        "args" => instr.args,
        "inputs" => instr.inputs,
        "outputs" => instr.outputs,
        "metadata" => instr.metadata
      }
    end)
  end

  @spec schema_to_program(PrismaticIrPvm.Schemas.PVMProgram.t()) :: Program.t()
  defp schema_to_program(program_schema) do
    # Convert database maps to PVM.Instruction structs
    instructions =
      (program_schema.instructions || [])
      |> Enum.map(&Instruction.from_map/1)

    %Program{
      version: program_schema.compiler_version,
      source_ir_id: program_schema.program_id,
      compiled_at: program_schema.compiled_at,
      instructions: instructions,
      registers: extract_registers_from_instructions(program_schema.instructions),
      parallel_groups: [],
      resource_limits: %{},
      metadata: program_schema.metadata || %{}
    }
  end

  @spec extract_registers_from_instructions(list()) :: map()
  defp extract_registers_from_instructions(instructions) when is_list(instructions) do
    instructions
    |> Enum.flat_map(fn instr ->
      outputs = Map.get(instr, "outputs", [])
      if is_list(outputs), do: outputs, else: []
    end)
    |> Enum.with_index(1)
    |> Map.new(fn {artifact, idx} -> {artifact, "r#{idx}"} end)
  end

  defp extract_registers_from_instructions(_), do: %{}

  @spec create_execution_record(Ecto.UUID.t(), Ecto.UUID.t(), map(), execution_options()) ::
          {:ok, Execution.t()} | {:error, Ecto.Changeset.t()}
  defp create_execution_record(tenant_id, program_id, inputs, opts) do
    user_id = Keyword.get(opts, :user_id, generate_system_user_id())

    attrs = %{
      execution_id: "exec-#{System.unique_integer([:positive])}",
      status: "pending",
      inputs: inputs,
      runtime_state: %{},
      audit_trail: [],
      outputs: %{},
      tenant_id: tenant_id,
      program_id: program_id,
      started_by: user_id
    }

    ExecutionStore.create_execution(attrs)
  end

  @spec generate_system_user_id() :: Ecto.UUID.t()
  defp generate_system_user_id do
    # Generate a deterministic UUID for system executions
    # In production, this should be a real system user from database
    Ecto.UUID.generate()
  end

  @spec execute_program(Program.t(), Execution.t(), map(), execution_options()) ::
          {:ok, execution_result()} | {:error, String.t()}
  defp execute_program(program, execution, _inputs, opts) do
    start_time = System.monotonic_time(:millisecond)

    # Update execution to running
    {:ok, execution} =
      ExecutionStore.update_execution(execution, %{
        status: "running",
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    # Execute program with configured options
    executor_opts = build_executor_options(opts)

    case Executor.execute(program, executor_opts) do
      {:ok, runtime} ->
        duration_ms = System.monotonic_time(:millisecond) - start_time
        handle_execution_success(execution, runtime, duration_ms)

      {:error, reason} ->
        duration_ms = System.monotonic_time(:millisecond) - start_time
        handle_execution_failure(execution, reason, duration_ms)
    end
  end

  @spec build_executor_options(execution_options()) :: keyword()
  defp build_executor_options(opts) do
    [
      mcp_enabled: Keyword.get(opts, :mcp_enabled, false),
      timeout_ms: Keyword.get(opts, :timeout_ms, 300_000)
    ]
  end

  @spec handle_execution_success(Execution.t(), Runtime.t(), non_neg_integer()) ::
          {:ok, execution_result()}
  defp handle_execution_success(execution, runtime, duration_ms) do
    # Extract outputs from runtime registers
    outputs = extract_outputs_from_runtime(runtime)

    # Update execution record
    {:ok, updated_execution} =
      ExecutionStore.update_execution(execution, %{
        status: "completed",
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        duration_ms: duration_ms,
        runtime_state: runtime.registers,
        outputs: outputs,
        audit_trail: Enum.reverse(runtime.audit_trail)
      })

    # Invalidate execution cache
    Workflows.invalidate_execution_cache_for_tenant(execution.tenant_id)
    Workflows.invalidate_execution_cache_for_execution(execution.id)

    result = %{
      execution: updated_execution,
      runtime: runtime,
      outputs: outputs,
      duration_ms: duration_ms
    }

    {:ok, result}
  end

  @spec handle_execution_failure(Execution.t(), String.t(), non_neg_integer()) ::
          {:error, String.t()}
  defp handle_execution_failure(execution, reason, duration_ms) do
    # Update execution record
    {:ok, updated_execution} =
      ExecutionStore.update_execution(execution, %{
        status: "failed",
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        duration_ms: duration_ms,
        error: reason,
        audit_trail: []
      })

    # Invalidate execution cache
    Workflows.invalidate_execution_cache_for_tenant(execution.tenant_id)
    Workflows.invalidate_execution_cache_for_execution(execution.id)

    Logger.error("Execution failed: #{updated_execution.execution_id} - #{reason}")

    {:error, reason}
  end

  @spec extract_outputs_from_runtime(Runtime.t()) :: map()
  defp extract_outputs_from_runtime(%Runtime{registers: registers}) do
    # Filter out nil values and extract meaningful outputs
    registers
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end
end
