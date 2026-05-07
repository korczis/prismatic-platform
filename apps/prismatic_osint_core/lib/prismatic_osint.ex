defmodule PrismaticOSINT do
  @moduledoc """
  Public facade for OSINT tool system with automatic REST API exposure.

  This module provides the main public interface for the Prismatic OSINT
  ecosystem. All functions with @spec and @doc are automatically discovered
  by PrismaticAPI Scanner and exposed as REST endpoints.

  ## Features

  - **Tool Discovery**: List and search available OSINT tools
  - **Tool Execution**: Execute tools with streaming progress
  - **Run History**: Access execution history and results
  - **Statistics**: Tool usage and performance metrics

  ## REST API Auto-Discovery

  PrismaticAPI automatically scans this module and creates REST endpoints:

  - `GET /api/v1/osint/list_tools` - List all tools
  - `GET /api/v1/osint/get_tool/:slug` - Get tool details
  - `POST /api/v1/osint/execute_tool` - Execute tool
  - `GET /api/v1/osint/get_run/:id` - Get run details
  - `GET /api/v1/osint/search_tools/:query` - Search tools

  ## Usage Examples

      # List all tools
      {:ok, tools} = PrismaticOSINT.list_tools()

      # Execute a tool
      {:ok, run} = PrismaticOSINT.execute_tool("czech-ares", "Navigara", %{})

      # Get execution results
      {:ok, run_details} = PrismaticOSINT.get_run(run.id)
  """

  alias PrismaticOsintCore.ToolExecutor
  alias PrismaticOsintCore.ToolRegistry
  alias PrismaticOsintCore.ToolRunStore

  @doc """
  List all registered OSINT tools with optional filtering.

  ## Parameters

  - `filters` - Optional filters map with keys:
    - `:category` - Filter by category (atom)
    - `:search` - Search query string
    - `:requires_auth` - Filter by authentication requirement (boolean)
    - `:tag` - Filter by tag (string)

  ## Returns

  `{:ok, tools}` where tools is list of `{module, config}` tuples.
  """
  @spec list_tools(map()) :: {:ok, list()}
  def list_tools(filters \\ %{}) do
    ToolRegistry.list_tools(filters)
  end

  @doc """
  Get details for a specific OSINT tool by slug.

  ## Parameters

  - `tool_slug` - The unique identifier for the tool (e.g., "czech-ares")

  ## Returns

  `{:ok, {module, config}}` on success, `{:error, :not_found}` if tool doesn't exist.
  """
  @spec get_tool(String.t() | nil) :: {:ok, {module(), map()}} | {:error, :not_found}
  def get_tool(nil), do: {:error, :not_found}

  def get_tool(tool_slug) when is_binary(tool_slug) do
    ToolRegistry.get_tool(tool_slug)
  end

  @doc """
  Execute an OSINT tool with given parameters.

  ## Parameters

  - `tool_slug` - The tool identifier (e.g., "czech-ares")
  - `query` - The search query or input value
  - `params` - Additional parameters map (default: %{})
  - `opts` - Execution options including `:user_id` (default: [])

  ## Returns

  `{:ok, run}` with run details including ID for tracking progress.
  Subscribe to `"osint:run:{run_id}"` PubSub topic for real-time updates.
  """
  @spec execute_tool(String.t(), String.t(), map() | nil, keyword()) ::
          {:ok, map()} | {:error, term()}
  def execute_tool(tool_slug, query, params \\ %{}, opts \\ [])
      when is_binary(tool_slug) and is_binary(query) do
    params = if is_map(params), do: params, else: %{}
    ToolExecutor.execute(tool_slug, query, params, opts)
  end

  @doc """
  Execute an OSINT tool synchronously (blocks until completion).

  ## Parameters

  - `tool_slug` - The tool identifier
  - `query` - The search query
  - `params` - Additional parameters (default: %{})
  - `opts` - Execution options (default: [])

  ## Returns

  `{:ok, run}` with complete results, or `{:error, reason}` on failure.
  """
  @spec execute_tool_sync(String.t(), String.t(), map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def execute_tool_sync(tool_slug, query, params \\ %{}, opts \\ [])
      when is_binary(tool_slug) and is_binary(query) do
    ToolExecutor.execute_sync(tool_slug, query, params, opts)
  end

  @doc """
  Get execution run details by ID.

  ## Parameters

  - `run_id` - The unique run identifier (UUID)

  ## Returns

  `{:ok, run}` with full run details, or `{:error, :not_found}` if run doesn't exist.
  """
  @spec get_run(String.t() | nil) :: {:ok, map()} | {:error, :not_found}
  def get_run(nil), do: {:error, :not_found}

  def get_run(run_id) when is_binary(run_id) do
    ToolRunStore.get_run(run_id)
  end

  @doc """
  List recent runs with optional filters.

  ## Parameters

  - `opts` - Optional keyword list with filters:
    - `:tool_slug` - Filter by tool slug
    - `:user_id` - Filter by user ID
    - `:status` - Filter by run status
    - `:limit` - Maximum number of results (default: 100)

  ## Returns

  `{:ok, runs}` with list of recent runs, most recent first.
  """
  @spec list_runs(keyword()) :: {:ok, list()}
  def list_runs(opts \\ []) when is_list(opts) do
    ToolRunStore.list_runs(opts)
  end

  @doc """
  Get run history for a specific tool and user.

  ## Parameters

  - `tool_slug` - The tool identifier
  - `user_id` - The user identifier
  - `opts` - Optional keyword list with:
    - `:limit` - Maximum number of results (default: 20)

  ## Returns

  `{:ok, runs}` with list of runs for the tool/user combination.
  """
  @spec get_tool_history(String.t(), String.t(), keyword()) :: {:ok, list()}
  def get_tool_history(tool_slug, user_id, opts \\ [])
      when is_binary(tool_slug) and is_binary(user_id) do
    ToolRunStore.get_history(tool_slug, user_id, opts)
  end

  @doc """
  Search OSINT tools by query string.

  ## Parameters

  - `query` - Search query matching tool names, descriptions, tags, or categories

  ## Returns

  `{:ok, matching_tools}` with list of tools matching the search query.
  """
  @spec search_tools(String.t()) :: {:ok, list()}
  def search_tools(query) when is_binary(query) do
    ToolRegistry.search_tools(query)
  end

  @doc """
  Filter tools by multiple criteria with pagination.

  ## Parameters

  - `filters` - Map with filter criteria:
    - `:category` - Category atom (e.g., `:czech`, `:global`)
    - `:search` - Search query string
    - `:requires_auth` - Boolean for auth requirement
    - `:tag` - Tag string to match
  - `pagination_opts` - Map with:
    - `:page` - Page number (starts from 1)
    - `:per_page` - Items per page

  ## Returns

  `{:ok, %{tools: [...], pagination: %{...}}}` with filtered tools and pagination metadata.
  """
  @spec filter_tools(map(), map()) :: {:ok, map()}
  def filter_tools(filters, pagination_opts \\ %{}) when is_map(filters) do
    ToolRegistry.filter_tools(filters, pagination_opts)
  end

  @doc """
  Get comprehensive OSINT tool statistics.

  ## Returns

  `{:ok, stats}` with statistics including:
  - Total tool count
  - Category distribution
  - Authentication requirements breakdown
  - API style distribution
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    ToolRegistry.get_statistics()
  end

  @doc """
  Get all available tool categories.

  ## Returns

  `{:ok, categories}` with sorted list of category atoms.
  """
  @spec get_categories() :: {:ok, list()}
  def get_categories do
    ToolRegistry.get_categories()
  end

  @doc """
  List persistent runs from PostgreSQL for a specific tool and user.

  ## Parameters

  - `tool_slug` - Tool identifier
  - `user_id` - User identifier (optional, nil for all users)
  - `limit` - Maximum results (default: 20)

  ## Returns

  `{:ok, runs}` with persistent run records from database.
  """
  @spec list_persistent_runs(String.t(), String.t() | nil, pos_integer()) :: {:ok, list()}
  def list_persistent_runs(tool_slug, user_id \\ nil, limit \\ 20)
      when is_binary(tool_slug) and is_integer(limit) do
    ToolRunStore.list_persistent_runs(tool_slug, user_id, limit)
  end
end
