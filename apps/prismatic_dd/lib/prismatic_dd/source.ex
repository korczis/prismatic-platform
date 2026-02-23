defmodule PrismaticDd.Source do
  @moduledoc """
  Behaviour and macro system for self-registering DD data sources.

  This module provides the foundation for a metaprogramming-driven DD source
  architecture where each adapter automatically registers itself with rich metadata
  for pipeline orchestration, UI rendering, and execution dispatch.

  ## Architecture: Client/Loader Separation

  Each source has two phases:
  - **Client (fetch)**: Downloads raw data from OSINT adapters
  - **Loader (load)**: Normalizes raw data into entities + relationships

  ## Usage

      defmodule PrismaticDd.Sources.ForbesCz do
        use PrismaticDd.Source

        register_source(%{
          slug: "forbes-cz",
          name: "Forbes Czech Republic",
          description: "Top 100 wealthiest Czechs from Forbes CZ annual ranking",
          group: :forbes,
          entity_type: :person,
          estimated_count: 100,
          refresh_interval_hours: 168,
          has_static_fallback: true,
          adapter_module: PrismaticOsintSources.Adapters.Czech.ForbesCz,
          adapter_function: :list_richest,
          tags: ["czech", "wealth", "business"]
        })

        @impl true
        def fetch(opts) do
          # Called by Client phase
          PrismaticOsintSources.Adapters.Czech.ForbesCz.list_richest(opts)
        end

        @impl true
        def normalize(raw_data) do
          # Called by Loader phase - transforms raw data into entity attrs
          %{
            name: raw_data["name"],
            type: "person",
            source_id: raw_data["rank"] |> to_string(),
            identifiers: %{},
            attributes: %{
              "net_worth_czk" => raw_data["net_worth"],
              "rank" => raw_data["rank"],
              "industry" => raw_data["industry"]
            }
          }
        end

        @impl true
        def extract_relationships(raw_data, _entity_id) do
          # Extract relationships from raw data
          []
        end
      end

  ## Automatic Registration

  Sources are automatically registered in ETS during compilation via
  the SourceRegistry GenServer, providing fast access to all source
  metadata without database queries.
  """

  @type source_config :: %{
          slug: String.t(),
          name: String.t(),
          description: String.t(),
          group: atom(),
          entity_type: :person | :company | :mixed,
          estimated_count: non_neg_integer(),
          refresh_interval_hours: non_neg_integer(),
          has_static_fallback: boolean(),
          adapter_module: module() | nil,
          adapter_function: atom() | nil,
          tags: [String.t()]
        }

  @type entity_attrs :: %{
          name: String.t(),
          type: String.t(),
          source_id: String.t(),
          identifiers: map(),
          attributes: map()
        }

  @type relationship_attrs :: %{
          from_source_id: String.t(),
          to_source_id: String.t(),
          type: String.t(),
          attributes: map()
        }

  @doc "Returns the source configuration."
  @callback get_source_config() :: source_config()

  @doc """
  Fetches raw data from the OSINT source.

  This is the Client phase - downloads data without normalization.
  Returns a list of raw data maps as received from the adapter.
  """
  @callback fetch(opts :: keyword()) :: {:ok, [map()]} | {:error, term()}

  @doc """
  Normalizes a single raw data record into entity attributes.

  This is the Loader phase - transforms raw data into a standardized
  entity format suitable for PostgreSQL insertion.
  """
  @callback normalize(raw_data :: map()) :: entity_attrs()

  @doc """
  Extracts relationships from raw data for a given entity.

  Returns a list of relationship attribute maps that will be
  created after all entities are loaded.
  """
  @callback extract_relationships(raw_data :: map(), entity_id :: String.t()) ::
              [relationship_attrs()]

  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticDd.Source

      import PrismaticDd.Source, only: [register_source: 1]

      @impl PrismaticDd.Source
      def extract_relationships(_raw_data, _entity_id), do: []

      defoverridable extract_relationships: 2
    end
  end

  @doc """
  Macro for registering a source in the global DD registry.

  Stores source configuration as a module attribute and sets up
  compile-time registration via `@after_compile`.
  """
  defmacro register_source(config) do
    quote do
      @source_config unquote(config)

      @impl PrismaticDd.Source
      def get_source_config, do: @source_config

      @after_compile PrismaticDd.Source
    end
  end

  @doc """
  After-compile hook to register sources in ETS via SourceRegistry.
  """
  def __after_compile__(_env, bytecode) do
    case :beam_lib.chunks(bytecode, [:attributes]) do
      {:ok, {module, [{:attributes, attributes}]}} ->
        case Keyword.get(attributes, :source_config) do
          [config] when is_map(config) ->
            PrismaticDd.SourceRegistry.register_source(module, config)

          _ ->
            :ok
        end

      _ ->
        :ok
    end
  end

  @doc """
  Validates source configuration.
  """
  @spec validate_config(map()) :: :ok | {:error, term()}
  def validate_config(%{slug: slug, name: name, group: group} = _config)
      when is_binary(slug) and is_binary(name) and is_atom(group) do
    :ok
  end

  def validate_config(_config) do
    {:error, :invalid_config}
  end
end
