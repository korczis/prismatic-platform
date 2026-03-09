defmodule PrismaticClaude.SessionContext.PVMCompiler.Instructions do
  @moduledoc """
  Session-specific PVM instruction compilation.

  Defines and compiles session context operations to PVM instructions:
  - Session lifecycle (start, end)
  - File operations (create, modify, delete)
  - Ticket management (create, complete, update)
  - Quality gates (compilation, tests, credo)
  - Git operations (commit, push)
  - Decision recording
  - Multi-agent coordination

  ## Session Instruction Set

  These instructions extend the core PVM instruction set with session-specific
  operations that capture the unique semantics of Claude Code sessions.

  ### Lifecycle Instructions
  - `:session_start` - Initialize session context
  - `:session_end` - Finalize session with deliverables

  ### File Operations
  - `:file_create` - Create new file with content
  - `:file_modify` - Modify existing file (with diff tracking)
  - `:file_delete` - Delete file

  ### Ticket Management
  - `:ticket_create` - Create # NMND_IMPLEMENTATION_REQUIRED: /PLAT ticket
  - `:ticket_complete` - Mark ticket as complete
  - `:ticket_update` - Update ticket status/metadata

  ### Quality Gates
  - `:quality_check` - Run quality validation (mix compile, credo, etc.)
  - `:test_run` - Execute test suite
  - `:benchmark` - Run performance benchmark

  ### Git Operations
  - `:git_commit` - Create git commit
  - `:git_push` - Push to remote

  ### Decision Recording
  - `:record_decision` - Record strategic/technical decision

  ### Multi-Agent
  - `:squad_deploy` - Deploy multi-agent squad
  - `:squad_aggregate` - Aggregate squad results
  """

  alias PVM.Instruction

  @session_operations [
    "session_context.start",
    "session_context.end",
    "session_context.file_change",
    "session_context.file_create",
    "session_context.file_modify",
    "session_context.file_delete",
    "session_context.ticket_create",
    "session_context.ticket_complete",
    "session_context.ticket_update",
    "session_context.quality_check",
    "session_context.test_run",
    "session_context.benchmark",
    "session_context.git_commit",
    "session_context.git_push",
    "session_context.decision",
    "session_context.squad_deploy",
    "session_context.squad_aggregate"
  ]

  @doc """
  Check if operation is a session-specific instruction.

  ## Examples

      iex> Instructions.session_instruction?("session_context.start")
      true

      iex> Instructions.session_instruction?("osint_email_intelligence")
      false
  """
  @spec session_instruction?(String.t()) :: boolean()
  def session_instruction?(operation) when operation in @session_operations, do: true
  def session_instruction?(_), do: false

  @doc """
  Compile session-specific IR node to PVM instructions.

  Returns list of instructions (some session operations expand to multiple instructions).

  ## Examples

      iex> node = %IR.Node{
      ...>   id: "session_start",
      ...>   op: "session_context.start",
      ...>   params: %{timestamp: "2025-11-17T10:00:00Z"}
      ...> }
      iex> instructions = Instructions.compile_session_node(node, 0, %{})
      iex> hd(instructions).op
      :session_start
  """
  @spec compile_session_node(IR.Node.t(), non_neg_integer(), map()) :: [Instruction.t()]
  def compile_session_node(%IR.Node{op: "session_context.start"} = node, index, registers) do
    [
      %Instruction{
        op: :session_start,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          timestamp: Map.get(node.params, :timestamp),
          agent: Map.get(node.params, :agent),
          mission: Map.get(node.params, :mission),
          session_id: Map.get(node.params, :session_id)
        },
        inputs: [],
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  def compile_session_node(%IR.Node{op: "session_context.end"} = node, index, registers) do
    [
      %Instruction{
        op: :session_end,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          timestamp: Map.get(node.params, :timestamp),
          status: Map.get(node.params, :status, "complete"),
          deliverables: Map.get(node.params, :deliverables, []),
          metrics: Map.get(node.params, :metrics, %{})
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  def compile_session_node(%IR.Node{op: "session_context.file_change"} = node, index, registers) do
    # Generic file change - determine specific operation from params
    operation = Map.get(node.params, :operation, :modify)

    compile_file_operation(operation, node, index, registers)
  end

  def compile_session_node(%IR.Node{op: "session_context.file_create"} = node, index, registers) do
    compile_file_operation(:create, node, index, registers)
  end

  def compile_session_node(%IR.Node{op: "session_context.file_modify"} = node, index, registers) do
    compile_file_operation(:modify, node, index, registers)
  end

  def compile_session_node(%IR.Node{op: "session_context.file_delete"} = node, index, registers) do
    compile_file_operation(:delete, node, index, registers)
  end

  def compile_session_node(
        %IR.Node{op: "session_context.ticket_create"} = node,
        index,
        registers
      ) do
    [
      %Instruction{
        op: :ticket_create,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          ticket_id: Map.get(node.params, :ticket_id),
          title: Map.get(node.params, :title),
          description: Map.get(node.params, :description),
          priority: Map.get(node.params, :priority, "medium"),
          labels: Map.get(node.params, :labels, [])
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  def compile_session_node(
        %IR.Node{op: "session_context.ticket_complete"} = node,
        index,
        registers
      ) do
    [
      %Instruction{
        op: :ticket_complete,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          ticket_id: Map.get(node.params, :ticket_id),
          resolution: Map.get(node.params, :resolution),
          commit_sha: Map.get(node.params, :commit_sha)
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  def compile_session_node(
        %IR.Node{op: "session_context.ticket_update"} = node,
        index,
        registers
      ) do
    [
      %Instruction{
        op: :ticket_update,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          ticket_id: Map.get(node.params, :ticket_id),
          updates: Map.get(node.params, :updates, %{})
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  def compile_session_node(
        %IR.Node{op: "session_context.quality_check"} = node,
        index,
        registers
      ) do
    [
      %Instruction{
        op: :quality_check,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          check_type: Map.get(node.params, :check_type, "all"),
          checks: Map.get(node.params, :checks, ["compile", "test", "credo"]),
          strict: Map.get(node.params, :strict, true)
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  def compile_session_node(%IR.Node{op: "session_context.test_run"} = node, index, registers) do
    [
      %Instruction{
        op: :test_run,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          test_files: Map.get(node.params, :test_files, []),
          coverage: Map.get(node.params, :coverage, false),
          env: Map.get(node.params, :env, "test")
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  def compile_session_node(%IR.Node{op: "session_context.benchmark"} = node, index, registers) do
    [
      %Instruction{
        op: :benchmark,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          benchmark_name: Map.get(node.params, :benchmark_name),
          iterations: Map.get(node.params, :iterations, 1000),
          warmup: Map.get(node.params, :warmup, 100)
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  def compile_session_node(%IR.Node{op: "session_context.git_commit"} = node, index, registers) do
    [
      %Instruction{
        op: :git_commit,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          message: Map.get(node.params, :message),
          files: Map.get(node.params, :files, []),
          amend: Map.get(node.params, :amend, false)
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  def compile_session_node(%IR.Node{op: "session_context.git_push"} = node, index, registers) do
    [
      %Instruction{
        op: :git_push,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          remote: Map.get(node.params, :remote, "origin"),
          branch: Map.get(node.params, :branch),
          force: Map.get(node.params, :force, false)
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  def compile_session_node(%IR.Node{op: "session_context.decision"} = node, index, registers) do
    [
      %Instruction{
        op: :record_decision,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          decision: Map.get(node.params, :decision),
          rationale: Map.get(node.params, :rationale),
          impact: Map.get(node.params, :impact, "medium"),
          alternatives: Map.get(node.params, :alternatives, [])
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  def compile_session_node(
        %IR.Node{op: "session_context.squad_deploy"} = node,
        index,
        registers
      ) do
    [
      %Instruction{
        op: :squad_deploy,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          squad_id: Map.get(node.params, :squad_id),
          agents: Map.get(node.params, :agents, []),
          coordination: Map.get(node.params, :coordination, "parallel")
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  def compile_session_node(
        %IR.Node{op: "session_context.squad_aggregate"} = node,
        index,
        registers
      ) do
    [
      %Instruction{
        op: :squad_aggregate,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          squad_id: Map.get(node.params, :squad_id),
          aggregation: Map.get(node.params, :aggregation, "merge")
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  # Fallback for unrecognized session operations
  def compile_session_node(%IR.Node{} = node, index, registers) do
    [
      %Instruction{
        op: :transform,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{operation: node.op, params: node.params},
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  # === File Operations ===

  defp compile_file_operation(:create, node, index, registers) do
    [
      %Instruction{
        op: :file_create,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          path: Map.get(node.params, :path),
          content: Map.get(node.params, :content),
          mode: Map.get(node.params, :mode, "0644")
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  defp compile_file_operation(:modify, node, index, registers) do
    [
      %Instruction{
        op: :file_modify,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          path: Map.get(node.params, :path),
          diff: Map.get(node.params, :diff),
          old_content: Map.get(node.params, :old_content),
          new_content: Map.get(node.params, :new_content)
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  defp compile_file_operation(:delete, node, index, registers) do
    [
      %Instruction{
        op: :file_delete,
        id: "i#{index}_#{node.id}",
        node_id: node.id,
        args: %{
          path: Map.get(node.params, :path),
          backup: Map.get(node.params, :backup, false)
        },
        inputs: compile_node_inputs(node, registers),
        outputs: compile_node_outputs(node, registers),
        metadata: build_metadata(node)
      }
    ]
  end

  # === Helper Functions ===

  defp compile_node_inputs(%IR.Node{inputs: inputs}, registers) do
    Enum.map(inputs, fn input ->
      Map.get(registers, input.artifact, "r_unknown_#{input.artifact}")
    end)
  end

  defp compile_node_outputs(%IR.Node{outputs: outputs}, registers) do
    Enum.map(outputs, fn output ->
      Map.get(registers, output.artifact, "r_unknown_#{output.artifact}")
    end)
  end

  defp build_metadata(%IR.Node{} = node) do
    %{
      name: node.name,
      tags: node.tags || [],
      constraints: node.constraints,
      session_specific: true
    }
  end

  @doc """
  Get list of all session operation names.

  ## Examples

      iex> Instructions.session_operations()
      ["session_context.start", "session_context.end", ...]
  """
  @spec session_operations() :: [String.t()]
  def session_operations, do: @session_operations

  @doc """
  Map session operation to PVM instruction op.

  ## Examples

      iex> Instructions.operation_to_op("session_context.start")
      :session_start

      iex> Instructions.operation_to_op("session_context.git_commit")
      :git_commit
  """
  @spec operation_to_op(String.t()) :: atom() | nil
  def operation_to_op("session_context.start"), do: :session_start
  def operation_to_op("session_context.end"), do: :session_end
  def operation_to_op("session_context.file_change"), do: :file_modify
  def operation_to_op("session_context.file_create"), do: :file_create
  def operation_to_op("session_context.file_modify"), do: :file_modify
  def operation_to_op("session_context.file_delete"), do: :file_delete
  def operation_to_op("session_context.ticket_create"), do: :ticket_create
  def operation_to_op("session_context.ticket_complete"), do: :ticket_complete
  def operation_to_op("session_context.ticket_update"), do: :ticket_update
  def operation_to_op("session_context.quality_check"), do: :quality_check
  def operation_to_op("session_context.test_run"), do: :test_run
  def operation_to_op("session_context.benchmark"), do: :benchmark
  def operation_to_op("session_context.git_commit"), do: :git_commit
  def operation_to_op("session_context.git_push"), do: :git_push
  def operation_to_op("session_context.decision"), do: :record_decision
  def operation_to_op("session_context.squad_deploy"), do: :squad_deploy
  def operation_to_op("session_context.squad_aggregate"), do: :squad_aggregate
  def operation_to_op(_), do: nil
end
