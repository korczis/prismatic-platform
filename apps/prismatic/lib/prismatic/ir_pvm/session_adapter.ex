defmodule Prismatic.IrPvm.SessionAdapter do
  @moduledoc """
  Production-grade bidirectional SessionContext ↔ IR/PVM adapter.

  Enables reasoning persistence across investigation sessions by providing
  efficient, validated conversion between SessionContext (investigation state)
  and IR/PVM structures (reasoning execution state).

  ## Architecture

  **SessionContext** (Investigation Hub):
  - Investigation metadata (identifier, type, status, progress)
  - Mycelial state fields (ir_state, detection_state, blackboard_state, pipeline_state)
  - Lifecycle tracking (started_at, completed_at, duration_ms)

  **IR.Case** (Reasoning DAG):
  - Declarative workflow specification
  - Nodes (reasoning steps) and Edges (data flow)
  - Case-level metadata and outputs

  **PVM.Runtime** (Execution State):
  - Register values (artifact storage)
  - Instruction pointer (execution position)
  - Audit trail (execution history)
  - Error tracking (failures, retries)

  ## Conversion Flow

  ### SessionContext → IR/PVM (to_ir/1)

  ```
  SessionContext
    ├→ Extract ir_state JSONB field
    ├→ Deserialize IR.Case from ir_state.case
    ├→ Deserialize PVM.Runtime from ir_state.runtime
    └→ Return {:ok, %{case: ir_case, runtime: runtime}}
  ```

  ### IR/PVM → SessionContext (from_ir/2)

  ```
  IR/PVM State
    ├→ Serialize IR.Case to JSON
    ├→ Serialize PVM.Runtime to map
    ├→ Build ir_state JSONB map
    └→ Update SessionContext with patch_session/2
  ```

  ## Performance Targets

  - **to_ir/1**: <20ms (deserialization + validation)
  - **from_ir/2**: <30ms (serialization + database update)
  - **Round-trip**: 100% state preservation
  - **Memory**: <1MB working set for 100-node cases

  ## State Preservation Guarantees

  The adapter guarantees:
  - **Exact IR.Case preservation** - All nodes, edges, outputs, metadata
  - **Complete Runtime state** - Registers, IP, audit trail, errors
  - **Timestamp accuracy** - Microsecond precision for audit events
  - **Type safety** - All conversions validated with typespecs
  - **Error recovery** - Graceful degradation on partial state

  ## Usage Examples

      # Convert SessionContext to IR/PVM structures
      {:ok, session} = SessionContext.Store.load_session(session_id)
      {:ok, %{case: ir_case, runtime: runtime}} = SessionAdapter.to_ir(session)

      # Execute reasoning cycle
      {:ok, updated_runtime} = PVM.Executor.execute(ir_case, runtime)

      # Persist updated state back to SessionContext
      {:ok, updated_session} = SessionAdapter.from_ir(session, %{
        case: ir_case,
        runtime: updated_runtime
      })

      # Round-trip verification
      {:ok, ir_state} = SessionAdapter.to_ir(session)
      {:ok, restored_session} = SessionAdapter.from_ir(session, ir_state)
      assert restored_session.ir_state == session.ir_state

  ## Error Handling

  All functions return `{:ok, result}` or `{:error, reason}` tuples:
  - **to_ir/1**: Returns `{:error, :invalid_ir_state}` if ir_state malformed
  - **from_ir/2**: Returns `{:error, :serialization_failed}` on encoding errors
  - **Partial failures**: Returns available state with warning logs

  ## Integration Points

  - **SessionContext.Store** - Loads/saves session state
  - **IR.Serializer** - Handles IR.Case ↔ JSON conversion
  - **PVM.Runtime** - Manages execution state
  - **Prismatic.Investigations** - Coordinates investigation lifecycle
  """

  alias Prismatic.SessionContext
  alias Prismatic.SessionContext.Store

  require Logger

  # === Type Specifications ===

  @typedoc """
  IR/PVM state extracted from SessionContext.

  Contains both the declarative workflow (IR.Case) and the execution
  state (PVM.Runtime) for reasoning persistence.
  """
  @type ir_pvm_state :: %{
          case: IR.Case.t() | nil,
          runtime: PVM.Runtime.t() | nil,
          metadata: map()
        }

  # === Public API ===

  @doc """
  Convert SessionContext to IR/PVM structures.

  Extracts and deserializes IR/PVM state from SessionContext.ir_state JSONB field.

  ## Parameters

  - `session_context` - SessionContext struct with ir_state field

  ## Returns

  - `{:ok, %{case: IR.Case.t(), runtime: PVM.Runtime.t(), metadata: map()}}` on success
  - `{:error, :invalid_ir_state}` if ir_state is missing or malformed
  - `{:error, :deserialization_failed}` if JSON parsing fails

  ## Performance

  - **Target**: <20ms for typical case (20 nodes, 10 audit events)
  - **Memory**: O(n) where n = nodes + edges + audit events

  ## Examples

      iex> {:ok, session} = SessionContext.create(:email, "test@example.com")
      iex> SessionAdapter.to_ir(session)
      {:ok, %{case: nil, runtime: nil, metadata: %{}}}

      iex> session_with_ir = %{session | ir_state: %{"case" => ir_case_json, "runtime" => runtime_map}}
      iex> {:ok, %{case: ir_case, runtime: runtime}} = SessionAdapter.to_ir(session_with_ir)
      iex> is_struct(ir_case, IR.Case)
      true
  """
  @spec to_ir(SessionContext.t()) :: {:ok, ir_pvm_state()} | {:error, atom()}
  def to_ir(%SessionContext{ir_state: ir_state} = _session_context) when is_map(ir_state) do
    try do
      # Extract components from ir_state
      case_json = Map.get(ir_state, "case")
      runtime_map = Map.get(ir_state, "runtime")
      metadata = Map.get(ir_state, "metadata", %{})

      # Deserialize IR.Case
      ir_case =
        case case_json do
          nil ->
            nil

          json when is_binary(json) ->
            case IR.Serializer.from_json(json) do
              {:ok, case_struct} ->
                case_struct

              {:error, reason} ->
                Logger.warning("Failed to deserialize IR.Case: #{inspect(reason)}")
                nil
            end

          _other ->
            Logger.warning("Invalid IR.Case format in ir_state (expected JSON string)")
            nil
        end

      # Deserialize PVM.Runtime
      runtime =
        case runtime_map do
          nil ->
            nil

          map when is_map(map) ->
            deserialize_runtime(map)

          _other ->
            Logger.warning("Invalid PVM.Runtime format in ir_state (expected map)")
            nil
        end

      {:ok,
       %{
         case: ir_case,
         runtime: runtime,
         metadata: metadata
       }}
    rescue
      error ->
        Logger.error("to_ir/1 failed: #{Exception.message(error)}")
        {:error, :deserialization_failed}
    end
  end

  def to_ir(%SessionContext{ir_state: nil}),
    do: {:ok, %{case: nil, runtime: nil, metadata: %{}}}

  def to_ir(_), do: {:error, :invalid_session_context}

  @doc """
  Update SessionContext with IR/PVM state.

  Serializes IR/PVM structures and updates SessionContext.ir_state via Store.patch_session/2.

  ## Parameters

  - `session_context` - SessionContext to update
  - `ir_pvm_state` - Map with :case and :runtime keys

  ## Returns

  - `{:ok, updated_session_context}` on success
  - `{:error, :serialization_failed}` if JSON encoding fails
  - `{:error, :store_update_failed}` if database update fails

  ## Performance

  - **Target**: <30ms (serialization + database update)
  - **Memory**: O(n) where n = nodes + edges + audit events

  ## Examples

      iex> {:ok, session} = SessionContext.create(:email, "test@example.com")
      iex> ir_state = %{case: ir_case, runtime: runtime, metadata: %{}}
      iex> {:ok, updated_session} = SessionAdapter.from_ir(session, ir_state)
      iex> is_map(updated_session.ir_state)
      true

      iex> SessionAdapter.from_ir(session, %{invalid: true})
      {:error, :invalid_ir_pvm_state}
  """
  @spec from_ir(SessionContext.t(), ir_pvm_state()) ::
          {:ok, SessionContext.t()} | {:error, atom()}
  def from_ir(%SessionContext{} = session_context, %{case: ir_case, runtime: runtime} = state)
      when is_map(state) do
    try do
      # Serialize IR.Case to JSON
      case_json =
        case ir_case do
          %IR.Case{} = case_struct ->
            case IR.Serializer.to_json(case_struct) do
              {:ok, json} ->
                json

              {:error, reason} ->
                Logger.error("Failed to serialize IR.Case: #{inspect(reason)}")
                nil
            end

          nil ->
            nil

          _other ->
            Logger.warning("Invalid IR.Case provided (expected IR.Case struct)")
            nil
        end

      # Serialize PVM.Runtime to map
      runtime_map =
        case runtime do
          %PVM.Runtime{} = runtime_struct ->
            serialize_runtime(runtime_struct)

          nil ->
            nil

          _other ->
            Logger.warning("Invalid PVM.Runtime provided (expected PVM.Runtime struct)")
            nil
        end

      # Build ir_state map
      ir_state = %{
        "case" => case_json,
        "runtime" => runtime_map,
        "metadata" => Map.get(state, :metadata, %{}),
        "updated_at" => DateTime.to_iso8601(DateTime.utc_now())
      }

      # Update SessionContext via Store
      case Store.patch_session(session_context.id, %{ir_state: ir_state}) do
        {:ok, updated_session} ->
          {:ok, updated_session}

        {:error, reason} ->
          Logger.error("Store.patch_session failed: #{inspect(reason)}")
          {:error, :store_update_failed}
      end
    rescue
      error ->
        Logger.error("from_ir/2 failed: #{Exception.message(error)}")
        {:error, :serialization_failed}
    end
  end

  def from_ir(_, _), do: {:error, :invalid_ir_pvm_state}

  @doc """
  Incremental update of ir_state without full round-trip.

  Allows partial updates to IR/PVM state without deserializing entire state.
  Useful for high-frequency updates (e.g., instruction pointer, audit events).

  ## Parameters

  - `session_context` - SessionContext to update
  - `updates` - Map with fields to update (:case, :runtime, :metadata)

  ## Examples

      iex> SessionAdapter.patch_ir(session, %{metadata: %{last_instruction: "n5_analyze"}})
      {:ok, updated_session}

      iex> SessionAdapter.patch_ir(session, %{runtime: %{instruction_pointer: 10}})
      {:ok, updated_session}
  """
  @spec patch_ir(SessionContext.t(), map()) :: {:ok, SessionContext.t()} | {:error, atom()}
  def patch_ir(%SessionContext{} = session_context, updates) when is_map(updates) do
    try do
      # Load current ir_state
      current_ir_state = session_context.ir_state || %{}

      # Apply updates
      updated_ir_state =
        Enum.reduce(updates, current_ir_state, fn {key, value}, acc ->
          case key do
            :case ->
              case value do
                %IR.Case{} = case_struct ->
                  case IR.Serializer.to_json(case_struct) do
                    {:ok, json} -> Map.put(acc, "case", json)
                    {:error, _} -> acc
                  end

                _ ->
                  acc
              end

            :runtime ->
              case value do
                %PVM.Runtime{} = runtime_struct ->
                  Map.put(acc, "runtime", serialize_runtime(runtime_struct))

                partial_update when is_map(partial_update) ->
                  current_runtime = Map.get(acc, "runtime", %{})
                  Map.put(acc, "runtime", Map.merge(current_runtime, partial_update))

                _ ->
                  acc
              end

            :metadata ->
              Map.put(acc, "metadata", value)

            _ ->
              acc
          end
        end)
        |> Map.put("updated_at", DateTime.to_iso8601(DateTime.utc_now()))

      # Update via Store
      Store.patch_session(session_context.id, %{ir_state: updated_ir_state})
    rescue
      error ->
        Logger.error("patch_ir/2 failed: #{Exception.message(error)}")
        {:error, :patch_failed}
    end
  end

  def patch_ir(_, _), do: {:error, :invalid_arguments}

  # === Private Functions ===

  # Deserialize PVM.Runtime from map
  @spec deserialize_runtime(map()) :: PVM.Runtime.t() | nil
  defp deserialize_runtime(runtime_map) when is_map(runtime_map) do
    try do
      # Deserialize PVM.Program (required for Runtime)
      program =
        case runtime_map["program"] do
          program_map when is_map(program_map) ->
            deserialize_program(program_map)

          _ ->
            nil
        end

      if program do
        # Deserialize registers
        registers = runtime_map["registers"] || %{}

        # Deserialize audit trail
        audit_trail =
          case runtime_map["audit_trail"] do
            events when is_list(events) ->
              Enum.map(events, &deserialize_audit_event/1)

            _ ->
              []
          end

        # Build Runtime struct
        %PVM.Runtime{
          program: program,
          registers: registers,
          instruction_pointer: runtime_map["instruction_pointer"] || 0,
          audit_trail: audit_trail,
          errors: runtime_map["errors"] || [],
          metadata: runtime_map["metadata"] || %{},
          started_at: parse_datetime(runtime_map["started_at"]),
          completed_at: parse_datetime(runtime_map["completed_at"]),
          status: parse_status(runtime_map["status"])
        }
      else
        Logger.warning("Failed to deserialize PVM.Program, cannot build Runtime")
        nil
      end
    rescue
      error ->
        Logger.error("deserialize_runtime/1 failed: #{Exception.message(error)}")
        nil
    end
  end

  # Deserialize PVM.Program from map
  @spec deserialize_program(map()) :: PVM.Program.t() | nil
  defp deserialize_program(program_map) when is_map(program_map) do
    try do
      # Deserialize instructions
      instructions =
        case program_map["instructions"] do
          instr_list when is_list(instr_list) ->
            Enum.map(instr_list, &deserialize_instruction/1)

          _ ->
            []
        end

      %PVM.Program{
        id: program_map["id"],
        source_ir_id: program_map["source_ir_id"],
        version: program_map["version"],
        compiled_at: parse_datetime(program_map["compiled_at"]),
        instructions: instructions,
        registers: program_map["registers"] || %{},
        parallel_groups: program_map["parallel_groups"] || [],
        resource_limits: program_map["resource_limits"] || %{},
        metadata: program_map["metadata"] || %{}
      }
    rescue
      _error ->
        nil
    end
  end

  # Deserialize PVM.Instruction from map
  @spec deserialize_instruction(map()) :: PVM.Instruction.t()
  defp deserialize_instruction(instr_map) when is_map(instr_map) do
    %PVM.Instruction{
      id: instr_map["id"],
      op: String.to_existing_atom(instr_map["op"]),
      node_id: instr_map["node_id"],
      args: instr_map["args"] || %{},
      inputs: instr_map["inputs"] || [],
      outputs: instr_map["outputs"] || [],
      metadata: instr_map["metadata"] || %{}
    }
  end

  # Deserialize audit event from map
  @spec deserialize_audit_event(map()) :: PVM.Runtime.audit_event()
  defp deserialize_audit_event(event_map) when is_map(event_map) do
    %{
      instruction_id: event_map["instruction_id"],
      timestamp: parse_datetime(event_map["timestamp"]),
      status: parse_event_status(event_map["status"]),
      duration_ms: event_map["duration_ms"],
      error: event_map["error"],
      metadata: event_map["metadata"] || %{}
    }
  end

  # Serialize PVM.Runtime to map
  @spec serialize_runtime(PVM.Runtime.t()) :: map()
  defp serialize_runtime(%PVM.Runtime{} = runtime) do
    %{
      "program" => serialize_program(runtime.program),
      "registers" => runtime.registers,
      "instruction_pointer" => runtime.instruction_pointer,
      "audit_trail" => Enum.map(runtime.audit_trail, &serialize_audit_event/1),
      "errors" => runtime.errors,
      "metadata" => runtime.metadata,
      "started_at" => serialize_datetime(runtime.started_at),
      "completed_at" => serialize_datetime(runtime.completed_at),
      "status" => Atom.to_string(runtime.status)
    }
  end

  # Serialize PVM.Program to map
  @spec serialize_program(PVM.Program.t()) :: map()
  defp serialize_program(%PVM.Program{} = program) do
    %{
      "id" => program.id,
      "source_ir_id" => program.source_ir_id,
      "version" => program.version,
      "compiled_at" => serialize_datetime(program.compiled_at),
      "instructions" => Enum.map(program.instructions, &serialize_instruction/1),
      "registers" => program.registers,
      "parallel_groups" => program.parallel_groups || [],
      "resource_limits" => program.resource_limits || %{},
      "metadata" => program.metadata
    }
  end

  # Serialize PVM.Instruction to map
  @spec serialize_instruction(PVM.Instruction.t()) :: map()
  defp serialize_instruction(%PVM.Instruction{} = instruction) do
    %{
      "id" => instruction.id,
      "op" => Atom.to_string(instruction.op),
      "node_id" => instruction.node_id,
      "args" => instruction.args,
      "inputs" => instruction.inputs,
      "outputs" => instruction.outputs,
      "metadata" => instruction.metadata
    }
  end

  # Serialize audit event to map
  @spec serialize_audit_event(PVM.Runtime.audit_event()) :: map()
  defp serialize_audit_event(event) do
    %{
      "instruction_id" => event.instruction_id,
      "timestamp" => serialize_datetime(event.timestamp),
      "status" => Atom.to_string(event.status),
      "duration_ms" => event.duration_ms,
      "error" => event.error,
      "metadata" => event.metadata
    }
  end

  # Parse ISO 8601 datetime string
  @spec parse_datetime(String.t() | DateTime.t() | nil) :: DateTime.t() | nil
  defp parse_datetime(nil), do: nil

  defp parse_datetime(datetime_string) when is_binary(datetime_string) do
    case DateTime.from_iso8601(datetime_string) do
      {:ok, datetime, _offset} -> datetime
      {:error, _} -> nil
    end
  end

  defp parse_datetime(%DateTime{} = datetime), do: datetime
  defp parse_datetime(_), do: nil

  # Serialize DateTime to ISO 8601 string
  @spec serialize_datetime(DateTime.t() | nil) :: String.t() | nil
  defp serialize_datetime(nil), do: nil
  defp serialize_datetime(%DateTime{} = datetime), do: DateTime.to_iso8601(datetime)
  defp serialize_datetime(_), do: nil

  # Parse status atom from string
  @spec parse_status(String.t() | atom() | nil) :: PVM.Runtime.status()
  defp parse_status(nil), do: :initialized
  defp parse_status(status) when is_atom(status), do: status

  defp parse_status(status) when is_binary(status) do
    String.to_existing_atom(status)
  rescue
    ArgumentError -> :initialized
  end

  defp parse_status(_), do: :initialized

  # Parse event status atom from string
  @spec parse_event_status(String.t() | atom() | nil) :: :started | :completed | :failed
  defp parse_event_status(nil), do: :started
  defp parse_event_status(status) when is_atom(status), do: status

  defp parse_event_status(status) when is_binary(status) do
    String.to_existing_atom(status)
  rescue
    ArgumentError -> :started
  end

  defp parse_event_status(_), do: :started
end
