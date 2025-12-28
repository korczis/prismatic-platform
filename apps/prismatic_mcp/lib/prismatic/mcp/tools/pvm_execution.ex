defmodule Prismatic.MCP.Tools.PVMExecution do
  @moduledoc """
  MCP Tools for PVM (Process Virtual Machine) Execution.

  NOTE: This module uses runtime module resolution for PVM modules
  because prismatic_mcp compiles before prismatic_ir_pvm in the umbrella.
  These modules are available at runtime - use Module.concat/1 for safe access.

  Provides Model Context Protocol (MCP) tools for executing compiled PVM programs,
  managing execution state, and monitoring program execution.

  ## Tool Categories

  ### Compilation Tools
  - `pvm.compile` - Compile IR case to PVM bytecode
  - `pvm.validate` - Validate IR case before compilation

  ### Execution Tools
  - `pvm.execute` - Execute compiled PVM program
  - `pvm.execute_with_mcp` - Execute with MCP integration enabled
  - `pvm.step` - Execute single instruction (debugging)

  ### Status Tools
  - `pvm.status` - Get execution status
  - `pvm.registers` - Get current register values
  - `pvm.trace` - Get execution trace

  ### Estimation Tools
  - `pvm.estimate` - Estimate execution cost/time

  ## Response Format

  All successful operations return:

      {:ok, %{
        "success" => true,
        "data" => %{...},
        "metadata" => %{
          "timestamp" => "2025-12-21T...",
          "execution_time_ms" => 1.2,
          "operation" => "compile"
        }
      }}

  All errors return:

      {:error, %{
        "success" => false,
        "error" => %{
          "code" => "ERROR_CODE",
          "message" => "Human-readable error message",
          "details" => %{...}
        }
      }}
  """

  require Logger

  @vsn "1.0.0"

  # Error codes
  @error_compilation_failed "COMPILATION_FAILED"
  @error_execution_failed "EXECUTION_FAILED"
  # Reserved for future use
  # @error_validation_failed "VALIDATION_FAILED"
  @error_invalid_params "INVALID_PARAMS"
  @error_unknown_tool "UNKNOWN_TOOL"
  @error_module_not_loaded "MODULE_NOT_LOADED"

  # ===========================================================================
  # Tool Definitions
  # ===========================================================================

  @doc """
  Returns the list of available PVM MCP tools with their schemas.
  """
  @spec list_tools() :: [map()]
  def list_tools do
    [
      # Compilation Tools
      tool_compile(),
      tool_validate(),

      # Execution Tools
      tool_execute(),
      tool_execute_with_mcp(),
      tool_step(),

      # Status Tools
      tool_status(),
      tool_registers(),
      tool_trace(),

      # Estimation Tools
      tool_estimate()
    ]
  end

  @doc """
  Returns tool definitions in MCP format.
  """
  @spec tool_definitions() :: [map()]
  def tool_definitions do
    list_tools()
    |> Enum.map(fn tool ->
      %{
        "name" => tool.name,
        "description" => tool.description,
        "inputSchema" => tool.inputSchema
      }
    end)
  end

  # ===========================================================================
  # Tool Execution
  # ===========================================================================

  @doc """
  Execute a PVM MCP tool with the given arguments.

  ## Parameters

  - `tool_name` - Tool name (string) - e.g., "pvm.compile"
  - `args` - Tool parameters (map)

  ## Returns

  - `{:ok, result}` - Success with data and metadata
  - `{:error, error_map}` - Detailed error information
  """
  @spec execute_tool(String.t(), map()) :: {:ok, map()} | {:error, map()}
  def execute_tool(tool_name, args \\ %{}) do
    start_time = System.monotonic_time(:microsecond)

    Logger.debug("[MCP.Tools.PVMExecution] Executing tool: #{tool_name}",
      tool: tool_name,
      args: args
    )

    result =
      case tool_name do
        # Compilation Tools
        "pvm.compile" ->
          execute_compile(args)

        "pvm.validate" ->
          execute_validate(args)

        # Execution Tools
        "pvm.execute" ->
          execute_execute(args)

        "pvm.execute_with_mcp" ->
          execute_execute_with_mcp(args)

        "pvm.step" ->
          execute_step(args)

        # Status Tools
        "pvm.status" ->
          execute_status(args)

        "pvm.registers" ->
          execute_registers(args)

        "pvm.trace" ->
          execute_trace(args)

        # Estimation Tools
        "pvm.estimate" ->
          execute_estimate(args)

        _ ->
          {:error, error_unknown_tool(tool_name)}
      end

    end_time = System.monotonic_time(:microsecond)
    execution_time_ms = (end_time - start_time) / 1000

    Logger.debug("[MCP.Tools.PVMExecution] Tool execution complete",
      tool: tool_name,
      execution_time_ms: execution_time_ms,
      success: elem(result, 0) == :ok
    )

    wrap_response(result, tool_name, execution_time_ms)
  end

  # ===========================================================================
  # Compilation Tool Implementations
  # ===========================================================================

  defp execute_compile(args) do
    ir_case = Map.get(args, "ir_case")
    opts = Map.get(args, "options", %{})

    if is_nil(ir_case) do
      {:error, error_invalid_params("ir_case is required")}
    else
      if ensure_pvm_loaded?() do
        ir_case_struct = deserialize_ir_case(ir_case)
        compile_opts = normalize_compile_opts(opts)

        case pvm_compiler_module().compile(ir_case_struct, compile_opts) do
          {:ok, program} ->
            {:ok,
             %{
               "program_id" => program.id,
               "instruction_count" => length(program.instructions),
               "source_ir_id" => program.source_ir_id,
               "compiled_at" =>
                 DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
               "program" => serialize_program(program)
             }}

          {:error, reason} ->
            {:error, error_compilation_failed(reason)}
        end
      else
        {:error, error_module_not_loaded("PVM.Compiler")}
      end
    end
  end

  defp execute_validate(args) do
    ir_case = Map.get(args, "ir_case")

    if is_nil(ir_case) do
      {:error, error_invalid_params("ir_case is required")}
    else
      if ensure_ir_loaded?() do
        ir_case_struct = deserialize_ir_case(ir_case)

        case ir_validator_module().validate(ir_case_struct) do
          {:ok, _validated} ->
            {:ok,
             %{
               "valid" => true,
               "node_count" => length(ir_case_struct.nodes),
               "edge_count" => length(ir_case_struct.edges),
               "validated_at" =>
                 DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
             }}

          {:error, errors} ->
            {:ok,
             %{
               "valid" => false,
               "errors" => Enum.map(List.wrap(errors), &inspect/1),
               "validated_at" =>
                 DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
             }}
        end
      else
        {:error, error_module_not_loaded("IR.Validator")}
      end
    end
  end

  # ===========================================================================
  # Execution Tool Implementations
  # ===========================================================================

  defp execute_execute(args) do
    program = Map.get(args, "program")
    opts = Map.get(args, "options", %{})

    if is_nil(program) do
      {:error, error_invalid_params("program is required")}
    else
      if ensure_pvm_loaded?() do
        program_struct = deserialize_program(program)
        exec_opts = normalize_exec_opts(opts)

        case pvm_executor_module().execute(program_struct, exec_opts) do
          {:ok, runtime} ->
            {:ok,
             %{
               "status" => "completed",
               "registers" => serialize_registers(runtime.registers),
               "stats" => pvm_runtime_module().stats(runtime),
               "completed_at" =>
                 DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
             }}

          {:error, reason} ->
            {:error, error_execution_failed(reason)}
        end
      else
        {:error, error_module_not_loaded("PVM.Executor")}
      end
    end
  end

  defp execute_execute_with_mcp(args) do
    program = Map.get(args, "program")
    opts = Map.get(args, "options", %{})

    if is_nil(program) do
      {:error, error_invalid_params("program is required")}
    else
      if ensure_pvm_loaded?() do
        program_struct = deserialize_program(program)
        exec_opts = normalize_exec_opts(opts)

        case pvm_executor_module().execute_with_mcp(program_struct, exec_opts) do
          {:ok, runtime} ->
            {:ok,
             %{
               "status" => "completed",
               "mcp_enabled" => true,
               "registers" => serialize_registers(runtime.registers),
               "stats" => pvm_runtime_module().stats(runtime),
               "completed_at" =>
                 DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
             }}

          {:error, reason} ->
            {:error, error_execution_failed(reason)}
        end
      else
        {:error, error_module_not_loaded("PVM.Executor")}
      end
    end
  end

  defp execute_step(args) do
    runtime = Map.get(args, "runtime")

    if is_nil(runtime) do
      {:error, error_invalid_params("runtime is required")}
    else
      if ensure_pvm_loaded?() do
        runtime_struct = deserialize_runtime(runtime)

        case pvm_runtime_module().current_instruction(runtime_struct) do
          {:ok, instruction} ->
            case pvm_executor_module().dispatch_instruction(runtime_struct, instruction, []) do
              {:ok, updated_runtime} ->
                {:ok,
                 %{
                   "status" => "stepped",
                   "instruction_executed" => instruction.id,
                   "instruction_op" => Atom.to_string(instruction.op),
                   "registers" => serialize_registers(updated_runtime.registers),
                   "instruction_pointer" => updated_runtime.instruction_pointer
                 }}

              {:error, reason} ->
                {:error, error_execution_failed(reason)}
            end

          {:error, :end_of_program} ->
            {:ok,
             %{
               "status" => "end_of_program",
               "message" => "No more instructions to execute"
             }}
        end
      else
        {:error, error_module_not_loaded("PVM.Runtime")}
      end
    end
  end

  # ===========================================================================
  # Status Tool Implementations
  # ===========================================================================

  defp execute_status(args) do
    runtime = Map.get(args, "runtime")

    if is_nil(runtime) do
      {:error, error_invalid_params("runtime is required")}
    else
      if ensure_pvm_loaded?() do
        runtime_struct = deserialize_runtime(runtime)
        stats = pvm_runtime_module().stats(runtime_struct)

        {:ok,
         %{
           "status" => Atom.to_string(runtime_struct.status),
           "instruction_pointer" => runtime_struct.instruction_pointer,
           "total_instructions" => stats.total_instructions,
           "completed_instructions" => stats.completed_instructions,
           "progress_percentage" => calculate_progress(stats),
           "duration_ms" => stats.total_duration_ms
         }}
      else
        {:error, error_module_not_loaded("PVM.Runtime")}
      end
    end
  end

  defp execute_registers(args) do
    runtime = Map.get(args, "runtime")

    if is_nil(runtime) do
      {:error, error_invalid_params("runtime is required")}
    else
      if ensure_pvm_loaded?() do
        runtime_struct = deserialize_runtime(runtime)

        {:ok,
         %{
           "registers" => serialize_registers(runtime_struct.registers),
           "count" => map_size(runtime_struct.registers)
         }}
      else
        {:error, error_module_not_loaded("PVM.Runtime")}
      end
    end
  end

  defp execute_trace(args) do
    runtime = Map.get(args, "runtime")
    limit = Map.get(args, "limit", 100)

    if is_nil(runtime) do
      {:error, error_invalid_params("runtime is required")}
    else
      if ensure_pvm_loaded?() do
        runtime_struct = deserialize_runtime(runtime)

        events =
          runtime_struct.events
          |> Enum.take(limit)
          |> Enum.map(&serialize_event/1)

        {:ok,
         %{
           "events" => events,
           "total_events" => length(runtime_struct.events),
           "returned_events" => length(events)
         }}
      else
        {:error, error_module_not_loaded("PVM.Runtime")}
      end
    end
  end

  # ===========================================================================
  # Estimation Tool Implementations
  # ===========================================================================

  defp execute_estimate(args) do
    ir_case = Map.get(args, "ir_case")

    if is_nil(ir_case) do
      {:error, error_invalid_params("ir_case is required")}
    else
      ir_case_struct = deserialize_ir_case(ir_case)

      # Estimate based on IR structure
      node_count = length(ir_case_struct.nodes)
      edge_count = length(ir_case_struct.edges)

      # Simple estimation heuristics
      estimated_time_ms = node_count * 100 + edge_count * 10
      estimated_memory_mb = max(1, div(node_count, 10))
      complexity = estimate_complexity(node_count, edge_count)

      {:ok,
       %{
         "estimated_time_ms" => estimated_time_ms,
         "estimated_memory_mb" => estimated_memory_mb,
         "complexity" => complexity,
         "node_count" => node_count,
         "edge_count" => edge_count,
         "confidence" => "medium"
       }}
    end
  end

  # ===========================================================================
  # Tool Definitions
  # ===========================================================================

  defp tool_compile do
    %{
      name: "pvm.compile",
      description: "Compile an IR case to PVM bytecode program",
      inputSchema: %{
        type: "object",
        properties: %{
          ir_case: %{
            type: "object",
            description: "IR case structure with nodes and edges"
          },
          options: %{
            type: "object",
            description: "Compilation options",
            properties: %{
              optimize: %{type: "boolean", default: true},
              debug: %{type: "boolean", default: false}
            }
          }
        },
        required: ["ir_case"]
      }
    }
  end

  defp tool_validate do
    %{
      name: "pvm.validate",
      description: "Validate an IR case structure before compilation",
      inputSchema: %{
        type: "object",
        properties: %{
          ir_case: %{
            type: "object",
            description: "IR case structure to validate"
          }
        },
        required: ["ir_case"]
      }
    }
  end

  defp tool_execute do
    %{
      name: "pvm.execute",
      description: "Execute a compiled PVM program",
      inputSchema: %{
        type: "object",
        properties: %{
          program: %{
            type: "object",
            description: "Compiled PVM program"
          },
          options: %{
            type: "object",
            description: "Execution options",
            properties: %{
              timeout: %{type: "integer", default: 300_000},
              max_instructions: %{type: "integer"}
            }
          }
        },
        required: ["program"]
      }
    }
  end

  defp tool_execute_with_mcp do
    %{
      name: "pvm.execute_with_mcp",
      description: "Execute a PVM program with MCP integration enabled for agent calls",
      inputSchema: %{
        type: "object",
        properties: %{
          program: %{
            type: "object",
            description: "Compiled PVM program"
          },
          options: %{
            type: "object",
            description: "Execution options"
          }
        },
        required: ["program"]
      }
    }
  end

  defp tool_step do
    %{
      name: "pvm.step",
      description: "Execute a single instruction for debugging purposes",
      inputSchema: %{
        type: "object",
        properties: %{
          runtime: %{
            type: "object",
            description: "Current runtime state"
          }
        },
        required: ["runtime"]
      }
    }
  end

  defp tool_status do
    %{
      name: "pvm.status",
      description: "Get current execution status and progress",
      inputSchema: %{
        type: "object",
        properties: %{
          runtime: %{
            type: "object",
            description: "Runtime state to check"
          }
        },
        required: ["runtime"]
      }
    }
  end

  defp tool_registers do
    %{
      name: "pvm.registers",
      description: "Get current register values from runtime",
      inputSchema: %{
        type: "object",
        properties: %{
          runtime: %{
            type: "object",
            description: "Runtime state"
          }
        },
        required: ["runtime"]
      }
    }
  end

  defp tool_trace do
    %{
      name: "pvm.trace",
      description: "Get execution trace events",
      inputSchema: %{
        type: "object",
        properties: %{
          runtime: %{
            type: "object",
            description: "Runtime state"
          },
          limit: %{
            type: "integer",
            description: "Maximum events to return (default: 100)",
            default: 100
          }
        },
        required: ["runtime"]
      }
    }
  end

  defp tool_estimate do
    %{
      name: "pvm.estimate",
      description: "Estimate execution cost and time for an IR case",
      inputSchema: %{
        type: "object",
        properties: %{
          ir_case: %{
            type: "object",
            description: "IR case to estimate"
          }
        },
        required: ["ir_case"]
      }
    }
  end

  # ===========================================================================
  # Helper Functions - Runtime Module Resolution
  # ===========================================================================

  defp pvm_compiler_module, do: Module.concat([PVM, Compiler])
  defp pvm_executor_module, do: Module.concat([PVM, Executor])
  defp pvm_runtime_module, do: Module.concat([PVM, Runtime])
  defp ir_validator_module, do: Module.concat([IR, Validator])
  defp ir_case_module, do: Module.concat([IR, Case])

  defp ensure_pvm_loaded? do
    Code.ensure_loaded?(pvm_compiler_module()) and
      Code.ensure_loaded?(pvm_executor_module()) and
      Code.ensure_loaded?(pvm_runtime_module())
  end

  defp ensure_ir_loaded? do
    Code.ensure_loaded?(ir_validator_module()) and
      Code.ensure_loaded?(ir_case_module())
  end

  # ===========================================================================
  # Serialization Helpers
  # ===========================================================================

  defp deserialize_ir_case(ir_case) when is_map(ir_case) do
    ir_case_module = ir_case_module()

    # Normalize keys to access both string and atom versions
    nodes = Map.get(ir_case, "nodes") || Map.get(ir_case, :nodes, [])
    edges = Map.get(ir_case, "edges") || Map.get(ir_case, :edges, [])

    if Code.ensure_loaded?(ir_case_module) do
      # Attempt to construct IR.Case from map
      struct(ir_case_module, %{
        id: Map.get(ir_case, "id") || Map.get(ir_case, :id),
        name: Map.get(ir_case, "name") || Map.get(ir_case, :name),
        nodes: deserialize_nodes(nodes),
        edges: deserialize_edges(edges)
      })
    else
      # Fallback to simple map with normalized access
      %{
        id: Map.get(ir_case, "id") || Map.get(ir_case, :id),
        name: Map.get(ir_case, "name") || Map.get(ir_case, :name),
        nodes: nodes,
        edges: edges
      }
    end
  end

  defp deserialize_nodes(nodes) when is_list(nodes) do
    ir_node_module = Module.concat([IR, Node])

    if Code.ensure_loaded?(ir_node_module) do
      Enum.map(nodes, fn node ->
        struct(ir_node_module, atomize_keys(node))
      end)
    else
      nodes
    end
  end

  defp deserialize_edges(edges) when is_list(edges) do
    ir_edge_module = Module.concat([IR, Edge])

    if Code.ensure_loaded?(ir_edge_module) do
      Enum.map(edges, fn edge ->
        struct(ir_edge_module, atomize_keys(edge))
      end)
    else
      edges
    end
  end

  defp deserialize_program(program) when is_map(program) do
    pvm_program_module = Module.concat([PVM, Program])

    if Code.ensure_loaded?(pvm_program_module) do
      struct(pvm_program_module, atomize_keys(program))
    else
      program
    end
  end

  defp deserialize_runtime(runtime) when is_map(runtime) do
    runtime_module = pvm_runtime_module()

    if Code.ensure_loaded?(runtime_module) do
      struct(runtime_module, atomize_keys(runtime))
    else
      runtime
    end
  end

  defp serialize_program(program) do
    %{
      "id" => program.id,
      "source_ir_id" => program.source_ir_id,
      "instructions" => Enum.map(program.instructions, &serialize_instruction/1),
      "metadata" => program.metadata
    }
  end

  defp serialize_instruction(instruction) do
    %{
      "id" => instruction.id,
      "op" => Atom.to_string(instruction.op),
      "args" => instruction.args,
      "inputs" => instruction.inputs,
      "outputs" => instruction.outputs
    }
  end

  defp serialize_registers(registers) when is_map(registers) do
    Map.new(registers, fn {k, v} ->
      key = if is_atom(k), do: Atom.to_string(k), else: k
      {key, serialize_value(v)}
    end)
  end

  defp serialize_value(value) when is_struct(value), do: Map.from_struct(value)
  defp serialize_value(value) when is_map(value), do: value
  defp serialize_value(value), do: value

  defp serialize_event(event) when is_map(event) do
    Map.new(event, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), serialize_value(v)}
      {k, v} -> {k, serialize_value(v)}
    end)
  end

  defp atomize_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_binary(k) ->
        key = String.to_existing_atom(k)
        {key, atomize_keys(v)}

      {k, v} ->
        {k, atomize_keys(v)}
    end)
  rescue
    ArgumentError -> map
  end

  defp atomize_keys(list) when is_list(list), do: Enum.map(list, &atomize_keys/1)
  defp atomize_keys(other), do: other

  defp normalize_compile_opts(opts) when is_map(opts) do
    [
      optimize: Map.get(opts, "optimize", true),
      debug: Map.get(opts, "debug", false)
    ]
  end

  defp normalize_exec_opts(opts) when is_map(opts) do
    opts_list = []

    opts_list =
      if Map.has_key?(opts, "timeout"),
        do: [{:timeout, opts["timeout"]} | opts_list],
        else: opts_list

    opts_list =
      if Map.has_key?(opts, "max_instructions"),
        do: [{:max_instructions, opts["max_instructions"]} | opts_list],
        else: opts_list

    opts_list
  end

  defp calculate_progress(%{total_instructions: total, completed_instructions: completed})
       when total > 0 do
    Float.round(completed / total * 100, 1)
  end

  defp calculate_progress(_), do: 0.0

  defp estimate_complexity(nodes, edges) do
    cond do
      nodes > 50 or edges > 100 -> "high"
      nodes > 20 or edges > 40 -> "medium"
      true -> "low"
    end
  end

  # ===========================================================================
  # Response Helpers
  # ===========================================================================

  defp wrap_response({:ok, data}, tool_name, execution_time_ms) do
    {:ok,
     %{
       "success" => true,
       "data" => data,
       "metadata" => %{
         "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
         "execution_time_ms" => Float.round(execution_time_ms, 2),
         "operation" => tool_name,
         "version" => @vsn
       }
     }}
  end

  defp wrap_response({:error, error}, tool_name, execution_time_ms) do
    {:error,
     %{
       "success" => false,
       "error" => error,
       "metadata" => %{
         "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
         "execution_time_ms" => Float.round(execution_time_ms, 2),
         "operation" => tool_name
       }
     }}
  end

  # ===========================================================================
  # Error Response Helpers
  # ===========================================================================

  defp error_compilation_failed(reason) do
    %{
      "code" => @error_compilation_failed,
      "message" => "PVM compilation failed",
      "details" => %{
        "reason" => inspect(reason)
      }
    }
  end

  defp error_execution_failed(reason) do
    %{
      "code" => @error_execution_failed,
      "message" => "PVM execution failed",
      "details" => %{
        "reason" => inspect(reason)
      }
    }
  end

  # Reserved for future use when validation returns structured errors
  # defp error_validation_failed(errors) do
  #   %{
  #     "code" => "VALIDATION_FAILED",
  #     "message" => "IR validation failed",
  #     "details" => %{
  #       "errors" => Enum.map(List.wrap(errors), &inspect/1)
  #     }
  #   }
  # end

  defp error_invalid_params(message) do
    %{
      "code" => @error_invalid_params,
      "message" => message,
      "details" => %{}
    }
  end

  defp error_unknown_tool(tool_name) do
    available_tools = list_tools() |> Enum.map(& &1.name)

    %{
      "code" => @error_unknown_tool,
      "message" => "Unknown tool: #{tool_name}",
      "details" => %{
        "tool" => tool_name,
        "available_tools" => available_tools
      }
    }
  end

  defp error_module_not_loaded(module_name) do
    %{
      "code" => @error_module_not_loaded,
      "message" => "Required module not loaded: #{module_name}",
      "details" => %{
        "module" => module_name,
        "suggestion" => "Ensure prismatic_ir_pvm application is started"
      }
    }
  end
end
