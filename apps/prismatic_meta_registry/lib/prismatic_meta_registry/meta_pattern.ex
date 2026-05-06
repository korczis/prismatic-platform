defmodule PrismaticMetaRegistry.MetaPattern do
  @moduledoc """
  Behaviour for modules that wish to self-register directly with the MetaRegistry.

  This is the forward-looking protocol for NEW systems. Existing systems
  (OSINT, Academy, DD) integrate via their bridge modules, not this behaviour.

  ## Usage

      defmodule MyNewSystem.Entity do
        use PrismaticMetaRegistry.MetaPattern

        register_entity(%{
          type: :my_type,
          slug: "my-entity",
          name: "My Entity",
          capabilities: [:data_enrichment],
          tags: ["custom", "entity"]
        })

        @impl true
        def get_entity_config, do: @entity_config
      end
  """

  @type entity_config :: %{
          type: atom(),
          slug: String.t(),
          name: String.t(),
          description: String.t(),
          capabilities: [atom()],
          tags: [String.t()],
          dependencies: [String.t()],
          metadata: map()
        }

  @callback get_entity_config() :: entity_config()

  @doc false
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticMetaRegistry.MetaPattern

      import PrismaticMetaRegistry.MetaPattern, only: [register_entity: 1]
    end
  end

  defmacro register_entity(config) do
    quote do
      @entity_config unquote(config)

      @impl PrismaticMetaRegistry.MetaPattern
      def get_entity_config, do: @entity_config

      @after_compile PrismaticMetaRegistry.MetaPattern
    end
  end

  @doc false
  @spec __after_compile__(Macro.Env.t(), binary()) :: :ok
  def __after_compile__(_env, bytecode) do
    case :beam_lib.chunks(bytecode, [:attributes]) do
      {:ok, {module, [{:attributes, attributes}]}} ->
        case Keyword.get(attributes, :entity_config) do
          [config] when is_map(config) ->
            PrismaticMetaRegistry.MetaRegistry.register_entity(module, config)

          _ ->
            :ok
        end

      _ ->
        :ok
    end
  end

  @doc """
  Validates that an entity configuration map carries the required
  `:type` (atom), `:slug` (string), and `:name` (string) fields.
  """
  @spec validate_config(map()) :: :ok | {:error, term()}
  def validate_config(%{type: type, slug: slug, name: name} = _config)
      when is_atom(type) and is_binary(slug) and is_binary(name) do
    :ok
  end

  def validate_config(_config), do: {:error, :invalid_config}
end
