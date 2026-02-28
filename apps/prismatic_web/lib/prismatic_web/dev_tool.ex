defmodule PrismaticWeb.DevTool do
  @moduledoc """
  Behaviour and macro system for self-registering developer tools.

  Mirrors the PrismaticAcademy.Topic pattern: each tool module
  implements this behaviour, calls `register_tool/1`, and is
  automatically registered in the DevTools.Registry ETS table
  via `@after_compile`.

  ## Usage

      defmodule PrismaticWeb.DevTools.Coverage do
        use PrismaticWeb.DevTool

        register_tool(%{
          slug: "coverage",
          title: "Test Coverage",
          icon: "hero-shield-check",
          description: "Line-level test coverage across all umbrella apps"
        })

        @impl true
        def get_summary, do: PrismaticWeb.DevTools.Coverage.DataLoader.get_summary()

        @impl true
        def refresh, do: PrismaticWeb.DevTools.Coverage.DataLoader.reload()
      end
  """

  @type tool_config :: %{
          slug: String.t(),
          title: String.t(),
          icon: String.t(),
          description: String.t()
        }

  @callback get_config() :: tool_config()
  @callback get_summary() :: {:ok, map()} | {:error, term()}
  @callback refresh() :: :ok | {:error, term()}

  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticWeb.DevTool

      import PrismaticWeb.DevTool, only: [register_tool: 1]
    end
  end

  defmacro register_tool(config) do
    quote do
      @tool_config unquote(config)

      @impl true
      def get_config, do: @tool_config

      @after_compile PrismaticWeb.DevTool
    end
  end

  @doc false
  def __after_compile__(_env, bytecode) do
    case :beam_lib.chunks(bytecode, [:attributes]) do
      {:ok, {module, [{:attributes, attributes}]}} ->
        case Keyword.get(attributes, :tool_config) do
          [config] when is_map(config) ->
            PrismaticWeb.DevTools.Registry.register_tool(module, config)

          _ ->
            :ok
        end

      _ ->
        :ok
    end
  end
end
