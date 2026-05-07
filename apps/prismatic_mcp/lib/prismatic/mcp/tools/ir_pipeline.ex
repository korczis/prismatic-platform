# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
# credo:disable-for-this-file Credo.Check.Refactor.Nesting
# Why: IR pipeline operations tooling — nested step orchestration.
defmodule Prismatic.MCP.Tools.IRPipeline do
  @moduledoc """
  MCP Tools for IR Pipeline Operations.

  NOTE: This module uses runtime module resolution for IR/PVM modules
  because prismatic_mcp compiles before prismatic_ir_pvm in the umbrella.
  These modules are available at runtime - use Module.concat/1 for safe access.

  Provides Model Context Protocol (MCP) tools for end-to-end IR pipeline execution,
  from natural language intent to final execution results.

  ## Tool Categories

  ### High-Level Execution Tools
  - `ir.execute` - Complete NL → IR → PVM → Results pipeline
  - `ir.execute_workflow` - Execute from HIR workflow

  ### Compilation Chain Tools
  - `ir.compile_hir_to_mir` - HIR → MIR compilation
  - `ir.compile_mir_to_lir` - MIR → LIR compilation
  - `ir.compile_lir_to_pvm` - LIR → PVM compilation
  - `ir.compile_full` - Full compilation chain

  ### Generation Tools
  - `ir.generate` - Generate IR from natural language description
  - `ir.generate_osint` - Generate OSINT-specific IR workflow

  ### Workflow Tools
  - `ir.create_workflow` - Create HIR workflow from parameters
  - `ir.workflow_status` - Get workflow execution status

  ## Response Format

  All successful operations return:

      {:ok, %{
        "success" => true,
        "data" => %{...},
        "metadata" => %{
          "timestamp" => "2025-12-21T...",
          "execution_time_ms" => 1.2,
          "operation" => "execute"
        }
      }}
  """

  require Logger

  @vsn "1.0.0"

  # Error codes
  @error_generation_failed "GENERATION_FAILED"
  @error_compilation_failed "COMPILATION_FAILED"
  @error_execution_failed "EXECUTION_FAILED"
  @error_invalid_params "INVALID_PARAMS"
  @error_unknown_tool "UNKNOWN_TOOL"
  @error_module_not_loaded "MODULE_NOT_LOADED"

  # ===========================================================================
  # Tool Definitions
  # ===========================================================================

  @doc """
  Returns the list of available IR Pipeline MCP tools with their schemas.
  """
  @spec list_tools() :: [map()]
  def list_tools do
    [
      # High-Level Execution Tools
      tool_execute(),
      tool_execute_workflow(),

      # Compilation Chain Tools
      tool_compile_hir_to_mir(),
      tool_compile_mir_to_lir(),
      tool_compile_lir_to_pvm(),
      tool_compile_full(),

      # Generation Tools
      tool_generate(),
      tool_generate_osint(),

      # Workflow Tools
      tool_create_workflow(),
      tool_workflow_status()
    ]
  end

  @doc """
  Returns tool definitions in MCP format.
  """
  @spec tool_definitions() :: [map()]
  def tool_definitions do
    list_tools()
    |> Enum.map(fn %{name: name, description: description, inputSchema: schema} ->
      %{
        "name" => name,
        "description" => description,
        "inputSchema" => schema
      }
    end)
  end

  # ===========================================================================
  # Tool Execution
  # ===========================================================================

  @doc """
  Execute an IR Pipeline MCP tool with the given arguments.
  """
  @spec execute_tool(String.t(), map()) :: {:ok, map()} | {:error, map()}
  def execute_tool(tool_name, args \\ %{}) do
    start_time = System.monotonic_time(:microsecond)

    Logger.debug("[MCP.Tools.IRPipeline] Executing tool: #{tool_name}",
      tool: tool_name,
      args: args
    )

    result =
      case tool_name do
        # High-Level Execution Tools
        "ir.execute" ->
          execute_execute(args)

        "ir.execute_workflow" ->
          execute_execute_workflow(args)

        # Compilation Chain Tools
        "ir.compile_hir_to_mir" ->
          execute_compile_hir_to_mir(args)

        "ir.compile_mir_to_lir" ->
          execute_compile_mir_to_lir(args)

        "ir.compile_lir_to_pvm" ->
          execute_compile_lir_to_pvm(args)

        "ir.compile_full" ->
          execute_compile_full(args)

        # Generation Tools
        "ir.generate" ->
          execute_generate(args)

        "ir.generate_osint" ->
          execute_generate_osint(args)

        # Workflow Tools
        "ir.create_workflow" ->
          execute_create_workflow(args)

        "ir.workflow_status" ->
          execute_workflow_status(args)

        _ ->
          {:error, error_unknown_tool(tool_name)}
      end

    end_time = System.monotonic_time(:microsecond)
    execution_time_ms = (end_time - start_time) / 1000

    wrap_response(result, tool_name, execution_time_ms)
  end

  # ===========================================================================
  # High-Level Execution Tool Implementations
  # ===========================================================================

  defp execute_execute(args) do
    description = Map.get(args, "description")
    opts = Map.get(args, "options", %{})

    if is_nil(description) do
      {:error, error_invalid_params("description is required")}
    else
      if ensure_pipeline_loaded?() do
        pipeline_opts = normalize_pipeline_opts(opts)

        case unified_pipeline_module().execute_from_intent(description, pipeline_opts) do
          {:ok, results} ->
            {:ok,
             %{
               "status" => "completed",
               "results" => serialize_results(results),
               "completed_at" =>
                 DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
             }}

          {:error, reason} ->
            {:error, error_execution_failed(reason)}
        end
      else
        # Fallback: Try direct IR generation and execution
        execute_fallback_pipeline(description, opts)
      end
    end
  end

  defp execute_execute_workflow(args) do
    workflow = Map.get(args, "workflow")
    opts = Map.get(args, "options", %{})

    if is_nil(workflow) do
      {:error, error_invalid_params("workflow is required")}
    else
      if ensure_pipeline_loaded?() do
        workflow_struct = deserialize_workflow(workflow)
        pipeline_opts = normalize_pipeline_opts(opts)

        case unified_pipeline_module().execute(workflow_struct, pipeline_opts) do
          {:ok, results} ->
            {:ok,
             %{
               "status" => "completed",
               "workflow_id" => workflow_struct.id,
               "results" => serialize_results(results),
               "completed_at" =>
                 DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
             }}

          {:error, reason} ->
            {:error, error_execution_failed(reason)}
        end
      else
        {:error, error_module_not_loaded("IRPipeline.UnifiedPipeline")}
      end
    end
  end

  # ===========================================================================
  # Compilation Chain Tool Implementations
  # ===========================================================================

  defp execute_compile_hir_to_mir(args) do
    workflow = Map.get(args, "workflow")

    if is_nil(workflow) do
      {:error, error_invalid_params("workflow is required")}
    else
      if ensure_hir_loaded?() do
        workflow_struct = deserialize_workflow(workflow)

        case hir_compiler_module().compile_to_mir(workflow_struct) do
          {:ok, mir} ->
            {:ok,
             %{
               "status" => "compiled",
               "mir" => serialize_mir(mir),
               "phase_count" => length(mir.phases)
             }}

          {:error, reason} ->
            {:error, error_compilation_failed(reason)}
        end
      else
        {:error, error_module_not_loaded("HIR.Compiler")}
      end
    end
  end

  defp execute_compile_mir_to_lir(args) do
    mir = Map.get(args, "mir")

    if is_nil(mir) do
      {:error, error_invalid_params("mir is required")}
    else
      if ensure_mir_loaded?() do
        mir_struct = deserialize_mir(mir)

        case mir_compiler_module().compile_to_lir(mir_struct) do
          {:ok, lir} ->
            {:ok,
             %{
               "status" => "compiled",
               "lir" => serialize_lir(lir),
               "node_count" => length(lir.nodes),
               "edge_count" => length(lir.edges)
             }}

          {:error, reason} ->
            {:error, error_compilation_failed(reason)}
        end
      else
        {:error, error_module_not_loaded("MIR.Compiler")}
      end
    end
  end

  defp execute_compile_lir_to_pvm(args) do
    lir = Map.get(args, "lir")

    if is_nil(lir) do
      {:error, error_invalid_params("lir is required")}
    else
      if ensure_pvm_loaded?() do
        lir_struct = deserialize_lir(lir)

        case pvm_compiler_module().compile(lir_struct) do
          {:ok, program} ->
            {:ok,
             %{
               "status" => "compiled",
               "program" => serialize_program(program),
               "instruction_count" => length(program.instructions)
             }}

          {:error, reason} ->
            {:error, error_compilation_failed(reason)}
        end
      else
        {:error, error_module_not_loaded("PVM.Compiler")}
      end
    end
  end

  defp execute_compile_full(args) do
    workflow = Map.get(args, "workflow")

    if is_nil(workflow) do
      {:error, error_invalid_params("workflow is required")}
    else
      if ensure_pipeline_loaded?() do
        workflow_struct = deserialize_workflow(workflow)

        case unified_pipeline_module().compile_only(workflow_struct) do
          {:ok, compilation_result} ->
            {:ok,
             %{
               "status" => "compiled",
               "workflow_id" => workflow_struct.id,
               "program" => serialize_program(compilation_result.pvm),
               "stages" => %{
                 "mir_phases" => length(compilation_result.mir.phases),
                 "lir_nodes" => length(compilation_result.lir.nodes),
                 "pvm_instructions" => length(compilation_result.pvm.instructions)
               },
               "compilation_time_ms" => compilation_result.compilation_time_ms
             }}

          {:error, reason} ->
            {:error, error_compilation_failed(reason)}
        end
      else
        {:error, error_module_not_loaded("IRPipeline.UnifiedPipeline")}
      end
    end
  end

  # ===========================================================================
  # Generation Tool Implementations
  # ===========================================================================

  defp execute_generate(args) do
    description = Map.get(args, "description")
    opts = Map.get(args, "options", %{})

    if is_nil(description) do
      {:error, error_invalid_params("description is required")}
    else
      if ensure_llm_loaded?() do
        gen_opts = normalize_gen_opts(opts)

        case ir_generator_module().generate(description, gen_opts) do
          {:ok, ir_case} ->
            {:ok,
             %{
               "status" => "generated",
               "ir_case" => serialize_ir_case(ir_case),
               "node_count" => length(ir_case.nodes),
               "edge_count" => length(ir_case.edges)
             }}

          {:error, reason} ->
            {:error, error_generation_failed(reason)}
        end
      else
        {:error, error_module_not_loaded("LLM.IRGenerator")}
      end
    end
  end

  defp execute_generate_osint(args) do
    target = Map.get(args, "target")
    depth = Map.get(args, "depth", "comprehensive")

    if is_nil(target) do
      {:error, error_invalid_params("target is required")}
    else
      if ensure_osint_loaded?() do
        depth_atom = String.to_existing_atom(depth)

        case osint_ir_generator_module().generate_osint(target, depth_atom) do
          {:ok, ir_case} ->
            {:ok,
             %{
               "status" => "generated",
               "target" => target,
               "depth" => depth,
               "ir_case" => serialize_ir_case(ir_case),
               "node_count" => length(ir_case.nodes),
               "edge_count" => length(ir_case.edges)
             }}

          {:error, reason} ->
            {:error, error_generation_failed(reason)}
        end
      else
        {:error, error_module_not_loaded("LLM.OsintIRGenerator")}
      end
    end
  rescue
    ArgumentError ->
      {:error,
       error_invalid_params("Invalid depth value. Use: quick, comprehensive, deep, stealth")}
  end

  # ===========================================================================
  # Workflow Tool Implementations
  # ===========================================================================

  defp execute_create_workflow(args) do
    goal = Map.get(args, "goal")
    strategy = Map.get(args, "strategy", "comprehensive")
    inputs = Map.get(args, "inputs", [])
    outputs = Map.get(args, "outputs", [])

    if is_nil(goal) do
      {:error, error_invalid_params("goal is required")}
    else
      if ensure_pipeline_loaded?() do
        workflow =
          unified_pipeline_module().create_workflow(%{
            goal: goal,
            strategy: String.to_existing_atom(strategy),
            inputs: deserialize_io_specs(inputs),
            outputs: deserialize_io_specs(outputs)
          })

        {:ok,
         %{
           "status" => "created",
           "workflow" => serialize_workflow(workflow),
           "workflow_id" => workflow.id
         }}
      else
        # Fallback: Create simple workflow structure
        workflow_id = "workflow_#{:erlang.unique_integer([:positive])}"

        {:ok,
         %{
           "status" => "created",
           "workflow" => %{
             "id" => workflow_id,
             "goal" => goal,
             "strategy" => strategy,
             "inputs" => inputs,
             "outputs" => outputs
           },
           "workflow_id" => workflow_id
         }}
      end
    end
  rescue
    ArgumentError ->
      {:error, error_invalid_params("Invalid strategy value")}
  end

  defp execute_workflow_status(args) do
    workflow_id = Map.get(args, "workflow_id")

    if is_nil(workflow_id) do
      {:error, error_invalid_params("workflow_id is required")}
    else
      # Check blackboard for workflow state
      if Code.ensure_loaded?(Prismatic.MCP.Blackboard) do
        case Prismatic.MCP.Blackboard.get("ir_pipeline", workflow_id) do
          {:ok, state} ->
            {:ok,
             %{
               "workflow_id" => workflow_id,
               "status" => Map.get(state, :status, "unknown"),
               "progress" => Map.get(state, :progress, 0),
               "current_stage" => Map.get(state, :current_stage)
             }}

          {:error, :not_found} ->
            {:ok,
             %{
               "workflow_id" => workflow_id,
               "status" => "not_found",
               "message" => "Workflow not found or not yet started"
             }}
        end
      else
        {:ok,
         %{
           "workflow_id" => workflow_id,
           "status" => "unknown",
           "message" => "Blackboard not available for status tracking"
         }}
      end
    end
  end

  # ===========================================================================
  # Fallback Pipeline (when full pipeline not available)
  # ===========================================================================

  defp execute_fallback_pipeline(description, _opts) do
    Logger.debug("[IRPipeline] Using fallback pipeline for: #{description}")

    # Create minimal IR case from description
    ir_case = %{
      id: "ir_#{:erlang.unique_integer([:positive])}",
      name: description,
      nodes: [
        %{
          id: "node_1",
          kind: :input,
          name: "input_node",
          op: "receive_input",
          inputs: [],
          outputs: ["data"]
        },
        %{
          id: "node_2",
          kind: :transform,
          name: "process_node",
          op: "process",
          inputs: ["data"],
          outputs: ["result"]
        },
        %{
          id: "node_3",
          kind: :side_effect,
          name: "output_node",
          op: "emit_output",
          inputs: ["result"],
          outputs: []
        }
      ],
      edges: [
        %{source: "node_1", target: "node_2", type: :data_flow},
        %{source: "node_2", target: "node_3", type: :data_flow}
      ]
    }

    {:ok,
     %{
       "status" => "completed",
       "fallback_mode" => true,
       "description" => description,
       "ir_case" => ir_case,
       "message" => "Executed in fallback mode - full pipeline modules not loaded"
     }}
  end

  # ===========================================================================
  # Tool Definitions
  # ===========================================================================

  defp tool_execute do
    %{
      name: "ir.execute",
      description: "Execute complete pipeline: Natural Language → IR → PVM → Results",
      inputSchema: %{
        type: "object",
        properties: %{
          description: %{
            type: "string",
            description: "Natural language description of the task/workflow"
          },
          options: %{
            type: "object",
            description: "Execution options",
            properties: %{
              timeout: %{type: "integer", default: 300_000},
              cache: %{type: "boolean", default: true},
              mycelium: %{type: "boolean", default: false}
            }
          }
        },
        required: ["description"]
      }
    }
  end

  defp tool_execute_workflow do
    %{
      name: "ir.execute_workflow",
      description: "Execute a pre-created HIR workflow through the full pipeline",
      inputSchema: %{
        type: "object",
        properties: %{
          workflow: %{
            type: "object",
            description: "HIR workflow structure"
          },
          options: %{
            type: "object",
            description: "Execution options"
          }
        },
        required: ["workflow"]
      }
    }
  end

  defp tool_compile_hir_to_mir do
    %{
      name: "ir.compile_hir_to_mir",
      description: "Compile HIR workflow to MIR execution plan",
      inputSchema: %{
        type: "object",
        properties: %{
          workflow: %{
            type: "object",
            description: "HIR workflow to compile"
          }
        },
        required: ["workflow"]
      }
    }
  end

  defp tool_compile_mir_to_lir do
    %{
      name: "ir.compile_mir_to_lir",
      description: "Compile MIR plan to LIR DAG",
      inputSchema: %{
        type: "object",
        properties: %{
          mir: %{
            type: "object",
            description: "MIR plan to compile"
          }
        },
        required: ["mir"]
      }
    }
  end

  defp tool_compile_lir_to_pvm do
    %{
      name: "ir.compile_lir_to_pvm",
      description: "Compile LIR DAG to PVM bytecode program",
      inputSchema: %{
        type: "object",
        properties: %{
          lir: %{
            type: "object",
            description: "LIR case to compile"
          }
        },
        required: ["lir"]
      }
    }
  end

  defp tool_compile_full do
    %{
      name: "ir.compile_full",
      description: "Full compilation chain: HIR → MIR → LIR → PVM",
      inputSchema: %{
        type: "object",
        properties: %{
          workflow: %{
            type: "object",
            description: "HIR workflow to compile through all stages"
          }
        },
        required: ["workflow"]
      }
    }
  end

  defp tool_generate do
    %{
      name: "ir.generate",
      description: "Generate IR case from natural language description using LLM",
      inputSchema: %{
        type: "object",
        properties: %{
          description: %{
            type: "string",
            description: "Natural language description of the workflow"
          },
          options: %{
            type: "object",
            description: "Generation options",
            properties: %{
              provider: %{type: "string", enum: ["anthropic", "openai", "ollama"]},
              model: %{type: "string"}
            }
          }
        },
        required: ["description"]
      }
    }
  end

  defp tool_generate_osint do
    %{
      name: "ir.generate_osint",
      description: "Generate OSINT-specific IR workflow for target investigation",
      inputSchema: %{
        type: "object",
        properties: %{
          target: %{
            type: "string",
            description: "Investigation target (email, domain, person, company)"
          },
          depth: %{
            type: "string",
            enum: ["quick", "comprehensive", "deep", "stealth"],
            default: "comprehensive",
            description: "Investigation depth"
          }
        },
        required: ["target"]
      }
    }
  end

  defp tool_create_workflow do
    %{
      name: "ir.create_workflow",
      description: "Create an HIR workflow from high-level parameters",
      inputSchema: %{
        type: "object",
        properties: %{
          goal: %{
            type: "string",
            description: "High-level goal description"
          },
          strategy: %{
            type: "string",
            enum: ["comprehensive", "quick", "cost_optimized", "stealth", "targeted"],
            default: "comprehensive"
          },
          inputs: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                name: %{type: "string"},
                type: %{type: "string"},
                value: %{type: "string"}
              }
            },
            description: "Input specifications"
          },
          outputs: %{
            type: "array",
            items: %{
              type: "object",
              properties: %{
                name: %{type: "string"},
                type: %{type: "string"}
              }
            },
            description: "Output specifications"
          }
        },
        required: ["goal"]
      }
    }
  end

  defp tool_workflow_status do
    %{
      name: "ir.workflow_status",
      description: "Get the current status of a workflow execution",
      inputSchema: %{
        type: "object",
        properties: %{
          workflow_id: %{
            type: "string",
            description: "Workflow ID to check"
          }
        },
        required: ["workflow_id"]
      }
    }
  end

  # ===========================================================================
  # Helper Functions - Runtime Module Resolution
  # ===========================================================================

  defp unified_pipeline_module, do: Module.concat([IRPipeline, UnifiedPipeline])
  defp hir_compiler_module, do: Module.concat([HIR, Compiler])
  defp mir_compiler_module, do: Module.concat([MIR, Compiler])
  defp pvm_compiler_module, do: Module.concat([PVM, Compiler])
  defp ir_generator_module, do: Module.concat([LLM, IRGenerator])
  defp osint_ir_generator_module, do: Module.concat([LLM, OsintIRGenerator])

  defp ensure_pipeline_loaded? do
    Code.ensure_loaded?(unified_pipeline_module())
  end

  defp ensure_hir_loaded? do
    Code.ensure_loaded?(hir_compiler_module())
  end

  defp ensure_mir_loaded? do
    Code.ensure_loaded?(mir_compiler_module())
  end

  defp ensure_pvm_loaded? do
    Code.ensure_loaded?(pvm_compiler_module())
  end

  defp ensure_llm_loaded? do
    Code.ensure_loaded?(ir_generator_module())
  end

  defp ensure_osint_loaded? do
    Code.ensure_loaded?(osint_ir_generator_module())
  end

  # ===========================================================================
  # Serialization Helpers
  # ===========================================================================

  defp deserialize_workflow(workflow) when is_map(workflow) do
    hir_workflow_module = Module.concat([HIR, Workflow])

    if Code.ensure_loaded?(hir_workflow_module) do
      struct(hir_workflow_module, atomize_keys(workflow))
    else
      workflow
    end
  end

  defp deserialize_mir(mir) when is_map(mir) do
    mir_plan_module = Module.concat([MIR, Plan])

    if Code.ensure_loaded?(mir_plan_module) do
      struct(mir_plan_module, atomize_keys(mir))
    else
      mir
    end
  end

  defp deserialize_lir(lir) when is_map(lir) do
    lir_case_module = Module.concat([LIR, Case])

    if Code.ensure_loaded?(lir_case_module) do
      struct(lir_case_module, atomize_keys(lir))
    else
      lir
    end
  end

  defp deserialize_io_specs(specs) when is_list(specs) do
    Enum.map(specs, fn spec ->
      %{
        name: Map.get(spec, "name") || Map.get(spec, :name),
        type: atomize_type(Map.get(spec, "type") || Map.get(spec, :type)),
        value: Map.get(spec, "value") || Map.get(spec, :value)
      }
    end)
  end

  defp atomize_type(type) when is_binary(type), do: String.to_existing_atom(type)
  defp atomize_type(type) when is_atom(type), do: type
  defp atomize_type(_), do: :unknown

  defp serialize_workflow(workflow) do
    %{
      "id" => workflow.id,
      "goal" => workflow.goal,
      "strategy" => Atom.to_string(workflow.strategy),
      "inputs" => Enum.map(workflow.inputs, &serialize_io_spec/1),
      "outputs" => Enum.map(workflow.outputs, &serialize_io_spec/1)
    }
  end

  defp serialize_io_spec(spec) do
    %{
      "name" => spec.name,
      "type" => Atom.to_string(spec.type),
      "value" => Map.get(spec, :value)
    }
  end

  defp serialize_mir(mir) do
    %{
      "id" => mir.id,
      "phases" => Enum.map(mir.phases, &serialize_phase/1)
    }
  end

  defp serialize_phase(phase) do
    %{
      "id" => phase.id,
      "name" => phase.name,
      "operations" => phase.operations
    }
  end

  defp serialize_lir(lir) do
    %{
      "id" => lir.id,
      "nodes" => Enum.map(lir.nodes, &serialize_node/1),
      "edges" => Enum.map(lir.edges, &serialize_edge/1)
    }
  end

  defp serialize_node(node) do
    %{
      "id" => node.id,
      "kind" => Atom.to_string(node.kind),
      "name" => node.name,
      "op" => node.op,
      "inputs" => node.inputs,
      "outputs" => node.outputs
    }
  end

  defp serialize_edge(edge) do
    %{
      "source" => edge.source,
      "target" => edge.target,
      "type" => Atom.to_string(edge.type)
    }
  end

  defp serialize_program(program) do
    %{
      "id" => program.id,
      "source_ir_id" => program.source_ir_id,
      "instructions" => Enum.map(program.instructions, &serialize_instruction/1)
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

  defp serialize_ir_case(ir_case) do
    %{
      "id" => ir_case.id,
      "name" => ir_case.name,
      "nodes" => Enum.map(ir_case.nodes, &serialize_node/1),
      "edges" => Enum.map(ir_case.edges, &serialize_edge/1)
    }
  end

  defp serialize_results(results) when is_map(results) do
    Map.new(results, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), serialize_value(v)}
      {k, v} -> {k, serialize_value(v)}
    end)
  end

  defp serialize_results(results), do: results

  defp serialize_value(value) when is_struct(value), do: Map.from_struct(value)
  defp serialize_value(value) when is_map(value), do: serialize_results(value)
  defp serialize_value(value) when is_list(value), do: Enum.map(value, &serialize_value/1)
  defp serialize_value(value), do: value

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

  defp normalize_pipeline_opts(opts) when is_map(opts) do
    [
      timeout: Map.get(opts, "timeout", 300_000),
      cache: Map.get(opts, "cache", true),
      mycelium: Map.get(opts, "mycelium", false)
    ]
  end

  defp normalize_gen_opts(opts) when is_map(opts) do
    opts_list = []

    opts_list =
      if Map.has_key?(opts, "provider"),
        do: [{:provider, String.to_existing_atom(opts["provider"])} | opts_list],
        else: opts_list

    opts_list =
      if Map.has_key?(opts, "model"), do: [{:model, opts["model"]} | opts_list], else: opts_list

    opts_list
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

  defp error_generation_failed(reason) do
    %{
      "code" => @error_generation_failed,
      "message" => "IR generation failed",
      "details" => %{"reason" => inspect(reason)}
    }
  end

  defp error_compilation_failed(reason) do
    %{
      "code" => @error_compilation_failed,
      "message" => "Compilation failed",
      "details" => %{"reason" => inspect(reason)}
    }
  end

  defp error_execution_failed(reason) do
    %{
      "code" => @error_execution_failed,
      "message" => "Execution failed",
      "details" => %{"reason" => inspect(reason)}
    }
  end

  defp error_invalid_params(message) do
    %{
      "code" => @error_invalid_params,
      "message" => message,
      "details" => %{}
    }
  end

  defp error_unknown_tool(tool_name) do
    available_tools = list_tools() |> Enum.map(fn %{name: name} -> name end)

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
