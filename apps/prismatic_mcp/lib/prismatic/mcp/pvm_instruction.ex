defmodule Prismatic.MCP.PvmInstruction do
  @moduledoc """
  Local PVM Instruction struct for MCP server.

  This module mirrors the PVM.Instruction struct interface to avoid
  circular dependencies between prismatic_mcp and prismatic_ir_pvm.

  The struct is compatible with PVM.Scheduler.Adaptive expectations.

  ## Fields

  - `id` - Unique instruction identifier
  - `op` - Operation type (atom)
  - `node_id` - Associated IR node identifier
  - `args` - Operation arguments (map)
  - `inputs` - List of input register names
  - `outputs` - List of output register names
  - `metadata` - Additional metadata

  ## Example

      %Prismatic.MCP.PvmInstruction{
        id: "instr_001",
        op: :transform,
        node_id: "node_001",
        args: %{function: :my_transform},
        inputs: ["r1"],
        outputs: ["r2"],
        metadata: %{}
      }
  """

  @enforce_keys [:op]
  defstruct [:op, :id, :node_id, :args, :inputs, :outputs, :metadata]

  # Core Instructions
  @type op ::
          :read_data
          | :transform
          | :aggregate
          | :write_data
          | :write_output
          | :branch
          | :call_tool
          | :parallel_begin
          | :parallel_end
          | :log
          | :assert
          # IO/Crawling
          | :http_fetch
          | :browser_script
          | :pagination
          | :rate_limit
          | :proxy_rotate
          | :session_manage
          | :download_file
          | :upload_data
          | :websocket_connect
          | :api_auth
          | :retry_logic
          | :timeout_handle
          # Extraction/Parsing
          | :parse_html
          | :extract_pattern
          | :normalize_entity
          | :json_transform
          | :csv_parse
          | :xml_extract
          | :pdf_extract
          | :image_ocr
          | :validate_format
          | :schema_validate
          # Session Context
          | :session_start
          | :session_end
          | :file_create
          | :file_modify
          | :file_delete
          | :ticket_create
          | :ticket_complete
          | :ticket_update
          | :quality_check
          | :test_run
          | :benchmark
          | :git_commit
          | :git_push
          | :record_decision
          | :squad_deploy
          | :squad_aggregate

  @type t :: %__MODULE__{
          id: String.t() | nil,
          op: op(),
          node_id: String.t() | nil,
          args: map() | nil,
          inputs: [String.t()] | nil,
          outputs: [String.t()] | nil,
          metadata: map() | nil
        }

  @doc """
  Creates a new instruction from a map.

  ## Parameters

  - `data` - Map with instruction fields

  ## Returns

  - `{:ok, %Prismatic.MCP.PvmInstruction{}}` on success
  - `{:error, String.t()}` on failure

  ## Example

      iex> Prismatic.MCP.PvmInstruction.from_map(%{
      ...>   "id" => "test",
      ...>   "op" => "transform",
      ...>   "node_id" => "node_1"
      ...> })
      {:ok, %Prismatic.MCP.PvmInstruction{op: :transform, ...}}
  """
  @spec from_map(map()) :: {:ok, t()} | {:error, String.t()}
  def from_map(data) when is_map(data) do
    try do
      op = data |> Map.fetch!("op") |> parse_op()

      instruction = %__MODULE__{
        id: Map.get(data, "id"),
        op: op,
        node_id: Map.get(data, "node_id"),
        args: Map.get(data, "args", %{}),
        inputs: Map.get(data, "inputs", []),
        outputs: Map.get(data, "outputs", []),
        metadata: Map.get(data, "metadata", %{})
      }

      {:ok, instruction}
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  @spec parse_op(String.t() | atom()) :: op()
  defp parse_op(op) when is_atom(op), do: op
  defp parse_op(op) when is_binary(op), do: String.to_existing_atom(op)

  @doc """
  Converts instruction to a map suitable for JSON encoding.

  ## Returns

  Map with string keys representing the instruction.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = instruction) do
    %{
      "id" => instruction.id,
      "op" => Atom.to_string(instruction.op),
      "node_id" => instruction.node_id,
      "args" => instruction.args || %{},
      "inputs" => instruction.inputs || [],
      "outputs" => instruction.outputs || [],
      "metadata" => instruction.metadata || %{}
    }
  end
end
