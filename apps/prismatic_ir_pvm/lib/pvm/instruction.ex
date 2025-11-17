defmodule PVM.Instruction do
  @moduledoc """
  PVM (Program Verifiable Model) instruction definition.

  PVM instructions are the executable "bytecode" compiled from IR nodes.
  Each instruction represents a single atomic operation that can be:
  - Validated before execution
  - Executed deterministically
  - Logged for audit trail
  - Replayed for debugging

  ## Instruction Types

  ### Core Instructions (11)
  - `:read_data` - Fetch data from external source (maps to IR :input nodes)
  - `:transform` - Process data through function/agent (maps to IR :transform nodes)
  - `:aggregate` - Combine multiple inputs (maps to IR :aggregate nodes)
  - `:write_data` - Persist data or trigger side effect (maps to IR :side_effect nodes)
  - `:write_output` - Write final output data (maps to IR :output nodes)
  - `:branch` - Conditional execution (compiled from guards)
  - `:call_tool` - Call MCP server tool
  - `:parallel_begin` - Start parallel execution group
  - `:parallel_end` - End parallel execution group
  - `:log` - Log message for audit trail
  - `:assert` - Runtime assertion

  ### Category A - IO/Crawling Instructions (12)
  - `:http_fetch` - HTTP request with headers, auth, and advanced options
  - `:browser_script` - Browser automation via Chrome DevTools Protocol
  - `:pagination` - Smart pagination handling with auto-detection
  - `:rate_limit` - Request throttling and queuing with backoff
  - `:proxy_rotate` - Proxy rotation for stealth and rate limit avoidance
  - `:session_manage` - Cookie and session state management
  - `:download_file` - File download with validation and progress tracking
  - `:upload_data` - Data upload operations with multipart support
  - `:websocket_connect` - WebSocket connections for real-time data
  - `:api_auth` - API authentication flow (OAuth, JWT, API keys)
  - `:retry_logic` - Exponential backoff retry with jitter
  - `:timeout_handle` - Timeout management with graceful degradation

  ### Category B - Extraction/Parsing Instructions (10)
  - `:parse_html` - DOM parsing with CSS/XPath selectors
  - `:extract_pattern` - Regex and pattern-based extraction
  - `:normalize_entity` - Entity normalization (emails, phones, addresses)
  - `:json_transform` - JSON manipulation and transformation
  - `:csv_parse` - CSV parsing with schema validation
  - `:xml_extract` - XML/RSS/Atom parsing and extraction
  - `:pdf_extract` - PDF text extraction with layout analysis
  - `:image_ocr` - OCR text extraction from images
  - `:validate_format` - Data format validation (email, URL, phone, etc.)
  - `:schema_validate` - Schema compliance validation (JSON Schema, XSD)

  ### Category C - Session Context Instructions (13)
  - `:session_start` - Initialize session context
  - `:session_end` - Finalize session with deliverables
  - `:file_create` - Create new file with content
  - `:file_modify` - Modify existing file (with diff tracking)
  - `:file_delete` - Delete file
  - `:ticket_create` - Create TODO/PLAT ticket
  - `:ticket_complete` - Mark ticket as complete
  - `:ticket_update` - Update ticket status/metadata
  - `:quality_check` - Run quality validation (mix compile, credo, etc.)
  - `:test_run` - Execute test suite
  - `:benchmark` - Run performance benchmark
  - `:git_commit` - Create git commit
  - `:git_push` - Push to remote
  - `:record_decision` - Record strategic/technical decision
  - `:squad_deploy` - Deploy multi-agent squad
  - `:squad_aggregate` - Aggregate squad results

  ## Instruction Structure

  Each instruction has:
  - `op` - Operation type (one of the types above)
  - `id` - Unique instruction ID (for debugging/logging)
  - `node_id` - Original IR node ID (for traceability)
  - `args` - Operation-specific arguments
  - `inputs` - List of input register names
  - `outputs` - List of output register names
  - `metadata` - Additional metadata (tags, constraints, etc.)
  """

  @enforce_keys [:op, :id, :node_id, :args, :inputs, :outputs]
  defstruct [:op, :id, :node_id, :args, :inputs, :outputs, :metadata]

  @type op ::
          # Core Instructions (11)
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
          # Category A - IO/Crawling (12)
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
          # Category B - Extraction/Parsing (10)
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
          # Category C - Session Context (16)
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
          op: op(),
          id: String.t(),
          node_id: String.t(),
          args: map(),
          inputs: [String.t()],
          outputs: [String.t()],
          metadata: map() | nil
        }

  @doc """
  Creates a new PVM instruction.
  """
  @spec new(keyword()) :: t()
  def new(attrs) do
    defaults = [metadata: %{}]
    struct!(__MODULE__, defaults ++ attrs)
  end

  @doc """
  Converts a map (from database JSONB) to a PVM.Instruction struct.

  Handles both string keys (from JSON/JSONB) and atom keys.

  ## Examples

      iex> PVM.Instruction.from_map(%{
      ...>   "op" => "read_data",
      ...>   "id" => "i1",
      ...>   "node_id" => "n1",
      ...>   "args" => %{"source" => "api"},
      ...>   "inputs" => [],
      ...>   "outputs" => ["r1"],
      ...>   "metadata" => %{}
      ...> })
      %PVM.Instruction{op: :read_data, id: "i1", ...}
  """
  @spec from_map(map()) :: t()
  def from_map(map) when is_map(map) do
    %__MODULE__{
      op: normalize_op(map["op"] || map[:op]),
      id: map["id"] || map[:id],
      node_id: map["node_id"] || map[:node_id],
      args: normalize_args(map["args"] || map[:args] || %{}),
      inputs: map["inputs"] || map[:inputs] || [],
      outputs: map["outputs"] || map[:outputs] || [],
      metadata: map["metadata"] || map[:metadata] || %{}
    }
  end

  # Converts string op to atom
  defp normalize_op(op) when is_atom(op), do: op
  defp normalize_op(op) when is_binary(op), do: String.to_existing_atom(op)

  # Normalizes args to have atom keys where needed
  defp normalize_args(args) when is_map(args) do
    args
    |> Enum.map(fn {k, v} ->
      key = if is_binary(k), do: String.to_existing_atom(k), else: k
      {key, v}
    end)
    |> Map.new()
  end

  @doc """
  Returns the category of an instruction.
  """
  @spec category(t()) :: :core | :io_crawling | :extraction_parsing | :session_context
  def category(%__MODULE__{op: op}) do
    cond do
      op in [:read_data, :transform, :aggregate, :write_data, :write_output, :branch, :call_tool,
             :parallel_begin, :parallel_end, :log, :assert] ->
        :core

      op in [:http_fetch, :browser_script, :pagination, :rate_limit, :proxy_rotate,
             :session_manage, :download_file, :upload_data, :websocket_connect, :api_auth,
             :retry_logic, :timeout_handle] ->
        :io_crawling

      op in [:parse_html, :extract_pattern, :normalize_entity, :json_transform, :csv_parse,
             :xml_extract, :pdf_extract, :image_ocr, :validate_format, :schema_validate] ->
        :extraction_parsing

      op in [:session_start, :session_end, :file_create, :file_modify, :file_delete,
             :ticket_create, :ticket_complete, :ticket_update, :quality_check, :test_run,
             :benchmark, :git_commit, :git_push, :record_decision, :squad_deploy, :squad_aggregate] ->
        :session_context

      true ->
        :core
    end
  end

  @doc """
  Returns true if instruction is a control flow instruction.
  """
  @spec control_flow?(t()) :: boolean()
  def control_flow?(%__MODULE__{op: op}) when op in [:branch, :parallel_begin, :parallel_end],
    do: true

  def control_flow?(%__MODULE__{}), do: false

  @doc """
  Returns true if instruction has side effects.
  """
  @spec side_effect?(t()) :: boolean()
  def side_effect?(%__MODULE__{op: op})
      when op in [:write_data, :write_output, :call_tool, :download_file, :upload_data,
                   :websocket_connect, :session_manage, :file_create, :file_modify, :file_delete,
                   :ticket_create, :ticket_complete, :ticket_update, :git_commit, :git_push],
      do: true

  def side_effect?(%__MODULE__{}), do: false

  @doc """
  Returns true if instruction is parallelizable.
  """
  @spec parallelizable?(t()) :: boolean()
  def parallelizable?(%__MODULE__{op: op})
      when op in [:read_data, :transform, :aggregate, :http_fetch, :parse_html, :extract_pattern,
                   :normalize_entity, :json_transform, :csv_parse, :xml_extract, :pdf_extract,
                   :image_ocr, :validate_format, :schema_validate],
      do: true

  def parallelizable?(%__MODULE__{}), do: false

  @doc """
  Returns true if instruction requires network access.
  """
  @spec network_access?(t()) :: boolean()
  def network_access?(%__MODULE__{op: op})
      when op in [:http_fetch, :browser_script, :websocket_connect, :api_auth, :download_file,
                   :upload_data],
      do: true

  def network_access?(%__MODULE__{}), do: false

  @doc """
  Returns true if instruction performs data transformation.
  """
  @spec data_transformation?(t()) :: boolean()
  def data_transformation?(%__MODULE__{op: op})
      when op in [:transform, :parse_html, :extract_pattern, :normalize_entity, :json_transform,
                   :csv_parse, :xml_extract, :pdf_extract, :image_ocr],
      do: true

  def data_transformation?(%__MODULE__{}), do: false

  @doc """
  Validates instruction structure.
  """
  @spec validate(t()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{} = instruction) do
    cond do
      instruction.id == nil || instruction.id == "" ->
        {:error, "Instruction ID cannot be empty"}

      instruction.node_id == nil || instruction.node_id == "" ->
        {:error, "Instruction must reference original node ID"}

      !is_map(instruction.args) ->
        {:error, "Instruction args must be a map"}

      !is_list(instruction.inputs) ->
        {:error, "Instruction inputs must be a list"}

      !is_list(instruction.outputs) ->
        {:error, "Instruction outputs must be a list"}

      true ->
        validate_op_specific(instruction)
    end
  end

  defp validate_op_specific(%__MODULE__{op: :read_data} = instruction) do
    if Map.has_key?(instruction.args, :source) do
      :ok
    else
      {:error, "read_data instruction requires :source in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :transform} = instruction) do
    if Map.has_key?(instruction.args, :operation) do
      :ok
    else
      {:error, "transform instruction requires :operation in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :aggregate} = instruction) do
    if length(instruction.inputs) >= 2 do
      :ok
    else
      {:error, "aggregate instruction requires at least 2 inputs"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :write_data} = instruction) do
    if Map.has_key?(instruction.args, :destination) do
      :ok
    else
      {:error, "write_data instruction requires :destination in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :write_output} = instruction) do
    if Map.has_key?(instruction.args, :destination) do
      :ok
    else
      {:error, "write_output instruction requires :destination in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :branch} = instruction) do
    cond do
      !Map.has_key?(instruction.args, :condition) ->
        {:error, "branch instruction requires :condition in args"}

      !Map.has_key?(instruction.args, :on_true) ->
        {:error, "branch instruction requires :on_true in args"}

      !Map.has_key?(instruction.args, :on_false) ->
        {:error, "branch instruction requires :on_false in args"}

      true ->
        :ok
    end
  end

  defp validate_op_specific(%__MODULE__{op: :call_tool} = instruction) do
    cond do
      !Map.has_key?(instruction.args, :server) ->
        {:error, "call_tool instruction requires :server in args"}

      !Map.has_key?(instruction.args, :tool) ->
        {:error, "call_tool instruction requires :tool in args"}

      true ->
        :ok
    end
  end

  defp validate_op_specific(%__MODULE__{op: :parallel_begin} = instruction) do
    if Map.has_key?(instruction.args, :group_id) do
      :ok
    else
      {:error, "parallel_begin instruction requires :group_id in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :parallel_end} = instruction) do
    if Map.has_key?(instruction.args, :group_id) do
      :ok
    else
      {:error, "parallel_end instruction requires :group_id in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :log}), do: :ok
  defp validate_op_specific(%__MODULE__{op: :assert}), do: :ok

  # Category A - IO/Crawling validations

  defp validate_op_specific(%__MODULE__{op: :http_fetch} = instruction) do
    if Map.has_key?(instruction.args, :url) do
      :ok
    else
      {:error, "http_fetch instruction requires :url in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :browser_script} = instruction) do
    if Map.has_key?(instruction.args, :script) do
      :ok
    else
      {:error, "browser_script instruction requires :script in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :pagination} = instruction) do
    if Map.has_key?(instruction.args, :strategy) do
      :ok
    else
      {:error, "pagination instruction requires :strategy in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :rate_limit} = instruction) do
    if Map.has_key?(instruction.args, :requests_per_second) do
      :ok
    else
      {:error, "rate_limit instruction requires :requests_per_second in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :proxy_rotate}), do: :ok

  defp validate_op_specific(%__MODULE__{op: :session_manage}), do: :ok

  defp validate_op_specific(%__MODULE__{op: :download_file} = instruction) do
    if Map.has_key?(instruction.args, :url) do
      :ok
    else
      {:error, "download_file instruction requires :url in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :upload_data} = instruction) do
    cond do
      !Map.has_key?(instruction.args, :url) ->
        {:error, "upload_data instruction requires :url in args"}

      !Map.has_key?(instruction.args, :data) ->
        {:error, "upload_data instruction requires :data in args"}

      true ->
        :ok
    end
  end

  defp validate_op_specific(%__MODULE__{op: :websocket_connect} = instruction) do
    if Map.has_key?(instruction.args, :url) do
      :ok
    else
      {:error, "websocket_connect instruction requires :url in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :api_auth} = instruction) do
    if Map.has_key?(instruction.args, :auth_type) do
      :ok
    else
      {:error, "api_auth instruction requires :auth_type in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :retry_logic}), do: :ok

  defp validate_op_specific(%__MODULE__{op: :timeout_handle}), do: :ok

  # Category B - Extraction/Parsing validations

  defp validate_op_specific(%__MODULE__{op: :parse_html} = instruction) do
    if Map.has_key?(instruction.args, :selector) do
      :ok
    else
      {:error, "parse_html instruction requires :selector in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :extract_pattern} = instruction) do
    if Map.has_key?(instruction.args, :pattern) do
      :ok
    else
      {:error, "extract_pattern instruction requires :pattern in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :normalize_entity} = instruction) do
    if Map.has_key?(instruction.args, :entity_type) do
      :ok
    else
      {:error, "normalize_entity instruction requires :entity_type in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :json_transform} = instruction) do
    if Map.has_key?(instruction.args, :transformation) do
      :ok
    else
      {:error, "json_transform instruction requires :transformation in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :csv_parse}), do: :ok

  defp validate_op_specific(%__MODULE__{op: :xml_extract} = instruction) do
    if Map.has_key?(instruction.args, :xpath) do
      :ok
    else
      {:error, "xml_extract instruction requires :xpath in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :pdf_extract}), do: :ok

  defp validate_op_specific(%__MODULE__{op: :image_ocr}), do: :ok

  defp validate_op_specific(%__MODULE__{op: :validate_format} = instruction) do
    if Map.has_key?(instruction.args, :format) do
      :ok
    else
      {:error, "validate_format instruction requires :format in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :schema_validate} = instruction) do
    if Map.has_key?(instruction.args, :schema) do
      :ok
    else
      {:error, "schema_validate instruction requires :schema in args"}
    end
  end

  # Category C - Session Context validations

  defp validate_op_specific(%__MODULE__{op: :session_start}), do: :ok
  defp validate_op_specific(%__MODULE__{op: :session_end}), do: :ok
  defp validate_op_specific(%__MODULE__{op: :record_decision}), do: :ok
  defp validate_op_specific(%__MODULE__{op: :squad_deploy}), do: :ok
  defp validate_op_specific(%__MODULE__{op: :squad_aggregate}), do: :ok
  defp validate_op_specific(%__MODULE__{op: :quality_check}), do: :ok
  defp validate_op_specific(%__MODULE__{op: :test_run}), do: :ok
  defp validate_op_specific(%__MODULE__{op: :benchmark}), do: :ok

  defp validate_op_specific(%__MODULE__{op: op} = instruction)
       when op in [:file_create, :file_modify, :file_delete] do
    if Map.has_key?(instruction.args, :path) do
      :ok
    else
      {:error, "#{op} instruction requires :path in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: op} = instruction)
       when op in [:ticket_create, :ticket_complete, :ticket_update] do
    if Map.has_key?(instruction.args, :ticket_id) do
      :ok
    else
      {:error, "#{op} instruction requires :ticket_id in args"}
    end
  end

  defp validate_op_specific(%__MODULE__{op: :git_commit}), do: :ok
  defp validate_op_specific(%__MODULE__{op: :git_push}), do: :ok

  @doc """
  Returns human-readable description of instruction.
  """
  @spec describe(t()) :: String.t()
  def describe(%__MODULE__{} = instruction) do
    case instruction.op do
      # Core instructions
      :read_data ->
        "Read data from #{instruction.args.source}"

      :transform ->
        "Transform via #{instruction.args.operation}"

      :aggregate ->
        "Aggregate #{length(instruction.inputs)} inputs"

      :write_data ->
        "Write data to #{instruction.args.destination}"

      :write_output ->
        "Write output to #{instruction.args.destination}"

      :branch ->
        "Branch on #{instruction.args.condition}"

      :call_tool ->
        "Call #{instruction.args.server}.#{instruction.args.tool}"

      :parallel_begin ->
        "Begin parallel group #{instruction.args.group_id}"

      :parallel_end ->
        "End parallel group #{instruction.args.group_id}"

      :log ->
        "Log: #{Map.get(instruction.args, :message, "")}"

      :assert ->
        "Assert: #{Map.get(instruction.args, :condition, "")}"

      # Category A - IO/Crawling
      :http_fetch ->
        "HTTP fetch from #{instruction.args.url}"

      :browser_script ->
        "Execute browser script"

      :pagination ->
        "Handle pagination (strategy: #{Map.get(instruction.args, :strategy, "auto")})"

      :rate_limit ->
        "Rate limit to #{instruction.args.requests_per_second} req/s"

      :proxy_rotate ->
        "Rotate proxy for request"

      :session_manage ->
        "Manage session state"

      :download_file ->
        "Download file from #{instruction.args.url}"

      :upload_data ->
        "Upload data to #{instruction.args.url}"

      :websocket_connect ->
        "WebSocket connect to #{instruction.args.url}"

      :api_auth ->
        "API authentication (type: #{instruction.args.auth_type})"

      :retry_logic ->
        "Retry with exponential backoff"

      :timeout_handle ->
        "Handle timeout with graceful degradation"

      # Category B - Extraction/Parsing
      :parse_html ->
        "Parse HTML with selector: #{instruction.args.selector}"

      :extract_pattern ->
        "Extract pattern: #{instruction.args.pattern}"

      :normalize_entity ->
        "Normalize #{instruction.args.entity_type} entity"

      :json_transform ->
        "Transform JSON"

      :csv_parse ->
        "Parse CSV data"

      :xml_extract ->
        "Extract XML with xpath: #{instruction.args.xpath}"

      :pdf_extract ->
        "Extract text from PDF"

      :image_ocr ->
        "OCR text extraction from image"

      :validate_format ->
        "Validate format: #{instruction.args.format}"

      :schema_validate ->
        "Validate against schema"

      # Category C - Session Context
      :session_start ->
        "Start session: #{Map.get(instruction.args, :agent, "unknown")}"

      :session_end ->
        "End session: #{Map.get(instruction.args, :status, "unknown")}"

      :file_create ->
        "Create file: #{Map.get(instruction.args, :path, "unknown")}"

      :file_modify ->
        "Modify file: #{Map.get(instruction.args, :path, "unknown")}"

      :file_delete ->
        "Delete file: #{Map.get(instruction.args, :path, "unknown")}"

      :ticket_create ->
        "Create ticket: #{Map.get(instruction.args, :ticket_id, "unknown")}"

      :ticket_complete ->
        "Complete ticket: #{Map.get(instruction.args, :ticket_id, "unknown")}"

      :ticket_update ->
        "Update ticket: #{Map.get(instruction.args, :ticket_id, "unknown")}"

      :quality_check ->
        "Quality check: #{Map.get(instruction.args, :check_type, "all")}"

      :test_run ->
        "Run tests"

      :benchmark ->
        "Run benchmark: #{Map.get(instruction.args, :benchmark_name, "unknown")}"

      :git_commit ->
        "Git commit: #{Map.get(instruction.args, :message, "no message")}"

      :git_push ->
        "Git push to #{Map.get(instruction.args, :remote, "origin")}"

      :record_decision ->
        "Record decision: #{Map.get(instruction.args, :decision, "unknown")}"

      :squad_deploy ->
        "Deploy squad: #{Map.get(instruction.args, :squad_id, "unknown")}"

      :squad_aggregate ->
        "Aggregate squad: #{Map.get(instruction.args, :squad_id, "unknown")}"
    end
  end
end
