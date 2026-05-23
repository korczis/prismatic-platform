defmodule Prismatic.MCP.ToolSpec do
  @moduledoc """
  Canonical tool specification for the MCP integration layer.

  Every MCP tool — regardless of transport (stdio, HTTP, WebSocket) — is
  described by a single `%ToolSpec{}`. This struct is the source of truth
  for tool identity, schema, safety classification, authorization, and
  audit policy.

  ## Fields

  - `name` — Dot-namespaced tool identifier (e.g. `"platform.describe"`)
  - `summary` — One-line human-readable description
  - `category` — Logical grouping (`:platform`, `:runtime`, `:development`, `:session`, `:agent`)
  - `read_only?` — `true` if the tool never mutates state
  - `dangerous?` — `true` if the tool can cause data loss or system instability
  - `timeout_ms` — Maximum execution time before abort
  - `auth_scope` — Required permission (e.g. `"mcp:read"`, `"mcp:exec"`, `"mcp:admin"`)
  - `audit_class` — `:silent`, `:log`, or `:persist` — controls audit depth
  - `input_schema` — JSON Schema map for input validation
  - `output_schema` — JSON Schema map for output shape (documentation/validation)
  - `handler` — `{module, function}` tuple or `fun/2` that executes the tool
  - `tags` — Free-form list of strings for filtering and discovery

  ## Examples

      iex> spec = Prismatic.MCP.ToolSpec.new("platform.describe", "Return platform identity", &Prismatic.MCP.Foundation.platform_describe/1)
      iex> spec.read_only?
      true
      iex> spec.category
      :platform

  """

  @type audit_class :: :silent | :log | :persist

  @type t :: %__MODULE__{
          name: String.t(),
          summary: String.t(),
          category: atom(),
          taxonomy_category: atom() | nil,
          read_only?: boolean(),
          dangerous?: boolean(),
          timeout_ms: pos_integer(),
          auth_scope: String.t(),
          audit_class: audit_class(),
          input_schema: map(),
          output_schema: map(),
          handler: {module(), atom()} | (map() -> {:ok, map()} | {:error, term()}),
          tags: [String.t()]
        }

  @enforce_keys [:name, :summary, :handler]
  defstruct [
    :name,
    :summary,
    :handler,
    category: :platform,
    taxonomy_category: nil,
    read_only?: true,
    dangerous?: false,
    timeout_ms: 30_000,
    auth_scope: "mcp:read",
    audit_class: :log,
    input_schema: %{"type" => "object", "properties" => %{}},
    output_schema: %{"type" => "object"},
    tags: []
  ]

  @doc """
  Creates a new ToolSpec with sensible defaults.

  Read-only tools default to `"mcp:read"` scope and `:log` audit.
  The category is inferred from the tool name prefix.

  ## Examples

      iex> spec = Prismatic.MCP.ToolSpec.new("runtime.health", "Check health", fn _ -> {:ok, %{}} end)
      iex> spec.category
      :runtime

  """
  @spec new(String.t(), String.t(), term(), keyword()) :: t()
  def new(name, summary, handler, opts \\ []) do
    category = opts[:category] || infer_category(name)
    taxonomy_category = opts[:taxonomy_category] || infer_taxonomy_category(name)

    struct!(
      __MODULE__,
      Keyword.merge(
        [
          name: name,
          summary: summary,
          handler: handler,
          category: category,
          taxonomy_category: taxonomy_category
        ],
        opts
      )
    )
  end

  # Foundation-to-taxonomy mapping (kept in sync with Prismatic.MCP.Taxonomy).
  @foundation_to_taxonomy %{
    "platform.describe" => :observe,
    "runtime.health" => :observe,
    "session_context.get" => :observe,
    "search.glob" => :search,
    "search.grep" => :search,
    "agent.discover" => :search,
    "blackboard.read" => :memory,
    "blackboard.write" => :memory,
    "file.write" => :act,
    "file.edit" => :act,
    "compile.check" => :act,
    "test.run" => :act,
    "credo.check" => :verify,
    "agent.route" => :operate,
    "dependency.trace" => :reason,
    "app.list" => :reason,
    "file.read" => :reason
  }

  defp infer_taxonomy_category(name) do
    case Map.get(@foundation_to_taxonomy, name) do
      nil ->
        # Direct category prefix
        case String.split(name, ".", parts: 2) do
          ["observe", _] -> :observe
          ["search", _] -> :search
          ["memory", _] -> :memory
          ["act", _] -> :act
          ["verify", _] -> :verify
          ["operate", _] -> :operate
          ["reason", _] -> :reason
          _ -> nil
        end

      cat ->
        cat
    end
  end

  @doc """
  Converts a ToolSpec to MCP protocol tool definition (for `tools/list`).

  ## Examples

      iex> spec = Prismatic.MCP.ToolSpec.new("test.tool", "A test", fn _ -> {:ok, %{}} end)
      iex> mcp = Prismatic.MCP.ToolSpec.to_mcp_tool(spec)
      iex> mcp["name"]
      "test.tool"

  """
  @spec to_mcp_tool(t()) :: map()
  def to_mcp_tool(%__MODULE__{} = spec) do
    %{
      "name" => spec.name,
      "description" => spec.summary,
      "inputSchema" => spec.input_schema
    }
  end

  @doc """
  Converts a ToolSpec to OpenApiSpex-compatible schema fragment.

  Returns a map suitable for embedding in an OpenApiSpex operation's
  request/response body definitions.

  ## Examples

      iex> spec = Prismatic.MCP.ToolSpec.new("test.tool", "A test", fn _ -> {:ok, %{}} end)
      iex> schema = Prismatic.MCP.ToolSpec.to_openapi_schema(spec)
      iex> schema.title
      "test.tool"

  """
  @spec to_openapi_schema(t()) :: map()
  def to_openapi_schema(%__MODULE__{} = spec) do
    %{
      title: spec.name,
      description: spec.summary,
      type: :object,
      properties: json_schema_to_openapi_props(spec.input_schema)
    }
  end

  @doc """
  Returns metadata about a tool for introspection (no handler exposed).

  ## Examples

      iex> spec = Prismatic.MCP.ToolSpec.new("test.tool", "A test", fn _ -> {:ok, %{}} end, dangerous?: true)
      iex> meta = Prismatic.MCP.ToolSpec.metadata(spec)
      iex> meta.dangerous?
      true

  """
  @spec metadata(t()) :: map()
  def metadata(%__MODULE__{} = spec) do
    %{
      name: spec.name,
      summary: spec.summary,
      category: spec.category,
      read_only?: spec.read_only?,
      dangerous?: spec.dangerous?,
      timeout_ms: spec.timeout_ms,
      auth_scope: spec.auth_scope,
      audit_class: spec.audit_class,
      tags: spec.tags,
      input_schema: spec.input_schema,
      output_schema: spec.output_schema
    }
  end

  # Infer category from the first segment of the dot-namespaced name
  defp infer_category(name) do
    case String.split(name, ".", parts: 2) do
      [prefix, _rest] -> String.to_existing_atom(prefix)
      _ -> :platform
    end
  rescue
    ArgumentError -> :platform
  end

  defp json_schema_to_openapi_props(%{"properties" => props}) when is_map(props) do
    Map.new(props, fn {key, schema} ->
      # Keys come from code-defined tool specs, not user input — safe to atomize
      {String.to_existing_atom(key), json_type_to_openapi(schema)}
    end)
  rescue
    # If atom doesn't exist yet (first time seeing this key), fall back to creating it
    # This is safe because tool specs are code-defined, not user-controlled
    ArgumentError ->
      Map.new(props, fn {key, schema} ->
        {key, json_type_to_openapi(schema)}
      end)
  end

  defp json_schema_to_openapi_props(_), do: %{}

  defp json_type_to_openapi(%{"type" => "string"} = s) do
    %{type: :string, description: Map.get(s, "description", "")}
  end

  defp json_type_to_openapi(%{"type" => "boolean"} = s) do
    %{type: :boolean, description: Map.get(s, "description", "")}
  end

  defp json_type_to_openapi(%{"type" => "integer"} = s) do
    %{type: :integer, description: Map.get(s, "description", "")}
  end

  defp json_type_to_openapi(%{"type" => "array"} = s) do
    %{type: :array, description: Map.get(s, "description", "")}
  end

  defp json_type_to_openapi(s) when is_map(s) do
    %{type: :object, description: Map.get(s, "description", "")}
  end
end
