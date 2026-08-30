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

  ### Category C - Session Context Instructions (17)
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
  - `:external_issue_tracking` - Create external issue tracking entry (GitLab, GitHub, etc.)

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

  @enforce_keys [:op]
  defstruct [:op, :id, :node_id, :args, :inputs, :outputs, :metadata]

  # Core Instructions (11)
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
          # Category C - Session Context (17)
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
          | :external_issue_tracking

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
      %PVM.Instruction{
        op: :read_data,
        id: "i1",
        node_id: "n1",
        args: %{source: "api"},
        inputs: [],
        outputs: ["r1"],
        metadata: %{}
      }
  """
  @spec from_map(map()) :: t()
  def from_map(map) when is_map(map) do
    %__MODULE__{
      op: normalize_op(map["op"] || Map.get(map, :op)),
      id: map["id"] || Map.get(map, :id),
      node_id: map["node_id"] || Map.get(map, :node_id),
      args: normalize_args(Map.get(map, "args") || Map.get(map, :args) || %{}),
      inputs: Map.get(map, "inputs") || Map.get(map, :inputs) || [],
      outputs: Map.get(map, "outputs") || Map.get(map, :outputs) || [],
      metadata: Map.get(map, "metadata") || Map.get(map, :metadata) || %{}
    }
  end

  # Converts string op to atom
  defp normalize_op(op) when is_atom(op), do: op
  defp normalize_op(op) when is_binary(op), do: String.to_existing_atom(op)

  # Normalizes args to have atom keys where needed
  defp normalize_args(args) when is_map(args) do
    args
    |> Map.new(fn {k, v} ->
      key = if is_binary(k), do: String.to_existing_atom(k), else: k
      {key, v}
    end)
  end

  @doc """
  Returns the category of an instruction.
  """
  @spec category(t()) :: :core | :io_crawling | :extraction_parsing | :session_context
  def category(%__MODULE__{op: op}) do
    cond do
      op in [
        :read_data,
        :transform,
        :aggregate,
        :write_data,
        :write_output,
        :branch,
        :call_tool,
        :parallel_begin,
        :parallel_end,
        :log,
        :assert
      ] ->
        :core

      op in [
        :http_fetch,
        :browser_script,
        :pagination,
        :rate_limit,
        :proxy_rotate,
        :session_manage,
        :download_file,
        :upload_data,
        :websocket_connect,
        :api_auth,
        :retry_logic,
        :timeout_handle
      ] ->
        :io_crawling

      op in [
        :parse_html,
        :extract_pattern,
        :normalize_entity,
        :json_transform,
        :csv_parse,
        :xml_extract,
        :pdf_extract,
        :image_ocr,
        :validate_format,
        :schema_validate
      ] ->
        :extraction_parsing

      op in [
        :session_start,
        :session_end,
        :file_create,
        :file_modify,
        :file_delete,
        :ticket_create,
        :ticket_complete,
        :ticket_update,
        :quality_check,
        :test_run,
        :benchmark,
        :git_commit,
        :git_push,
        :record_decision,
        :squad_deploy,
        :squad_aggregate
      ] ->
        :session_context

      true ->
        :core
    end
  end

  @doc """
  Returns true if instruction is a control flow instruction.
  """
  @spec control_flow?(t()) :: boolean()
  def control_flow?(%__MODULE__{op: op}) when op in [:branch, :parallel_begin, :parallel_end], do: true

  def control_flow?(%__MODULE__{}), do: false

  @doc """
  Returns true if instruction has side effects.
  """
  @spec side_effect?(t()) :: boolean()
  def side_effect?(%__MODULE__{op: op})
      when op in [
             :write_data,
             :write_output,
             :call_tool,
             :download_file,
             :upload_data,
             :websocket_connect,
             :session_manage,
             :file_create,
             :file_modify,
             :file_delete,
             :ticket_create,
             :ticket_complete,
             :ticket_update,
             :git_commit,
             :git_push
           ], do: true

  def side_effect?(%__MODULE__{}), do: false

  @doc """
  Returns true if instruction is parallelizable.
  """
  @spec parallelizable?(t()) :: boolean()
  def parallelizable?(%__MODULE__{op: op})
      when op in [
             :read_data,
             :transform,
             :aggregate,
             :http_fetch,
             :parse_html,
             :extract_pattern,
             :normalize_entity,
             :json_transform,
             :csv_parse,
             :xml_extract,
             :pdf_extract,
             :image_ocr,
             :validate_format,
             :schema_validate
           ], do: true

  def parallelizable?(%__MODULE__{}), do: false

  @doc """
  Returns true if instruction requires network access.
  """
  @spec network_access?(t()) :: boolean()
  def network_access?(%__MODULE__{op: op})
      when op in [:http_fetch, :browser_script, :websocket_connect, :api_auth, :download_file, :upload_data], do: true

  def network_access?(%__MODULE__{}), do: false

  @doc """
  Returns true if instruction performs data transformation.
  """
  @spec data_transformation?(t()) :: boolean()
  def data_transformation?(%__MODULE__{op: op})
      when op in [
             :transform,
             :parse_html,
             :extract_pattern,
             :normalize_entity,
             :json_transform,
             :csv_parse,
             :xml_extract,
             :pdf_extract,
             :image_ocr
           ], do: true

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

  defp validate_op_specific(%__MODULE__{op: op} = instruction) when op in [:file_create, :file_modify, :file_delete] do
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
    case description_dispatch_table()[instruction.op] do
      nil ->
        "Unknown instruction: #{instruction.op}"

      description_fn when is_function(description_fn) ->
        description_fn.(instruction)

      {template, args_fn} when is_binary(template) and is_function(args_fn) ->
        args = args_fn.(instruction.args)

        String.replace(template, ~r/\{(\w+)\}/, fn _, key ->
          Map.get(args, key, "unknown")
        end)
    end
  end

  # Description dispatch table - reduces cyclomatic complexity from 50 to 3
  defp description_dispatch_table do
    %{
      # Core instructions
      read_data: fn i -> "Read data from #{i.args.source}" end,
      transform: fn i -> "Transform via #{i.args.operation}" end,
      aggregate: fn i -> "Aggregate #{length(i.inputs)} inputs" end,
      write_data: fn i -> "Write data to #{i.args.destination}" end,
      write_output: fn i -> "Write output to #{i.args.destination}" end,
      branch: fn i -> "Branch on #{i.args.condition}" end,
      call_tool: fn i -> "Call #{i.args.server}.#{i.args.tool}" end,
      parallel_begin: fn i -> "Begin parallel group #{i.args.group_id}" end,
      parallel_end: fn i -> "End parallel group #{i.args.group_id}" end,
      log: fn i -> "Log: #{Map.get(i.args, :message, "")}" end,
      assert: fn i -> "Assert: #{Map.get(i.args, :condition, "")}" end,

      # Category A - IO/Crawling
      http_fetch: fn i -> "HTTP fetch from #{i.args.url}" end,
      browser_script: fn _ -> "Execute browser script" end,
      pagination: fn i -> "Handle pagination (strategy: #{Map.get(i.args, :strategy, "auto")})" end,
      rate_limit: fn i -> "Rate limit to #{i.args.requests_per_second} req/s" end,
      proxy_rotate: fn _ -> "Rotate proxy for request" end,
      session_manage: fn _ -> "Manage session state" end,
      download_file: fn i -> "Download file from #{i.args.url}" end,
      upload_data: fn i -> "Upload data to #{i.args.url}" end,
      websocket_connect: fn i -> "WebSocket connect to #{i.args.url}" end,
      api_auth: fn i -> "API authentication (type: #{i.args.auth_type})" end,
      retry_logic: fn _ -> "Retry with exponential backoff" end,
      timeout_handle: fn _ -> "Handle timeout with graceful degradation" end,

      # Category B - Extraction/Parsing
      parse_html: fn i -> "Parse HTML with selector: #{i.args.selector}" end,
      extract_pattern: fn i -> "Extract pattern: #{i.args.pattern}" end,
      normalize_entity: fn i -> "Normalize #{i.args.entity_type} entity" end,
      json_transform: fn _ -> "Transform JSON" end,
      csv_parse: fn _ -> "Parse CSV data" end,
      xml_extract: fn i -> "Extract XML with xpath: #{i.args.xpath}" end,
      pdf_extract: fn _ -> "Extract text from PDF" end,
      image_ocr: fn _ -> "OCR text extraction from image" end,
      validate_format: fn i -> "Validate format: #{i.args.format}" end,
      schema_validate: fn _ -> "Validate against schema" end,

      # Category C - Session Context
      session_start: fn i -> "Start session: #{Map.get(i.args, :agent, "unknown")}" end,
      session_end: fn i -> "End session: #{Map.get(i.args, :status, "unknown")}" end,
      file_create: fn i -> "Create file: #{Map.get(i.args, :path, "unknown")}" end,
      file_modify: fn i -> "Modify file: #{Map.get(i.args, :path, "unknown")}" end,
      file_delete: fn i -> "Delete file: #{Map.get(i.args, :path, "unknown")}" end,
      ticket_create: fn i -> "Create ticket: #{Map.get(i.args, :ticket_id, "unknown")}" end,
      ticket_complete: fn i -> "Complete ticket: #{Map.get(i.args, :ticket_id, "unknown")}" end,
      ticket_update: fn i -> "Update ticket: #{Map.get(i.args, :ticket_id, "unknown")}" end,
      quality_check: fn i -> "Quality check: #{Map.get(i.args, :check_type, "all")}" end,
      test_run: fn _ -> "Run tests" end,
      benchmark: fn i -> "Run benchmark: #{Map.get(i.args, :benchmark_name, "unknown")}" end,
      git_commit: fn i -> "Git commit: #{Map.get(i.args, :message, "no message")}" end,
      git_push: fn i -> "Git push to #{Map.get(i.args, :remote, "origin")}" end,
      record_decision: fn i -> "Record decision: #{Map.get(i.args, :decision, "unknown")}" end,
      squad_deploy: fn i -> "Deploy squad: #{Map.get(i.args, :squad_id, "unknown")}" end,
      squad_aggregate: fn i -> "Aggregate squad: #{Map.get(i.args, :squad_id, "unknown")}" end
    }
  end
end
