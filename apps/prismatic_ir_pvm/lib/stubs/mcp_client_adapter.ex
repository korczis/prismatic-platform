defmodule PrismaticIRPVM.MCPClientAdapter do
  @moduledoc """
  Production-grade MCP Client Adapter for IR/PVM Integration.

  This module bridges the IR/PVM pipeline with the MCP ecosystem, providing:
  - Blackboard storage operations (store/retrieve/query/delete)
  - MCP tool execution with intelligent routing
  - Cross-system coordination support
  - Telemetry and monitoring

  ## Architecture

  ```
  IR/PVM Pipeline
       |
       v
  MCPClientAdapter (this module)
       |
       +---> Prismatic.MCP.Blackboard (ETS-based shared state)
       |
       +---> Production MCP Client (when available)
       |
       +---> Stub responses (for testing/standalone)
  ```

  ## Usage Modes

  ### Production Mode
  When running in the full Prismatic platform context, this adapter routes
  to the production MCP client for tool execution.

  ### Standalone Mode
  When running IR/PVM standalone, provides intelligent stubs that simulate
  realistic MCP behavior for testing and development.

  ## Examples

      # Store investigation data
      {:ok, _} = MCPClientAdapter.store("case_123", %{target: "user@example.com"},
        frame: "investigations"
      )

      # Execute MCP tool
      {:ok, result} = MCPClientAdapter.call_tool("brave_search", %{query: "target info"})

      # Query blackboard
      {:ok, entries} = MCPClientAdapter.query("investigations", limit: 100)
  """

  require Logger

  alias Prismatic.MCP.Blackboard

  # ============================================================================
  # Blackboard Operations
  # ============================================================================

  @doc """
  Store a value in the blackboard.

  Maps to Blackboard.put/4 with backwards-compatible API.

  ## Options

  - `:frame` - Blackboard frame (default: "default")
  - `:metadata` - Additional metadata map
  - `:ttl` - Time-to-live in seconds (0 = no expiration)

  ## Examples

      {:ok, _} = MCPClientAdapter.store("key", %{data: "value"}, frame: "my_frame")
      {:ok, _} = MCPClientAdapter.store("key", "value", frame: "my_frame", metadata: %{})
  """
  @spec store(String.t(), term(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes store.

    iex> PrismaticIRPVM.MCPClientAdapter.store(arg_1, arg_1, arg_1)
    result

    iex> PrismaticIRPVM.MCPClientAdapter.store(arg_2, arg_2, arg_2)
    result

    iex> PrismaticIRPVM.MCPClientAdapter.store(arg_3, arg_3, arg_3)
    result
  """
  def store(key, value, opts \\ []) do
    frame = Keyword.get(opts, :frame, "default")
    metadata = Keyword.get(opts, :metadata, %{})
    ttl = Keyword.get(opts, :ttl, 0)

    blackboard_opts = [
      metadata: metadata,
      ttl: ttl
    ]

    emit_telemetry(:store, :start, %{frame: frame, key: key})

    result = Blackboard.put(frame, key, value, blackboard_opts)

    emit_telemetry(:store, :stop, %{frame: frame, key: key, success: match?({:ok, _}, result)})

    result
  end

  @doc """
  Retrieve a value from the blackboard.

  Maps to Blackboard.get/2 with backwards-compatible API.

  ## Examples

      {:ok, %{value: data}} = MCPClientAdapter.retrieve("key", frame: "my_frame")
      {:error, :not_found} = MCPClientAdapter.retrieve("nonexistent", frame: "my_frame")
  """
  @spec retrieve(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes retrieve.

    iex> PrismaticIRPVM.MCPClientAdapter.retrieve(arg_1, arg_1)
    result

    iex> PrismaticIRPVM.MCPClientAdapter.retrieve(arg_2, arg_2)
    result

    iex> PrismaticIRPVM.MCPClientAdapter.retrieve(arg_3, arg_3)
    result
  """
  def retrieve(key, opts \\ []) do
    frame = Keyword.get(opts, :frame, "default")

    emit_telemetry(:retrieve, :start, %{frame: frame, key: key})

    result = Blackboard.get(frame, key)

    emit_telemetry(:retrieve, :stop, %{frame: frame, key: key, success: match?({:ok, _}, result)})

    result
  end

  @doc """
  Query entries in a frame.

  Maps to Blackboard.query/2 with backwards-compatible API.

  ## Examples

      {:ok, entries} = MCPClientAdapter.query("my_frame", limit: 100)
      {:ok, entries} = MCPClientAdapter.query("my_frame", filter: fn e -> e.value.status == :active end)
  """
  @spec query(String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  @doc """
  Executes query.

    iex> PrismaticIRPVM.MCPClientAdapter.query(arg_1, arg_1)
    result

    iex> PrismaticIRPVM.MCPClientAdapter.query(arg_2, arg_2)
    result

    iex> PrismaticIRPVM.MCPClientAdapter.query(arg_3, arg_3)
    result
  """
  def query(frame, opts \\ []) do
    emit_telemetry(:query, :start, %{frame: frame})

    result = Blackboard.query(frame, opts)

    result_count = case result do
      {:ok, entries} -> length(entries)
      _ -> 0
    end

    emit_telemetry(:query, :stop, %{frame: frame, result_count: result_count})

    result
  end

  @doc """
  Delete a value from the blackboard.

  Maps to Blackboard.delete/2 with backwards-compatible API.
  """
  @spec delete(String.t(), keyword()) :: :ok | {:error, term()}
  @doc """
  Executes delete.

    iex> PrismaticIRPVM.MCPClientAdapter.delete(arg_1, arg_1)
    result

    iex> PrismaticIRPVM.MCPClientAdapter.delete(arg_2, arg_2)
    result

    iex> PrismaticIRPVM.MCPClientAdapter.delete(arg_3, arg_3)
    result
  """
  def delete(key, opts \\ []) do
    frame = Keyword.get(opts, :frame, "default")

    emit_telemetry(:delete, :start, %{frame: frame, key: key})

    result = Blackboard.delete(frame, key)

    emit_telemetry(:delete, :stop, %{frame: frame, key: key})

    result
  end

  @doc """
  Update a value in the blackboard atomically.
  """
  @spec update(String.t(), (term() -> term()), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes update.

    iex> PrismaticIRPVM.MCPClientAdapter.update(arg_1, ~D[2024-01-01], arg_1)
    result

    iex> PrismaticIRPVM.MCPClientAdapter.update(arg_2, ~D[2024-01-02], arg_2)
    result

    iex> PrismaticIRPVM.MCPClientAdapter.update(arg_3, ~D[2024-01-03], arg_3)
    result
  """
  def update(key, update_fn, opts \\ []) when is_function(update_fn, 1) do
    frame = Keyword.get(opts, :frame, "default")
    Blackboard.update(frame, key, update_fn)
  end

  @doc """
  Store multiple entries in batch.
  """
  @spec store_batch(list({String.t(), term()}), keyword()) :: :ok | {:error, term()}
  @doc """
  Executes store batch.

    iex> PrismaticIRPVM.MCPClientAdapter.store_batch(arg_1, arg_1)
    result

    iex> PrismaticIRPVM.MCPClientAdapter.store_batch(arg_2, arg_2)
    result

    iex> PrismaticIRPVM.MCPClientAdapter.store_batch(arg_3, arg_3)
    result
  """
  def store_batch(items, opts \\ []) when is_list(items) do
    frame = Keyword.get(opts, :frame, "default")
    Blackboard.put_batch(frame, items, opts)
  end

  # ============================================================================
  # MCP Tool Execution
  # ============================================================================

  @doc """
  Call a tool via MCP.

  Routes to production MCP client when available, otherwise provides
  intelligent stub responses for testing.

  ## Tool Categories

  ### OSINT Tools
  - `brave_search` - Web search via Brave
  - `haveibeenpwned` - Email breach lookup
  - `whois_lookup` - Domain WHOIS information

  ### Browser Automation
  - `mcp__puppeteer__execute_script` - Browser script execution
  - `mcp__puppeteer__screenshot` - Page screenshots

  ### API Integrations
  - `mcp__github__*` - GitHub operations
  - `mcp__slack__*` - Slack operations

  ### Storage/Memory
  - `mcp__memory__store` - Persistent memory storage
  - `mcp__memory__retrieve` - Memory retrieval

  ## Examples

      # OSINT tool
      {:ok, result} = MCPClientAdapter.call_tool("brave_search", %{query: "target info"})

      # Browser automation
      {:ok, result} = MCPClientAdapter.call_tool("mcp__puppeteer__screenshot", %{url: "..."})
  """
  @spec call_tool(String.t(), map()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes call tool.

    iex> PrismaticIRPVM.MCPClientAdapter.call_tool("name_1", %{})
    result

    iex> PrismaticIRPVM.MCPClientAdapter.call_tool("name_2", %{})
    result

    iex> PrismaticIRPVM.MCPClientAdapter.call_tool("name_3", %{})
    result
  """
  def call_tool(tool_name, params) do
    emit_telemetry(:call_tool, :start, %{tool: tool_name})

    # Try production MCP client first
    result = try_production_mcp(tool_name, params)

    case result do
      {:ok, _} = success ->
        emit_telemetry(:call_tool, :stop, %{tool: tool_name, success: true, source: :production})
        success

      {:error, :production_unavailable} ->
        # Fall back to intelligent stubs
        stub_result = execute_stub_tool(tool_name, params)
        emit_telemetry(:call_tool, :stop, %{tool: tool_name, success: match?({:ok, _}, stub_result), source: :stub})
        stub_result

      {:error, _} = error ->
        emit_telemetry(:call_tool, :stop, %{tool: tool_name, success: false})
        error
    end
  end

  @doc """
  Execute tool with timeout.
  """
  @spec call_tool_with_timeout(String.t(), map(), pos_integer()) ::
          {:ok, map()} | {:error, term()}
  def call_tool_with_timeout(tool_name, params, timeout) do
    task = Task.async(fn -> call_tool(tool_name, params) end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} -> result
      nil -> {:error, :timeout}
    end
  end

  @doc """
  List available MCP tools.
  """
  @spec list_available_tools() :: {:ok, list(map())} | {:error, term()}
  def list_available_tools do
    tools = [
      %{name: "brave_search", category: :osint, description: "Web search via Brave"},
      %{name: "haveibeenpwned", category: :osint, description: "Email breach lookup"},
      %{name: "whois_lookup", category: :osint, description: "Domain WHOIS information"},
      %{name: "mcp__puppeteer__execute_script", category: :browser, description: "Browser script execution"},
      %{name: "mcp__puppeteer__screenshot", category: :browser, description: "Page screenshots"},
      %{name: "mcp__github__authenticate", category: :api, description: "GitHub authentication"},
      %{name: "mcp__slack__authenticate", category: :api, description: "Slack authentication"},
      %{name: "mcp__memory__store", category: :memory, description: "Persistent memory storage"},
      %{name: "mcp__memory__retrieve", category: :memory, description: "Memory retrieval"},
      %{name: "blackboard.write_event", category: :blackboard, description: "Write to blackboard"},
      %{name: "blackboard.read_event", category: :blackboard, description: "Read from blackboard"},
      %{name: "blackboard.query", category: :blackboard, description: "Query blackboard"}
    ]

    {:ok, tools}
  end

  # ============================================================================
  # Private - Production MCP Integration
  # ============================================================================

  defp try_production_mcp(tool_name, params) do
    # Check if production MCP client is available
    if Code.ensure_loaded?(Prismatic.MCP.Client) and function_exported?(Prismatic.MCP.Client, :call_tool, 2) do
      try do
        case Prismatic.MCP.Client.call_tool(tool_name, params) do
          {:ok, result} -> {:ok, result}
          {:error, :no_instances} -> {:error, :production_unavailable}
          {:error, :not_found} -> {:error, :production_unavailable}
          {:error, :tool_not_found} -> {:error, :production_unavailable}
          {:error, reason} -> {:error, reason}
        end
      catch
        :exit, _ -> {:error, :production_unavailable}
        _, _ -> {:error, :production_unavailable}
      end
    else
      {:error, :production_unavailable}
    end
  end

  # ============================================================================
  # Private - Stub Tool Execution
  # ============================================================================

  # GITLAB-244: [ST-002][P1] Implement real MCP client adapter
  # See: https://gitlab.com/korczis/prismatic-platform/-/issues/244
  defp execute_stub_tool(tool_name, params) do
    Logger.debug("[MCPClientAdapter] Executing stub for tool: #{tool_name}")

    case categorize_tool(tool_name) do
      :authentication ->
        # Auth tools require real credentials
        {:error, :stub_not_configured}

      :osint ->
        execute_osint_stub(tool_name, params)

      :browser ->
        execute_browser_stub(tool_name, params)

      :memory ->
        execute_memory_stub(tool_name, params)

      :blackboard ->
        execute_blackboard_stub(tool_name, params)

      :unknown ->
        {:ok, %{tool: tool_name, result: "stub", params: params}}
    end
  end

  defp categorize_tool(tool_name) do
    cond do
      String.contains?(tool_name, "authenticate") -> :authentication
      tool_name in ["brave_search", "haveibeenpwned", "whois_lookup"] -> :osint
      String.starts_with?(tool_name, "mcp__puppeteer") -> :browser
      String.starts_with?(tool_name, "mcp__memory") -> :memory
      String.starts_with?(tool_name, "blackboard") -> :blackboard
      true -> :unknown
    end
  end

  defp execute_osint_stub(tool_name, params) do
    case tool_name do
      "brave_search" ->
        query = Map.get(params, :query, "")
        {:ok, %{
          tool: tool_name,
          results: [
            %{title: "Stub result 1 for: #{query}", url: "https://example.com/1"},
            %{title: "Stub result 2 for: #{query}", url: "https://example.com/2"}
          ],
          total_results: 2,
          stub: true
        }}

      "haveibeenpwned" ->
        email = Map.get(params, :email, "")
        {:ok, %{
          tool: tool_name,
          email: email,
          breaches: [],
          total_breaches: 0,
          stub: true
        }}

      "whois_lookup" ->
        domain = Map.get(params, :domain, "")
        {:ok, %{
          tool: tool_name,
          domain: domain,
          registrar: "Stub Registrar",
          created_date: "2020-01-01",
          expiry_date: "2025-01-01",
          stub: true
        }}

      _ ->
        {:ok, %{tool: tool_name, result: "osint_stub", params: params}}
    end
  end

  defp execute_browser_stub(tool_name, params) do
    case tool_name do
      "mcp__puppeteer__execute_script" ->
        {:ok, %{
          tool: tool_name,
          executed: true,
          result: nil,
          stub: true
        }}

      "mcp__puppeteer__screenshot" ->
        {:ok, %{
          tool: tool_name,
          screenshot_path: "/tmp/stub_screenshot.png",
          stub: true
        }}

      _ ->
        {:ok, %{tool: tool_name, result: "browser_stub", params: params}}
    end
  end

  defp execute_memory_stub(tool_name, params) do
    case tool_name do
      "mcp__memory__store" ->
        key = Map.get(params, :key, "unknown")
        {:ok, %{tool: tool_name, stored: true, key: key, stub: true}}

      "mcp__memory__retrieve" ->
        {:ok, %{tool: tool_name, value: nil, found: false, stub: true}}

      _ ->
        {:ok, %{tool: tool_name, result: "memory_stub", params: params}}
    end
  end

  defp execute_blackboard_stub(tool_name, params) do
    case tool_name do
      "blackboard.write_event" ->
        key = Map.get(params, :key, "unknown")
        frame = Map.get(params, :frame, "default")
        value = Map.get(params, :value, %{})

        case store(key, value, frame: frame) do
          {:ok, _} -> {:ok, %{stored: true, key: key, frame: frame}}
          error -> error
        end

      "blackboard.read_event" ->
        key = Map.get(params, :key, "unknown")
        frame = Map.get(params, :frame, "default")

        case retrieve(key, frame: frame) do
          {:ok, entry} -> {:ok, entry.value}
          error -> error
        end

      "blackboard.query" ->
        frame = Map.get(params, :frame, "default")
        query(frame, [])

      _ ->
        {:ok, %{tool: tool_name, result: "blackboard_stub", params: params}}
    end
  end

  # ============================================================================
  # Private - Telemetry
  # ============================================================================

  defp emit_telemetry(operation, stage, metadata) do
    :telemetry.execute(
      [:prismatic_ir_pvm, :mcp_client_adapter, operation, stage],
      %{system_time: System.system_time()},
      metadata
    )
  rescue
    _ -> :ok
  end
end
