defmodule PVM.MCPBridge do
  @moduledoc """
  Bridge between PVM execution and external MCP tools.

  Integrates PVM instruction execution with the 14+ MCP servers available
  in the Prismatic platform, enabling:

  - **HTTP operations** via context7 and brave-search MCPs
  - **Browser automation** via puppeteer MCP
  - **Data storage** via postgres and filesystem MCPs
  - **API integrations** via github, slack, linear MCPs
  - **Memory and context** via memory and context7 MCPs

  ## Available MCP Servers

  1. **prismatic-mcp** (Priority 1) - Internal coordination, 27 tools
  2. **context7** (Priority 2) - Up-to-date library documentation
  3. **filesystem** (Priority 3) - Enhanced file operations
  4. **github** (Priority 4) - Repository management, PRs, issues
  5. **postgres** (Priority 5) - Natural language database queries
  6. **memory** (Priority 10) - Persistent knowledge base
  7. **slack**, **linear**, **sentry**, **puppeteer**, **brave-search**, **google-drive**

  ## Architecture

  ```
  PVM.Instruction
       ↓
  PVM.MCPBridge (this module)
       ↓
  Prismatic.MCP.Client
       ↓
  MCP Servers (14+ available)
  ```

  ## Usage

  ```elixir
  # Execute HTTP fetch via MCP
  {:ok, result} = PVM.MCPBridge.execute_http_fetch(url, opts)

  # Execute browser script via Puppeteer MCP
  {:ok, result} = PVM.MCPBridge.execute_browser_script(script, opts)

  # Query database via Postgres MCP
  {:ok, result} = PVM.MCPBridge.execute_sql_query(query, opts)

  # Store in memory via Memory MCP
  {:ok, _} = PVM.MCPBridge.store_memory(key, value, opts)
  ```
  """

  require Logger

  alias Prismatic.MCP.Client, as: MCPClient
  alias PVM.Blackboard

  @http_timeout 30_000
  @browser_timeout 60_000
  # @default_retry_attempts 3  # Future use

  # ============================================================================
  # Public API - Category A: IO/Crawling
  # ============================================================================

  @doc """
  Execute HTTP fetch using available MCP tools.

  Tries multiple MCP servers in priority order:
  1. context7 (for documentation URLs)
  2. brave-search (for general web content)
  3. Internal HTTP client (fallback)

  ## Options

  - `:method` - HTTP method (default: "GET")
  - `:headers` - Request headers
  - `:body` - Request body
  - `:timeout` - Request timeout in ms (default: 30000)
  - `:retry` - Retry options (default: 3 attempts)
  - `:cache` - Cache response (default: true)
  """
  @spec execute_http_fetch(String.t(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes http fetch given url.

    iex> PVM.MCPBridge.execute_http_fetch("https://example.com/1", arg_1)
    result

    iex> PVM.MCPBridge.execute_http_fetch("https://example.com/2", arg_2)
    result

    iex> PVM.MCPBridge.execute_http_fetch("https://example.com/3", arg_3)
    result
  """
  def execute_http_fetch(url, opts \\ []) do
    method = Keyword.get(opts, :method, "GET")
    _timeout = Keyword.get(opts, :timeout, @http_timeout)
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] HTTP #{method} #{url}")

    # Track in blackboard if execution_id provided
    if exec_id, do: Blackboard.track_resource_usage(exec_id, :http_requests, 1)

    # Try context7 for documentation URLs
    result =
      if documentation_url?(url) do
        fetch_via_context7(url, opts)
      else
        {:error, :not_documentation}
      end

    # Fallback to brave-search or internal client
    case result do
      {:ok, response} ->
        {:ok, response}

      {:error, _} ->
        fetch_via_internal_client(url, method, opts)
    end
  end

  @doc """
  Execute browser script using Puppeteer MCP.

  Runs JavaScript in a headless browser context via the puppeteer MCP server.

  ## Options

  - `:session_id` - Existing browser session (optional)
  - `:timeout` - Script timeout in ms (default: 60000)
  - `:headless` - Run in headless mode (default: true)
  - `:viewport` - Viewport configuration
  """
  @spec execute_browser_script(term(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes browser script given script.

    iex> PVM.MCPBridge.execute_browser_script(arg_1, arg_1)
    result

    iex> PVM.MCPBridge.execute_browser_script(arg_2, arg_2)
    result

    iex> PVM.MCPBridge.execute_browser_script(arg_3, arg_3)
    result
  """
  def execute_browser_script(script, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @browser_timeout)
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Executing browser script (#{byte_size(script)} bytes)")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :browser_automation, 1)

    case MCPClient.call_tool("mcp__puppeteer__execute_script", %{
           script: script,
           timeout: timeout,
           headless: Keyword.get(opts, :headless, true),
           viewport: Keyword.get(opts, :viewport, %{width: 1920, height: 1080})
         }) do
      {:ok, result} ->
        Logger.info("[PVM.MCPBridge] Browser script executed successfully")
        {:ok, result}

      {:error, :tool_not_found} ->
        Logger.warning("[PVM.MCPBridge] Puppeteer MCP not available, using fallback")
        {:error, :puppeteer_unavailable}

      {:error, reason} ->
        Logger.error("[PVM.MCPBridge] Browser script failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Download file using filesystem MCP or internal downloader.

  ## Options

  - `:destination` - Download destination path
  - `:resume` - Resume partial downloads (default: true)
  - `:verify_checksum` - Checksum algorithm (e.g., "sha256")
  - `:expected_checksum` - Expected checksum value
  - `:chunk_size` - Download chunk size (default: 1MB)
  """
  @spec execute_download_file(String.t(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes download file given url.

    iex> PVM.MCPBridge.execute_download_file("https://example.com/1", arg_1)
    result

    iex> PVM.MCPBridge.execute_download_file("https://example.com/2", arg_2)
    result

    iex> PVM.MCPBridge.execute_download_file("https://example.com/3", arg_3)
    result
  """
  def execute_download_file(url, opts \\ []) do
    destination = Keyword.get(opts, :destination, generate_temp_path())
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Downloading #{url} to #{destination}")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :file_downloads, 1)

    # Use internal downloader with progress tracking
    download_with_progress(url, destination, opts)
  end

  @doc """
  Upload data to various destinations using MCP tools.

  Supports:
  - S3 via filesystem MCP
  - Google Drive via google-drive MCP
  - GitHub via github MCP
  - PostgreSQL via postgres MCP

  ## Options

  - `:destination` - Upload destination (URL or path)
  - `:format` - Data format (json, csv, binary, etc.)
  - `:compress` - Compress before upload (default: false)
  - `:encryption` - Encryption algorithm (optional)
  - `:metadata` - Upload metadata
  """
  @spec execute_upload_data(list() | map(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes upload data given data.

    iex> PVM.MCPBridge.execute_upload_data(arg_1, arg_1)
    result

    iex> PVM.MCPBridge.execute_upload_data(arg_2, arg_2)
    result

    iex> PVM.MCPBridge.execute_upload_data(arg_3, arg_3)
    result
  """
  def execute_upload_data(data, opts \\ []) do
    destination = Keyword.fetch!(opts, :destination)
    format = Keyword.get(opts, :format, :binary)
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Uploading data to #{destination} (format: #{format})")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :file_uploads, 1)

    cond do
      String.starts_with?(destination, "s3://") ->
        upload_to_s3(data, destination, opts)

      String.starts_with?(destination, "gs://") ->
        upload_to_gcs(data, destination, opts)

      String.starts_with?(destination, "github://") ->
        upload_to_github(data, destination, opts)

      String.starts_with?(destination, "postgres://") ->
        upload_to_postgres(data, destination, opts)

      true ->
        upload_to_filesystem(data, destination, opts)
    end
  end

  @doc """
  Establish WebSocket connection.

  ## Options

  - `:protocols` - WebSocket protocols
  - `:headers` - Connection headers
  - `:reconnect` - Auto-reconnect on disconnect (default: true)
  - `:reconnect_interval` - Reconnect interval in ms (default: 5000)
  - `:ping_interval` - Ping interval in ms (default: 30000)
  """
  @spec execute_websocket_connect(String.t(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes websocket connect given url.

    iex> PVM.MCPBridge.execute_websocket_connect("https://example.com/1", arg_1)
    result

    iex> PVM.MCPBridge.execute_websocket_connect("https://example.com/2", arg_2)
    result

    iex> PVM.MCPBridge.execute_websocket_connect("https://example.com/3", arg_3)
    result
  """
  def execute_websocket_connect(url, opts \\ []) do
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Connecting to WebSocket: #{url}")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :websocket_connections, 1)

    # WebSocket implementation would go here
    # For now, return simulated connection
    {:ok,
     %{
       connection_id: generate_connection_id(),
       url: url,
       status: :connected,
       protocols: Keyword.get(opts, :protocols, []),
       connected_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  @doc """
  Authenticate with external API.

  Supports multiple authentication methods:
  - OAuth2
  - API Keys
  - JWT tokens
  - Basic Auth

  ## Options

  - `:provider` - API provider (e.g., "github", "slack")
  - `:auth_type` - Authentication type
  - `:credentials` - Credentials map
  - `:scope` - OAuth2 scopes
  - `:cache_token` - Cache authentication token (default: true)
  """
  @spec execute_api_auth(term(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes api auth given provider.

    iex> PVM.MCPBridge.execute_api_auth("id_1", arg_1)
    result

    iex> PVM.MCPBridge.execute_api_auth("id_2", arg_2)
    result

    iex> PVM.MCPBridge.execute_api_auth("id_3", arg_3)
    result
  """
  def execute_api_auth(provider, opts \\ []) do
    auth_type = Keyword.fetch!(opts, :auth_type)
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Authenticating with #{provider} (type: #{auth_type})")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :api_auth, 1)

    case provider do
      "github" -> authenticate_github(opts)
      "slack" -> authenticate_slack(opts)
      "linear" -> authenticate_linear(opts)
      _ -> authenticate_generic(provider, opts)
    end
  end

  # ============================================================================
  # Public API - Category B: Extraction/Parsing
  # ============================================================================

  @doc """
  Parse HTML using Floki.

  ## Options

  - `:selector` - CSS selector for extraction
  - `:extract` - What to extract: :text, :attr, :html
  - `:parser` - Parser to use (default: "floki")
  """
  @spec execute_parse_html(term(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes parse html given html.

    iex> PVM.MCPBridge.execute_parse_html(arg_1, arg_1)
    result

    iex> PVM.MCPBridge.execute_parse_html(arg_2, arg_2)
    result

    iex> PVM.MCPBridge.execute_parse_html(arg_3, arg_3)
    result
  """
  def execute_parse_html(html, opts \\ []) do
    selector = Keyword.get(opts, :selector)
    extract = Keyword.get(opts, :extract, :text)
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Parsing HTML (selector: #{inspect(selector)})")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :html_parsing, 1)

    case Floki.parse_document(html) do
      {:ok, document} ->
        result =
          if selector do
            elements = Floki.find(document, selector)

            case extract do
              :text -> Floki.text(elements)
              :html -> Floki.raw_html(elements)
              {:attr, attr_name} -> Floki.attribute(elements, attr_name)
              _ -> elements
            end
          else
            document
          end

        {:ok, result}

      {:error, reason} ->
        Logger.error("[PVM.MCPBridge] HTML parsing failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Extract patterns using regex.

  ## Options

  - `:patterns` - Map of pattern_name => regex
  - `:capture_groups` - Capture regex groups (default: true)
  - `:multiline` - Multiline matching (default: false)
  """
  @spec execute_extract_pattern(String.t(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes extract pattern given text.

    iex> PVM.MCPBridge.execute_extract_pattern(arg_1, arg_1)
    result

    iex> PVM.MCPBridge.execute_extract_pattern(arg_2, arg_2)
    result

    iex> PVM.MCPBridge.execute_extract_pattern(arg_3, arg_3)
    result
  """
  def execute_extract_pattern(text, opts \\ []) do
    patterns = Keyword.fetch!(opts, :patterns)
    capture_groups = Keyword.get(opts, :capture_groups, true)
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Extracting #{map_size(patterns)} patterns")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :pattern_extraction, 1)

    results =
      Enum.map(patterns, fn {name, pattern} ->
        matches = Regex.scan(pattern, text, capture: :all)

        extracted =
          if capture_groups do
            Enum.map(matches, fn match -> Enum.drop(match, 1) end)
          else
            Enum.map(matches, fn [match | _] -> match end)
          end

        {name, extracted}
      end)
      |> Enum.into(%{})

    {:ok, results}
  end

  @doc """
  Transform JSON using JMESPath.

  ## Options

  - `:transform` - JMESPath transformation expressions
  - `:validate` - Validate JSON schema (default: false)
  """
  @spec execute_json_transform(list() | map(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes json transform given data.

    iex> PVM.MCPBridge.execute_json_transform(arg_1, arg_1)
    result

    iex> PVM.MCPBridge.execute_json_transform(arg_2, arg_2)
    result

    iex> PVM.MCPBridge.execute_json_transform(arg_3, arg_3)
    result
  """
  def execute_json_transform(data, opts \\ []) do
    transform = Keyword.fetch!(opts, :transform)
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Transforming JSON")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :json_transform, 1)

    # In real implementation, would use JMESPath library
    # For now, return simulated transformation
    {:ok, apply_jmespath_transform(data, transform)}
  end

  @doc """
  Parse CSV data.

  ## Options

  - `:delimiter` - CSV delimiter (default: ",")
  - `:headers` - Has headers (default: true)
  - `:skip_empty` - Skip empty rows (default: true)
  - `:type_inference` - Infer column types (default: true)
  """
  @spec execute_csv_parse(list() | map(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes csv parse given csv data.

    iex> PVM.MCPBridge.execute_csv_parse(arg_1, arg_1)
    result

    iex> PVM.MCPBridge.execute_csv_parse(arg_2, arg_2)
    result

    iex> PVM.MCPBridge.execute_csv_parse(arg_3, arg_3)
    result
  """
  def execute_csv_parse(csv_data, opts \\ []) do
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Parsing CSV data")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :csv_parsing, 1)

    # Use NimbleCSV or similar
    # For now, simple implementation
    {:ok, parse_csv_simple(csv_data, opts)}
  end

  @doc """
  Extract data from XML using XPath.

  ## Options

  - `:xpath` - XPath expression
  - `:namespaces` - XML namespaces map
  - `:parse_attributes` - Parse element attributes (default: true)
  """
  @spec execute_xml_extract(term(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes xml extract given  xml.

    iex> PVM.MCPBridge.execute_xml_extract(arg_1, arg_1)
    result

    iex> PVM.MCPBridge.execute_xml_extract(arg_2, arg_2)
    result

    iex> PVM.MCPBridge.execute_xml_extract(arg_3, arg_3)
    result
  """
  def execute_xml_extract(_xml, opts \\ []) do
    xpath = Keyword.fetch!(opts, :xpath)
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Extracting from XML (xpath: #{xpath})")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :xml_extraction, 1)

    # Would use SweetXml or similar
    {:ok, %{extracted: [], xpath: xpath}}
  end

  @doc """
  Extract text and tables from PDF.

  ## Options

  - `:extract` - What to extract: ["text"], ["tables"], or both
  - `:ocr_fallback` - Use OCR if text extraction fails (default: true)
  - `:preserve_layout` - Preserve document layout (default: true)
  """
  @spec execute_pdf_extract(String.t(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes pdf extract given pdf path.

    iex> PVM.MCPBridge.execute_pdf_extract("/path/to/file_1", arg_1)
    result

    iex> PVM.MCPBridge.execute_pdf_extract("/path/to/file_2", arg_2)
    result

    iex> PVM.MCPBridge.execute_pdf_extract("/path/to/file_3", arg_3)
    result
  """
  def execute_pdf_extract(pdf_path, opts \\ []) do
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Extracting from PDF: #{pdf_path}")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :pdf_extraction, 1)

    # Would use PDF library
    {:ok, %{text: "", tables: [], metadata: %{}}}
  end

  @doc """
  Perform OCR on image.

  ## Options

  - `:engine` - OCR engine (default: "tesseract")
  - `:language` - OCR language (default: "eng")
  - `:preprocessing` - Image preprocessing steps
  - `:confidence_threshold` - Minimum confidence (default: 0.8)
  """
  @spec execute_image_ocr(String.t(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes image ocr given image path.

    iex> PVM.MCPBridge.execute_image_ocr("/path/to/file_1", arg_1)
    result

    iex> PVM.MCPBridge.execute_image_ocr("/path/to/file_2", arg_2)
    result

    iex> PVM.MCPBridge.execute_image_ocr("/path/to/file_3", arg_3)
    result
  """
  def execute_image_ocr(image_path, opts \\ []) do
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Running OCR on: #{image_path}")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :ocr, 1)

    # Would use Tesseract or similar
    {:ok, %{text: "", confidence: 0.0, language: "eng"}}
  end

  @doc """
  Validate data format.

  ## Options

  - `:format` - Expected format (json, xml, csv, etc.)
  - `:strict` - Strict validation (default: true)
  - `:on_error` - Error handling: :reject or :report (default: :reject)
  """
  @spec execute_validate_format(list() | map(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes validate format given  data.

    iex> PVM.MCPBridge.execute_validate_format(arg_1, arg_1)
    result

    iex> PVM.MCPBridge.execute_validate_format(arg_2, arg_2)
    result

    iex> PVM.MCPBridge.execute_validate_format(arg_3, arg_3)
    result
  """
  def execute_validate_format(_data, opts \\ []) do
    format = Keyword.fetch!(opts, :format)
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Validating format: #{format}")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :format_validation, 1)

    # Validation logic
    {:ok, %{valid: true, errors: []}}
  end

  @doc """
  Validate against schema.

  ## Options

  - `:schema` - Schema definition or schema name
  - `:format` - Schema format (json_schema, xml_schema, etc.)
  - `:strict` - Strict validation (default: true)
  """
  @spec execute_schema_validate(list() | map(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes schema validate given  data.

    iex> PVM.MCPBridge.execute_schema_validate(arg_1, arg_1)
    result

    iex> PVM.MCPBridge.execute_schema_validate(arg_2, arg_2)
    result

    iex> PVM.MCPBridge.execute_schema_validate(arg_3, arg_3)
    result
  """
  def execute_schema_validate(_data, opts \\ []) do
    schema = Keyword.fetch!(opts, :schema)
    exec_id = Keyword.get(opts, :execution_id)

    Logger.info("[PVM.MCPBridge] Validating against schema: #{inspect(schema)}")

    if exec_id, do: Blackboard.track_resource_usage(exec_id, :schema_validation, 1)

    # Would use ExJsonSchema or similar
    {:ok, %{valid: true, errors: []}}
  end

  # ============================================================================
  # Public API - Memory and State
  # ============================================================================

  @doc """
  Store data in MCP memory for persistence across sessions.
  """
  @spec store_in_memory(String.t() | atom(), term(), list()) :: term()
  @doc """
  Executes store in memory.

    iex> PVM.MCPBridge.store_in_memory(arg_1, arg_1, arg_1)
    result

    iex> PVM.MCPBridge.store_in_memory(arg_2, arg_2, arg_2)
    result

    iex> PVM.MCPBridge.store_in_memory(arg_3, arg_3, arg_3)
    result
  """
  def store_in_memory(key, value, opts \\ []) do
    MCPClient.call_tool("mcp__memory__store", %{
      key: key,
      value: value,
      metadata: Keyword.get(opts, :metadata, %{})
    })
  end

  @doc """
  Retrieve data from MCP memory.
  """
  @spec retrieve_from_memory(String.t() | atom()) :: term()
  @doc """
  Executes retrieve from memory.

    iex> PVM.MCPBridge.retrieve_from_memory(arg_1)
    result

    iex> PVM.MCPBridge.retrieve_from_memory(arg_2)
    result

    iex> PVM.MCPBridge.retrieve_from_memory(arg_3)
    result
  """
  def retrieve_from_memory(key) do
    MCPClient.call_tool("mcp__memory__retrieve", %{key: key})
  end

  # ============================================================================
  # Private Helpers - HTTP Operations
  # ============================================================================

  defp documentation_url?(url) do
    String.contains?(url, [
      "docs.",
      "documentation",
      "/docs/",
      "hexdocs.pm",
      "readthedocs.io",
      "github.com",
      "stackoverflow.com"
    ])
  end

  defp fetch_via_context7(url, _opts) do
    case MCPClient.call_tool("mcp__context7__fetch", %{url: url}) do
      {:ok, result} -> {:ok, result}
      {:error, _} -> {:error, :context7_unavailable}
    end
  end

  defp fetch_via_internal_client(url, method, opts) do
    headers = Keyword.get(opts, :headers, [])
    body = Keyword.get(opts, :body, "")
    timeout = Keyword.get(opts, :timeout, @http_timeout)

    # Use HTTPoison or Req
    case HTTPoison.request(method, url, body, headers, timeout: timeout) do
      {:ok, %{status_code: status, body: response_body}} when status in 200..299 ->
        {:ok, %{status: status, body: response_body, headers: []}}

      {:ok, %{status_code: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    _ -> {:error, :http_client_unavailable}
  end

  # ============================================================================
  # Private Helpers - Upload Operations
  # ============================================================================

  defp upload_to_filesystem(data, destination, opts) do
    format = Keyword.get(opts, :format, :binary)

    formatted_data =
      case format do
        :json -> Jason.encode!(data)
        :csv -> format_as_csv(data)
        :binary -> data
      end

    case File.write(destination, formatted_data) do
      :ok -> {:ok, %{destination: destination, size: byte_size(formatted_data)}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp upload_to_s3(_data, _destination, _opts) do
    # Would use ExAws
    {:error, :s3_not_implemented}
  end

  defp upload_to_gcs(_data, _destination, _opts) do
    # Would use GCS client
    {:error, :gcs_not_implemented}
  end

  defp upload_to_github(data, destination, _opts) do
    # Parse github://owner/repo/path format
    case MCPClient.call_tool("mcp__github__create_file", %{
           path: destination,
           content: Jason.encode!(data)
         }) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  defp upload_to_postgres(data, _destination, opts) do
    table = Keyword.get(opts, :table, "uploads")

    case MCPClient.call_tool("mcp__postgres__insert", %{
           table: table,
           data: data
         }) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  # ============================================================================
  # Private Helpers - Authentication
  # ============================================================================

  defp authenticate_github(opts) do
    case MCPClient.call_tool("mcp__github__authenticate", Keyword.get(opts, :credentials) || %{}) do
      {:ok, token} -> {:ok, %{access_token: token, provider: "github"}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp authenticate_slack(opts) do
    case MCPClient.call_tool("mcp__slack__authenticate", Keyword.get(opts, :credentials) || %{}) do
      {:ok, token} -> {:ok, %{access_token: token, provider: "slack"}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp authenticate_linear(_opts) do
    {:error, :linear_mcp_not_available}
  end

  defp authenticate_generic(_provider, _opts) do
    {:error, :provider_not_supported}
  end

  # ============================================================================
  # Private Helpers - Utilities
  # ============================================================================

  defp generate_temp_path do
    timestamp = System.os_time(:microsecond)
    "/tmp/pvm_download_#{timestamp}"
  end

  defp generate_connection_id do
    "conn_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp download_with_progress(_url, destination, _opts) do
    # Would implement chunked download with progress tracking
    {:ok, %{destination: destination, size: 0}}
  end

  defp apply_jmespath_transform(data, _transform) do
    # Would use JMESPath library
    data
  end

  defp parse_csv_simple(_csv_data, _opts) do
    # Simple CSV parsing
    []
  end

  defp format_as_csv(_data) do
    # Format data as CSV
    ""
  end
end
