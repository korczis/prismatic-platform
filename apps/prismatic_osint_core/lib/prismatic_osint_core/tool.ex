defmodule PrismaticOsintCore.Tool do
  @moduledoc """
  Behaviour and macro system for self-registering OSINT tools.

  This module provides the foundation for a metaprogramming-driven OSINT tool
  architecture where each adapter automatically registers itself with rich metadata
  for UI rendering, API exposure, and execution dispatch.

  ## Usage

      defmodule PrismaticOsintSources.Adapters.Czech.Ares do
        use PrismaticOsintCore.Tool

        register_tool(%{
          slug: "czech-ares",
          name: "ARES Business Registry",
          description: "Official Czech government business registry",
          category: :czech,
          api_style: :search,
          input_fields: [
            %{name: :query, type: :text, label: "Company Name or ICO",
              placeholder: "Navigara or 21893641", required: true}
          ],
          requires_auth: false,
          tags: ["czech", "business", "registry"]
        })

        # Existing Source/Provider behaviour implementation...
      end

  ## Automatic Registration

  Tools are automatically registered in ETS during application startup via
  the ToolRegistry GenServer, providing sub-millisecond access to all tool
  metadata without database queries.

  ## API Styles

  - `:search` - Adapter implements `PrismaticOsintCore.Behaviours.Source` (search/2)
  - `:provider` - Adapter implements `PrismaticOsintCore.Behaviours.Provider` (init/1 + run/2)
  """

  @type input_field :: %{
          name: atom(),
          type: :text | :email | :ip | :domain | :url | :phone | :hash | :crypto | :query,
          label: String.t(),
          placeholder: String.t(),
          required: boolean()
        }

  @type tool_config :: %{
          slug: String.t(),
          name: String.t(),
          description: String.t(),
          category: atom(),
          api_style: :search | :provider,
          input_fields: [input_field()],
          requires_auth: boolean(),
          auth_env_var: String.t() | nil,
          tags: [String.t()]
        }

  @doc """
  Callback for retrieving tool configuration.
  """
  @callback get_tool_config() :: tool_config()

  @doc """
  Callback for executing the tool with given input.

  Returns `{:ok, result}` on success or `{:error, reason}` on failure.
  Dispatches to `search/2` for Source adapters or `init/1` + `run/2` for Provider adapters.
  """
  @callback execute_tool(query :: String.t(), opts :: keyword()) ::
              {:ok, term()} | {:error, term()}

  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticOsintCore.Tool

      import PrismaticOsintCore.Tool, only: [register_tool: 1]

      @doc false
      @impl true
      def execute_tool(query, opts \\ []) do
        PrismaticOsintCore.Tool.default_execute(__MODULE__, query, %{}, opts)
      end

      defoverridable execute_tool: 2
    end
  end

  @doc """
  Macro for registering a tool in the global registry.

  Stores tool configuration as a module attribute and sets up
  compile-time registration via `@after_compile`.
  """
  defmacro register_tool(config) do
    quote do
      @tool_config unquote(config)

      PrismaticOsintCore.Tool.__validate_config__!(@tool_config)

      @impl PrismaticOsintCore.Tool
      def get_tool_config, do: @tool_config

      @after_compile PrismaticOsintCore.Tool
    end
  end

  @doc """
  After-compile hook to register tools in ETS via ToolRegistry.
  """
  def __after_compile__(_env, bytecode) do
    case :beam_lib.chunks(bytecode, [:attributes]) do
      {:ok, {module, [{:attributes, attributes}]}} ->
        case Keyword.get(attributes, :tool_config) do
          [config] when is_map(config) ->
            PrismaticOsintCore.ToolRegistry.register_tool(module, config)

          _ ->
            :ok
        end

      _ ->
        :ok
    end
  end

  @valid_categories [:czech, :global, :eu, :uk, :us, :sanctions, :universal, :test]

  @doc """
  Compile-time validation for tool configuration.

  Raises `ArgumentError` if the config is invalid.
  """
  @spec __validate_config__!(map()) :: :ok
  def __validate_config__!(config) do
    unless Map.has_key?(config, :slug) do
      raise ArgumentError, "Tool configuration must include :slug, :name, and :category"
    end

    unless is_binary(config.slug) do
      raise ArgumentError, "Tool slug must be a string, got: #{inspect(config.slug)}"
    end

    if Map.has_key?(config, :api_style) and config.api_style not in [:search, :provider] do
      raise ArgumentError,
            "Tool api_style must be :search or :provider, got: #{inspect(config.api_style)}"
    end

    if Map.has_key?(config, :input_fields) do
      unless is_list(config.input_fields) do
        raise ArgumentError, "input_fields must be a list"
      end

      Enum.each(config.input_fields, fn field ->
        unless Map.has_key?(field, :name) and Map.has_key?(field, :type) and
                 Map.has_key?(field, :label) do
          raise ArgumentError, "Each input field must have :name, :type, :label"
        end
      end)
    end

    if Map.get(config, :requires_auth, false) == true and
         not Map.has_key?(config, :auth_env_var) do
      raise ArgumentError, "Tools with requires_auth: true must specify auth_env_var"
    end

    if Map.has_key?(config, :category) and config.category not in @valid_categories do
      raise ArgumentError,
            "Tool category must be one of #{inspect(@valid_categories)}, got: #{inspect(config.category)}"
    end

    :ok
  end

  @doc """
  Validates tool configuration (runtime, non-raising).
  """
  @spec validate_config(map()) :: :ok | {:error, term()}
  def validate_config(%{slug: slug, name: name, category: category} = _config)
      when is_binary(slug) and is_binary(name) and is_atom(category) do
    :ok
  end

  def validate_config(%{slug: slug, category: category} = _config)
      when is_binary(slug) and is_atom(category) do
    :ok
  end

  def validate_config(_config) do
    {:error, :invalid_config}
  end

  @doc """
  Default execution dispatcher.

  Routes to `search/2` for Source-style adapters or `init/1` + `run/3` for Provider-style.

  Wraps every adapter call in a `:telemetry.span/3` so all 128+ adapters emit
  `[:prismatic_osint, :tool, :execute]` start/stop/exception events without
  per-adapter instrumentation. Satisfies OTEL pillar at the single dispatch point.
  """
  @spec default_execute(module(), String.t(), map(), keyword()) ::
          {:ok, term()} | {:error, term()}
  def default_execute(module, query, params, opts) do
    config = module.get_tool_config()
    slug = Map.get(config, :slug)
    api_style = Map.get(config, :api_style, :search)

    metadata = %{
      module: module,
      slug: slug,
      category: Map.get(config, :category),
      api_style: api_style
    }

    :telemetry.span([:prismatic_osint, :tool, :execute], metadata, fn ->
      result = dispatch_execute(module, api_style, query, params, opts)
      {result, Map.put(metadata, :status, result_status(result))}
    end)
  end

  defp dispatch_execute(module, :search, query, _params, opts) do
    if function_exported?(module, :search, 2) do
      module.search(query, opts)
    else
      {:error, :search_not_implemented}
    end
  end

  defp dispatch_execute(module, :provider, query, params, opts) do
    with {:ok, client} <- module.init(opts),
         {:ok, findings} <- module.run(client, query, params) do
      {:ok, findings}
    end
  end

  defp dispatch_execute(module, unknown, _query, _params, _opts) do
    {:error, {:unknown_api_style, unknown, module}}
  end

  defp result_status({:ok, _}), do: :ok
  defp result_status({:error, _}), do: :error
  defp result_status(_), do: :unknown

  @doc """
  Helper to determine if a tool matches search criteria.
  """
  @spec matches_search?(tool_config(), String.t()) :: boolean()
  def matches_search?(tool_config, query) when is_binary(query) and query != "" do
    searchable_text =
      [
        tool_config.name,
        Map.get(tool_config, :description, ""),
        Atom.to_string(tool_config.category),
        Enum.join(Map.get(tool_config, :tags, []), " ")
      ]
      |> Enum.join(" ")
      |> String.downcase()

    query_lower = String.downcase(query)
    String.contains?(searchable_text, query_lower)
  end

  def matches_search?(_tool_config, _query), do: true

  @doc """
  Helper to determine if a tool matches filter criteria.
  """
  @spec matches_filters?(tool_config(), keyword()) :: boolean()
  def matches_filters?(tool_config, filters) do
    Enum.all?(filters, fn
      {:category, :all} -> true
      {:category, category} -> tool_config.category == category
      {:requires_auth, val} -> Map.get(tool_config, :requires_auth, false) == val
      {:tag, tag} -> tag in Map.get(tool_config, :tags, [])
      {_key, _value} -> true
    end)
  end
end
