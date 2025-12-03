defmodule Prismatic.DataSources.Registry do
  @moduledoc """
  Central registry for all data source connectors.

  Provides dynamic connector registration, discovery, and execution.
  Connectors can be added at runtime without code changes.

  ## Examples

      # Register connector
      iex> Registry.register("my_connector", MyConnector)
      :ok

      # Get connector
      iex> Registry.get("czech_justice")
      {:ok, Prismatic.DataSources.Connectors.CzechJustice}

      # List all connectors
      iex> Registry.list()
      ["czech_justice", "czech_media", "linkedin", ...]

      # Execute connector
      iex> Registry.execute("czech_justice", %{ico: "12345"}, %{})
      {:ok, %{data: ...}}
  """

  use GenServer
  require Logger

  @default_connectors %{
    "czech_justice" => Prismatic.DataSources.Connectors.CzechJustice,
    "czech_media" => Prismatic.DataSources.Connectors.CzechMedia,
    "czech_ares" => Prismatic.DataSources.Connectors.CzechAres,
    "email_validation" => Prismatic.DataSources.Connectors.EmailValidator
    # Placeholder connectors (will return :not_found until implemented):
    # "linkedin" => Prismatic.DataSources.Connectors.LinkedIn,
    # "companies_house_uk" => Prismatic.DataSources.Connectors.CompaniesHouse,
    # "eu_sanctions" => Prismatic.DataSources.Connectors.EUSanctions
  }

  ## Client API

  @doc """
  Start the registry GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a connector.

  ## Examples

      iex> Registry.register("my_connector", MyConnectorModule)
      :ok

      iex> Registry.register("invalid", "not a module")
      {:error, :invalid_connector}
  """
  @spec register(term(), term()) :: term()
  def register(name, module) when is_binary(name) and is_atom(module) do
    if Code.ensure_loaded?(module) && function_exported?(module, :fetch, 2) do
      GenServer.call(__MODULE__, {:register, name, module}, 30_000)
    else
      {:error, :invalid_connector}
    end
  end

  @doc """
  Unregister a connector.
  """
  @spec unregister(term()) :: term()
  def unregister(name) when is_binary(name) do
    GenServer.call(__MODULE__, {:unregister, name}, 30_000)
  end

  @doc """
  Get connector module by name.

  ## Examples

      iex> Registry.get("czech_justice")
      {:ok, Prismatic.DataSources.Connectors.CzechJustice}

      iex> Registry.get("nonexistent")
      {:error, :not_found}
  """
  @spec get(term()) :: term()
  def get(name) when is_binary(name) do
    GenServer.call(__MODULE__, {:get, name}, 30_000)
  end

  @doc """
  List all registered connector names.

  ## Examples

      iex> Registry.list()
      ["czech_justice", "czech_media", "linkedin"]
  """
  @spec list() :: term()
  def list do
    GenServer.call(__MODULE__, :list, 30_000)
  end

  @doc """
  List all registered connectors with metadata.

  ## Examples

      iex> Registry.list_with_metadata()
      [
        %{name: "czech_justice", module: ..., metadata: %{...}},
        ...
      ]
  """
  @spec list_with_metadata() :: list()
  def list_with_metadata do
    GenServer.call(__MODULE__, :list_with_metadata, 30_000)
  end

  @doc """
  Execute connector fetch.

  ## Examples

      iex> Registry.execute("czech_justice", %{ico: "12345"}, %{})
      {:ok, %{data: ...}}

      iex> Registry.execute("nonexistent", %{}, %{})
      {:error, :connector_not_found}
  """
  @spec execute(term(), term(), term()) :: term()
  def execute(connector_name, target, config \\ %{}) do
    with {:ok, module} <- get(connector_name),
         :ok <- validate_connector_config(module, config) do
      try do
        module.fetch(target, config)
      rescue
        e ->
          Logger.error("Connector #{connector_name} execution failed: #{inspect(e)}")
          {:error, {:execution_failed, e}}
      end
    end
  end

  @doc """
  Validate connector configuration.
  """
  @spec validate_config(term(), term()) :: :ok | {:error, term()}
  def validate_config(connector_name, config) do
    with {:ok, module} <- get(connector_name) do
      validate_connector_config(module, config)
    end
  end

  @doc """
  Load connectors from configuration file.

  ## Examples

      # Load from YAML
      iex> Registry.load_from_config("config/connectors.yaml")
      :ok
  """
  @spec load_from_config(term()) :: term()
  def load_from_config(path) do
    with {:ok, content} <- File.read(path),
         {:ok, config} <- parse_config(path, content) do
      Enum.each(config["connectors"] || [], fn connector_config ->
        module = Module.concat([connector_config["module"]])
        register(connector_config["name"], module)
      end)

      :ok
    end
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    {:ok, %{connectors: @default_connectors}}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call({:register, name, module}, _from, state) do
    new_state = put_in(state, [:connectors, name], module)
    Logger.info("Registered connector: #{name} -> #{inspect(module)}")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:unregister, name}, _from, state) do
    {_, new_state} = pop_in(state, [:connectors, name])
    Logger.info("Unregistered connector: #{name}")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:get, name}, _from, state) do
    result =
      case get_in(state, [:connectors, name]) do
        nil -> {:error, :not_found}
        module -> {:ok, module}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:list, _from, state) do
    names = Map.keys(state.connectors)
    {:reply, names, state}
  end

  @impl true
  def handle_call(:list_with_metadata, _from, state) do
    connectors =
      Enum.map(state.connectors, fn {name, module} ->
        metadata =
          if function_exported?(module, :metadata, 0) do
            module.metadata()
          else
            %{}
          end

        %{
          name: name,
          module: module,
          metadata: metadata
        }
      end)

    {:reply, connectors, state}
  end

  ## Private Helpers

  defp validate_connector_config(module, config) do
    if function_exported?(module, :validate_config, 1) do
      module.validate_config(config)
    else
      :ok
    end
  end

  defp parse_config(path, content) do
    cond do
      String.ends_with?(path, ".yaml") or String.ends_with?(path, ".yml") ->
        YamlElixir.read_from_string(content)

      String.ends_with?(path, ".json") ->
        Jason.decode(content)

      true ->
        {:error, :unsupported_format}
    end
  end
end
