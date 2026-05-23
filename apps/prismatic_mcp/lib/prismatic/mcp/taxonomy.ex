defmodule Prismatic.MCP.Taxonomy do
  @moduledoc """
  MCP Tool Taxonomy - systematic organization of AI capabilities.

  Seven categories: observe, search, memory, act, verify, operate, reason
  Foundation 17 tools mapped to categories for backward compatibility.

  ## Categories

  1. **observe** - Data gathering, inspection, monitoring
     - Platform introspection (health, status, metrics)
     - Runtime monitoring (processes, logs, telemetry)
     - System observation without mutation

  2. **search** - Discovery, querying, pattern matching
     - Code search (AST-aware, semantic)
     - Documentation search (full-text, indexed)
     - Pattern discovery across codebase

  3. **memory** - State management, persistence, context
     - Session context management
     - Blackboard operations
     - Caching and state persistence

  4. **act** - Execution, modification, deployment
     - File operations (write, edit)
     - Code execution (compile, test)
     - Deployment orchestration

  5. **verify** - Validation, testing, quality assurance
     - Code quality checks (credo, lint)
     - Testing and coverage validation
     - Security and compliance scanning

  6. **operate** - Coordination, orchestration, management
     - Agent coordination and routing
     - Workflow orchestration
     - Service management

  7. **reason** - Analysis, inference, decision making
     - Code analysis and explanation
     - Dependency analysis
     - Performance optimization suggestions

  ## Foundation 17 Mapping

  All existing Foundation tools are mapped to appropriate categories
  for backward compatibility while enabling new taxonomic organization.
  """

  # unused: alias Prismatic.MCP.ToolSpec

  @categories %{
    observe: %{
      description: "Data gathering, inspection, monitoring",
      auth_scope: "mcp:observe",
      foundation_tools: [
        # Platform identity and capabilities
        "platform.describe",
        # Runtime health monitoring
        "runtime.health",
        # Session state observation
        "session_context.get"
      ],
      characteristics: %{
        read_only: true,
        mutating: false,
        dangerous: false,
        typical_timeout: 5_000
      }
    },
    search: %{
      description: "Discovery, querying, pattern matching",
      auth_scope: "mcp:search",
      foundation_tools: [
        # File pattern search
        "search.glob",
        # Text content search
        "search.grep",
        # Agent discovery and capabilities
        "agent.discover"
      ],
      characteristics: %{
        read_only: true,
        mutating: false,
        dangerous: false,
        typical_timeout: 10_000
      }
    },
    memory: %{
      description: "State management, persistence, context",
      auth_scope: "mcp:memory",
      foundation_tools: [
        # Shared memory reads
        "blackboard.read",
        # Shared memory writes
        "blackboard.write"
      ],
      characteristics: %{
        # Can have write operations
        read_only: false,
        # Blackboard writes are mutations
        mutating: true,
        dangerous: false,
        typical_timeout: 5_000
      }
    },
    act: %{
      description: "Execution, modification, deployment",
      auth_scope: "mcp:exec",
      foundation_tools: [
        # File creation/modification
        "file.write",
        # File content editing
        "file.edit",
        # Code compilation
        "compile.check",
        # Test execution
        "test.run"
      ],
      characteristics: %{
        read_only: false,
        mutating: true,
        # Default false, can be overridden per tool
        dangerous: false,
        # 2 minutes for compile/test
        typical_timeout: 120_000
      }
    },
    verify: %{
      description: "Validation, testing, quality assurance",
      auth_scope: "mcp:verify",
      foundation_tools: [
        # Static code analysis
        "credo.check"
      ],
      characteristics: %{
        # Verification typically read-only
        read_only: true,
        mutating: false,
        dangerous: false,
        # 1 minute for analysis
        typical_timeout: 60_000
      }
    },
    operate: %{
      description: "Coordination, orchestration, management",
      auth_scope: "mcp:operate",
      foundation_tools: [
        # Agent task routing
        "agent.route"
      ],
      characteristics: %{
        # Can coordinate and modify state
        read_only: false,
        # Coordination involves state changes
        mutating: true,
        # Default false, can be elevated
        dangerous: false,
        typical_timeout: 30_000
      }
    },
    reason: %{
      description: "Analysis, inference, decision making",
      auth_scope: "mcp:reason",
      foundation_tools: [
        # Dependency analysis
        "dependency.trace",
        # Application inventory
        "app.list",
        # File content analysis
        "file.read"
      ],
      characteristics: %{
        read_only: true,
        mutating: false,
        dangerous: false,
        typical_timeout: 30_000
      }
    }
  }

  @doc """
  Returns all category definitions with metadata.
  """
  @spec categories() :: %{atom() => map()}
  def categories, do: @categories

  @doc """
  Get category information by name.
  """
  @spec get_category(atom()) :: {:ok, map()} | {:error, :not_found}
  def get_category(category)
      when category in [:observe, :search, :memory, :act, :verify, :operate, :reason] do
    {:ok, Map.get(@categories, category)}
  end

  def get_category(_), do: {:error, :not_found}

  @doc """
  Get Foundation 17 tools for a specific category.
  """
  @spec get_foundation_tools(atom()) :: [String.t()]
  def get_foundation_tools(category) do
    case get_category(category) do
      {:ok, info} -> info.foundation_tools
      {:error, :not_found} -> []
    end
  end

  @doc """
  Map a Foundation tool to its taxonomy category.
  """
  @spec foundation_tool_category(String.t()) :: {:ok, atom()} | {:error, :not_found}
  def foundation_tool_category(tool_name) do
    result =
      @categories
      |> Enum.find_value(fn {category, info} ->
        if tool_name in info.foundation_tools do
          category
        else
          nil
        end
      end)

    case result do
      nil -> {:error, :not_found}
      category -> {:ok, category}
    end
  end

  @doc """
  Get all Foundation 17 tool names organized by category.
  """
  @spec foundation_tools_by_category() :: %{atom() => [String.t()]}
  def foundation_tools_by_category do
    Enum.into(@categories, %{}, fn {category, info} ->
      {category, info.foundation_tools}
    end)
  end

  @doc """
  Validate that a tool name follows taxonomy naming convention.

  Valid formats:
  - Foundation tools: "platform.describe", "file.read", etc.
  - Taxonomy tools: "observe.logs", "search.code", etc.
  """
  @spec validate_tool_name(String.t()) :: :ok | {:error, String.t()}
  def validate_tool_name(tool_name) do
    case String.split(tool_name, ".") do
      [category_str, _action] ->
        category = String.to_existing_atom(category_str)

        if category in [:observe, :search, :memory, :act, :verify, :operate, :reason] do
          :ok
        else
          # Check if it's a Foundation tool with legacy naming
          case foundation_tool_category(tool_name) do
            # Foundation tool, valid
            {:ok, _category} -> :ok
            {:error, :not_found} -> {:error, "Unknown category: #{category_str}"}
          end
        end

      # Legacy platform tools
      ["platform", _] ->
        :ok

      # Legacy runtime tools
      ["runtime", _] ->
        :ok

      # Legacy app tools
      ["app", _] ->
        :ok

      # Legacy dependency tools
      ["dependency", _] ->
        :ok

      # Legacy compile tools
      ["compile", _] ->
        :ok

      # Legacy credo tools
      ["credo", _] ->
        :ok

      # Legacy test tools
      ["test", _] ->
        :ok

      # Legacy session tools
      ["session_context", _] ->
        :ok

      # Legacy blackboard tools
      ["blackboard", _] ->
        :ok

      # Legacy agent tools
      ["agent", _] ->
        :ok

      # Legacy file tools
      ["file", _] ->
        :ok

      # Legacy search tools
      ["search", _] ->
        :ok

      _ ->
        {:error, "Invalid tool name format. Must be category.action or legacy Foundation format."}
    end
  rescue
    ArgumentError -> {:error, "Invalid category name in tool: #{tool_name}"}
  end

  @doc """
  Get default characteristics for a category.
  """
  @spec category_characteristics(atom()) :: map() | nil
  def category_characteristics(category) do
    case get_category(category) do
      {:ok, info} -> info.characteristics
      {:error, :not_found} -> nil
    end
  end

  @doc """
  Get recommended auth scope for a category.
  """
  @spec category_auth_scope(atom()) :: String.t() | nil
  def category_auth_scope(category) do
    case get_category(category) do
      {:ok, info} -> info.auth_scope
      {:error, :not_found} -> nil
    end
  end

  @doc """
  Generate tool spec defaults based on category.

  Provides sensible defaults for new tools based on their category,
  which can be overridden in individual tool specifications.
  """
  @spec tool_spec_defaults(atom()) :: map()
  def tool_spec_defaults(category) do
    characteristics = category_characteristics(category)
    auth_scope = category_auth_scope(category)

    case {characteristics, auth_scope} do
      {nil, nil} ->
        # Fallback defaults for unknown categories
        %{
          read_only?: true,
          dangerous?: false,
          timeout_ms: 30_000,
          auth_scope: "mcp:read",
          audit_class: :log
        }

      {chars, scope} ->
        %{
          read_only?: chars.read_only,
          dangerous?: chars.dangerous,
          timeout_ms: chars.typical_timeout,
          auth_scope: scope,
          audit_class: if(chars.mutating, do: :persist, else: :log)
        }
    end
  end

  @doc """
  Generate taxonomy summary for introspection tools.

  Useful for observe.platform tool and similar introspection capabilities.
  """
  @spec taxonomy_summary() :: map()
  def taxonomy_summary do
    %{
      version: "1.0.0",
      categories: Enum.count(@categories),
      category_names: Map.keys(@categories),
      foundation_tools_count: 17,
      foundation_tools_mapped: foundation_tools_by_category(),
      total_foundation_coverage: %{
        observe: length(get_foundation_tools(:observe)),
        search: length(get_foundation_tools(:search)),
        memory: length(get_foundation_tools(:memory)),
        act: length(get_foundation_tools(:act)),
        verify: length(get_foundation_tools(:verify)),
        operate: length(get_foundation_tools(:operate)),
        reason: length(get_foundation_tools(:reason))
      },
      expansion_ready: true
    }
  end
end
