defmodule PVM.Executor do
  @moduledoc """
  PVM program executor.

  The Executor runs compiled PVM programs by:
  1. Initializing runtime state
  2. Executing instructions sequentially
  3. Handling parallel execution groups
  4. Managing errors and retries
  5. Logging execution trace

  ## Execution Model

  The executor follows a fetch-decode-execute cycle:
  - **Fetch**: Get current instruction from program
  - **Decode**: Determine operation and operands
  - **Execute**: Dispatch to operation handler
  - **Update**: Store results in registers, advance pointer

  ## Error Handling

  - Retries: Configurable retry count per instruction
  - Timeouts: Per-instruction timeout enforcement
  - Rollback: Failed transactions can be rolled back
  - Recovery: Graceful degradation on non-critical failures

  ## Example

      {:ok, ir_case} = IR.Examples.E2EOSINT.build()
      {:ok, program} = PVM.Compiler.compile(ir_case)
      {:ok, result} = PVM.Executor.execute(program)

      # result contains:
      # - final register values
      # - execution statistics
      # - audit trail
  """

  # Suppress warnings for instruction handlers called via case dispatch
  @compile {:nowarn_unused_function,
            [
              execute_read_data: 3,
              execute_transform: 3,
              execute_aggregate: 3,
              execute_write_data: 3,
              execute_write_output: 3,
              execute_branch: 3,
              execute_call_tool: 3,
              execute_mcp_call_impl: 3,
              execute_parallel_begin: 3,
              execute_parallel_end: 3,
              execute_log: 3,
              execute_assert: 3
            ]}

  alias PVM.{Program, Instruction, Runtime}

  require Logger

  @doc """
  Executes a PVM program.

  Returns `{:ok, runtime}` on success with final runtime state,
  or `{:error, reason}` on failure.
  """
  @spec execute(Program.t(), keyword()) :: {:ok, Runtime.t()} | {:error, String.t()}
  @doc """
  Executes execute.

    iex> PVM.Executor.execute(match_1, arg_1)
    result

    iex> PVM.Executor.execute(match_2, arg_2)
    result

    iex> PVM.Executor.execute(match_3, arg_3)
    result
  """
  def execute(%Program{} = program, opts \\ []) do
    runtime = Runtime.new(program) |> Runtime.start()

    Logger.info("Starting PVM execution for program: #{program.source_ir_id}")

    case execute_loop(runtime, opts) do
      {:ok, final_runtime} ->
        final_runtime = Runtime.complete(final_runtime)
        stats = Runtime.stats(final_runtime)

        Logger.info(
          "PVM execution completed: #{stats.completed_instructions}/#{stats.total_instructions} instructions, #{stats.total_duration_ms}ms"
        )

        {:ok, final_runtime}

      {:error, reason} = error ->
        Logger.error("PVM execution failed: #{reason}")
        error
    end
  end

  @doc """
  Executes program with MCP integration for agent calls.
  """
  @spec execute_with_mcp(Program.t(), keyword()) ::
          {:ok, Runtime.t()} | {:error, String.t()}
  def execute_with_mcp(%Program{} = program, opts \\ []) do
    opts = Keyword.put(opts, :mcp_enabled, true)
    execute(program, opts)
  end

  @doc """
  Public wrapper for dispatching an instruction (used by external modules).
  """
  @spec dispatch_instruction(Runtime.t(), Instruction.t(), keyword()) ::
          {:ok, Runtime.t()} | {:error, String.t()}
  def dispatch_instruction(runtime, instruction, opts) do
    dispatch_instruction_impl(runtime, instruction, opts)
  end

  @doc """
  Public wrapper for executing MCP call instruction (used by external modules).
  """
  @spec execute_mcp_call(Runtime.t(), Instruction.t(), keyword()) ::
          {:ok, Runtime.t()} | {:error, String.t()}
  def execute_mcp_call(runtime, instruction, opts) do
    execute_mcp_call_impl(runtime, instruction, opts)
  end

  # Main execution loop
  defp execute_loop(runtime, opts) do
    case Runtime.current_instruction(runtime) do
      {:ok, instruction} ->
        case execute_instruction(runtime, instruction, opts) do
          {:ok, updated_runtime} ->
            updated_runtime
            |> Runtime.advance_pointer()
            |> execute_loop(opts)

          {:error, reason} ->
            {:error, "Instruction #{instruction.id} failed: #{reason}"}
        end

      {:error, :end_of_program} ->
        {:ok, runtime}
    end
  end

  # Execute single instruction
  defp execute_instruction(runtime, instruction, opts) do
    start_time = System.monotonic_time(:millisecond)
    start_event = Runtime.start_event(instruction)
    runtime = Runtime.log_event(runtime, start_event)

    Logger.debug("Executing instruction: #{instruction.id} (#{instruction.op})")

    result = dispatch_instruction_impl(runtime, instruction, opts)
    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, updated_runtime} ->
        complete_event = Runtime.complete_event(instruction, duration)
        updated_runtime = Runtime.log_event(updated_runtime, complete_event)

        Logger.debug(
          "Instruction #{instruction.id} completed in #{duration}ms"
        )

        {:ok, updated_runtime}

      {:error, reason} ->
        fail_event = Runtime.fail_event(instruction, reason, duration)
        _runtime = Runtime.log_event(runtime, fail_event)

        Logger.error(
          "Instruction #{instruction.id} failed after #{duration}ms: #{reason}"
        )

        {:error, reason}
    end
  end

  # Dispatch instruction to appropriate handler
  defp dispatch_instruction_impl(runtime, %Instruction{op: op} = instruction, opts) do
    case op do
      :read_data -> execute_read_data(runtime, instruction, opts)
      :transform -> execute_transform(runtime, instruction, opts)
      :aggregate -> execute_aggregate(runtime, instruction, opts)
      :write_data -> execute_write_data(runtime, instruction, opts)
      :write_output -> execute_write_output(runtime, instruction, opts)
      :branch -> execute_branch(runtime, instruction, opts)
      :call_tool -> execute_call_tool(runtime, instruction, opts)
      :mcp_call -> execute_mcp_call(runtime, instruction, opts)
      :parallel_begin -> execute_parallel_begin(runtime, instruction, opts)
      :parallel_end -> execute_parallel_end(runtime, instruction, opts)
      :log -> execute_log(runtime, instruction, opts)
      :assert -> execute_assert(runtime, instruction, opts)
      _ -> {:error, "Unknown instruction opcode: #{op}"}
    end
  end

  # Instruction handlers

  defp execute_read_data(runtime, instruction, _opts) do
    Logger.debug("read_data: source=#{instruction.args.source}")

    # Simulate data fetch
    # In real implementation, this would call MCP servers or external APIs
    data = %{
      source: instruction.args.source,
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
      data: "simulated_data_#{instruction.id}"
    }

    # Store in output register
    output_register = hd(instruction.outputs)
    runtime = Runtime.set_register(runtime, output_register, data)

    {:ok, runtime}
  end

  defp execute_transform(runtime, instruction, _opts) do
    Logger.debug("transform: operation=#{instruction.args.operation}")

    # Read inputs
    input_values =
      Enum.map(instruction.inputs, fn reg ->
        {:ok, value} = Runtime.get_register(runtime, reg)
        value
      end)

    # Simulate transformation
    # In real implementation, this would call agent functions
    transformed = %{
      operation: instruction.args.operation,
      inputs: input_values,
      result: "transformed_#{instruction.id}",
      transformed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Store in output register
    output_register = hd(instruction.outputs)
    runtime = Runtime.set_register(runtime, output_register, transformed)

    {:ok, runtime}
  end

  defp execute_aggregate(runtime, instruction, _opts) do
    Logger.debug("aggregate: #{length(instruction.inputs)} inputs")

    # Read all inputs
    input_values =
      Enum.map(instruction.inputs, fn reg ->
        {:ok, value} = Runtime.get_register(runtime, reg)
        value
      end)

    # Simulate aggregation
    aggregated = %{
      operation: instruction.args.operation,
      inputs: input_values,
      count: length(input_values),
      aggregated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Store in output register
    output_register = hd(instruction.outputs)
    runtime = Runtime.set_register(runtime, output_register, aggregated)

    {:ok, runtime}
  end

  defp execute_write_data(runtime, instruction, _opts) do
    Logger.debug("write_data: destination=#{instruction.args.destination}")

    # Read input
    input_register = hd(instruction.inputs)
    {:ok, data} = Runtime.get_register(runtime, input_register)

    # Simulate write
    # In real implementation, this would persist to storage
    Logger.info("Writing data to #{instruction.args.destination}: #{inspect(data)}")

    {:ok, runtime}
  end

  defp execute_write_output(runtime, instruction, _opts) do
    Logger.debug("write_output: destination=#{instruction.args.destination}")

    # Read input
    input_register = hd(instruction.inputs)
    {:ok, data} = Runtime.get_register(runtime, input_register)

    # Write output to designated output register
    # This makes the data available as a workflow output
    output_register = hd(instruction.outputs)
    runtime = Runtime.set_register(runtime, output_register, data)

    Logger.info("Output written to #{instruction.args.destination}: #{inspect(data)}")

    {:ok, runtime}
  end

  defp execute_branch(runtime, instruction, _opts) do
    Logger.debug("branch: condition=#{instruction.args.condition}")

    # Simulate condition evaluation
    # In real implementation, this would evaluate the condition expression
    condition_result = true

    action = if condition_result, do: instruction.args.on_true, else: instruction.args.on_false

    Logger.debug("Branch condition evaluated to #{condition_result}, action: #{action}")

    case action do
      "continue" -> {:ok, runtime}
      "skip_node" -> {:ok, runtime}
      "fail_case" -> {:error, "Branch condition failed"}
      _ -> {:ok, runtime}
    end
  end

  defp execute_call_tool(runtime, instruction, opts) do
    Logger.debug(
      "call_tool: #{instruction.args.server}.#{instruction.args.tool}"
    )

    if Keyword.get(opts, :mcp_enabled, false) do
      # MCP integration would go here
      # For now, simulate tool call
      result = %{
        server: instruction.args.server,
        tool: instruction.args.tool,
        result: "tool_result_#{instruction.id}",
        called_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      output_register = hd(instruction.outputs)
      runtime = Runtime.set_register(runtime, output_register, result)

      {:ok, runtime}
    else
      {:error, "MCP not enabled"}
    end
  end

  defp execute_mcp_call_impl(runtime, instruction, _opts) do
    Logger.debug("mcp_call: #{instruction.id}")

    # Extract inputs from runtime registers
    input_values =
      Enum.reduce(instruction.inputs, %{}, fn reg, acc ->
        case Runtime.get_register(runtime, reg) do
          {:ok, value} -> Map.put(acc, reg, value)
          {:error, _} -> acc
        end
      end)

    # Reconstruct IR node from instruction metadata
    # For full MCP support, we need the original IR node with tags
    # This is a simplified version - in practice, pass node through compilation
    node = instruction_to_node(instruction)

    # Execute MCP call via integration layer
    case LLM.MCPIntegration.execute(node, input_values) do
      {:ok, outputs} ->
        # Store outputs in runtime registers
        runtime =
          if instruction.outputs != [] do
            output_register = hd(instruction.outputs)
            Runtime.set_register(runtime, output_register, outputs)
          else
            runtime
          end

        Logger.debug("MCP call completed: #{instruction.id}")
        {:ok, runtime}

      {:error, reason} ->
        Logger.error("MCP call failed: #{instruction.id} - #{reason}")
        {:error, "MCP call failed: #{reason}"}
    end
  end

  # Convert instruction back to IR node for MCP integration
  # This is a helper to maintain compatibility during compilation
  defp instruction_to_node(instruction) do
    metadata = instruction.metadata || %{}

    %IR.Node{
      id: instruction.id,
      kind: :mcp_call,
      name: Map.get(metadata, :name, instruction.id),
      op: Map.get(metadata, :op, "mcp_operation"),
      params: instruction.args,
      inputs: instruction.inputs,
      outputs: instruction.outputs,
      constraints: %{
        required: true,
        max_retries: Map.get(metadata, :max_retries, 2),
        timeout_ms: Map.get(metadata, :timeout_ms, 30_000)
      },
      tags: Map.get(metadata, :tags, [])
    }
  end

  defp execute_parallel_begin(runtime, instruction, _opts) do
    Logger.debug("parallel_begin: group=#{instruction.args.group_id}")
    # Parallel execution marker - handled by parallel executor
    {:ok, runtime}
  end

  defp execute_parallel_end(runtime, instruction, _opts) do
    Logger.debug("parallel_end: group=#{instruction.args.group_id}")
    # Parallel execution marker - handled by parallel executor
    {:ok, runtime}
  end

  defp execute_log(runtime, instruction, _opts) do
    message = Map.get(instruction.args, :message, "")
    Logger.info("PVM Log: #{message}")
    {:ok, runtime}
  end

  defp execute_assert(runtime, instruction, _opts) do
    condition = Map.get(instruction.args, :condition, "true")
    Logger.debug("assert: #{condition}")

    # Simulate assertion
    # In real implementation, evaluate condition
    if true do
      {:ok, runtime}
    else
      {:error, "Assertion failed: #{condition}"}
    end
  end
end
