defmodule PrismaticApi.Versioning.VersionRouter do
  @moduledoc """
  Multi-version API routing for the Prismatic API.

  Supports running multiple API versions simultaneously with automatic
  routing based on URL path, header, or query parameter.

  ## Features

  - **Multiple Versions**: Run v1, v2, v3 simultaneously
  - **Version Negotiation**: URL path, Accept header, or query param
  - **Default Version**: Configurable default for unversioned requests
  - **Version Sunset**: Automatic deprecation warnings for old versions
  - **Migration Support**: Helpers for version-to-version migration

  ## Version Negotiation Order

  1. URL path: `/api/v2/resource`
  2. Accept header: `Accept: application/vnd.prismatic.v2+json`
  3. Query parameter: `?api_version=2`
  4. Custom header: `X-API-Version: 2`
  5. Default version

  ## Usage

  ```elixir
  # In router
  forward "/api", PrismaticApi.Versioning.VersionRouter

  # Or use the plug
  plug PrismaticApi.Versioning.VersionRouter.Plug
  ```
  """

  use GenServer

  require Logger

  @type version :: String.t()
  @type version_status :: :active | :deprecated | :sunset | :preview

  @type version_config :: %{
          version: version(),
          status: version_status(),
          release_date: Date.t() | nil,
          sunset_date: Date.t() | nil,
          handler: module() | nil,
          transformers: [module()],
          changelog_url: String.t() | nil
        }

  # ETS table
  @versions_table :version_router_versions

  # Client API

  @doc """
  Starts the version router.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers a new API version.
  """
  @spec register_version(version(), version_config()) :: :ok | {:error, term()}
  def register_version(version, config) do
    GenServer.call(__MODULE__, {:register_version, version, config}, 15_000)
  end

  @doc """
  Updates an existing version's configuration.
  """
  @spec update_version(version(), map()) :: :ok | {:error, term()}
  def update_version(version, updates) do
    GenServer.call(__MODULE__, {:update_version, version, updates}, 15_000)
  end

  @doc """
  Lists all registered versions.
  """
  @spec list_versions() :: [version_config()]
  def list_versions do
    :ets.tab2list(@versions_table)
    |> Enum.map(fn {_, config} -> config end)
    |> Enum.sort_by(& &1.version)
  rescue
    _ -> []
  end

  @doc """
  Gets configuration for a specific version.
  """
  @spec get_version(version()) :: {:ok, version_config()} | {:error, :not_found}
  def get_version(version) do
    case :ets.lookup(@versions_table, version) do
      [{^version, config}] -> {:ok, config}
      [] -> {:error, :not_found}
    end
  rescue
    _ -> {:error, :not_found}
  end

  @doc """
  Returns the default (latest active) version.
  """
  @spec default_version() :: version()
  def default_version do
    list_versions()
    |> Enum.filter(&(&1.status == :active))
    |> Enum.max_by(& &1.version, fn -> %{version: "1"} end)
    |> Map.get(:version)
  end

  @doc """
  Extracts the requested API version from a connection.
  """
  @spec extract_version(Plug.Conn.t()) :: version()
  def extract_version(conn) do
    version =
      extract_from_path(conn) ||
        extract_from_accept_header(conn) ||
        extract_from_query(conn) ||
        extract_from_header(conn) ||
        default_version()

    normalize_version(version)
  end

  @doc """
  Checks if a version is supported.
  """
  @spec supported?(version()) :: boolean()
  def supported?(version) do
    case get_version(normalize_version(version)) do
      {:ok, %{status: status}} when status in [:active, :deprecated, :preview] -> true
      _ -> false
    end
  end

  @doc """
  Checks if a version is deprecated.
  """
  @spec deprecated?(version()) :: boolean()
  def deprecated?(version) do
    case get_version(normalize_version(version)) do
      {:ok, %{status: :deprecated}} -> true
      _ -> false
    end
  end

  @doc """
  Returns deprecation warning for a version if applicable.
  """
  @spec deprecation_warning(version()) :: String.t() | nil
  def deprecation_warning(version) do
    case get_version(normalize_version(version)) do
      {:ok, %{status: :deprecated, sunset_date: sunset_date}} when not is_nil(sunset_date) ->
        "API version #{version} is deprecated and will be removed on #{sunset_date}. " <>
          "Please migrate to the latest version."

      {:ok, %{status: :deprecated}} ->
        "API version #{version} is deprecated. Please migrate to the latest version."

      _ ->
        nil
    end
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    :ets.new(@versions_table, [:set, :named_table, :public, read_concurrency: true])

    # Register default versions
    default_versions = Keyword.get(opts, :versions, default_version_configs())

    for {version, config} <- default_versions do
      :ets.insert(@versions_table, {version, Map.put(config, :version, version)})
    end

    {:ok, %{}}
  end

  @impl true
  def handle_call({:register_version, version, config}, _from, state) do
    full_config = Map.put(config, :version, version)
    :ets.insert(@versions_table, {version, full_config})
    Logger.info("Registered API version: #{version}")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:update_version, version, updates}, _from, state) do
    case :ets.lookup(@versions_table, version) do
      [{^version, config}] ->
        new_config = Map.merge(config, updates)
        :ets.insert(@versions_table, {version, new_config})
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  # Private Functions - Version Extraction

  defp extract_from_path(conn) do
    case conn.path_info do
      ["api", "v" <> version | _] -> version
      _ -> nil
    end
  end

  defp extract_from_accept_header(conn) do
    case Plug.Conn.get_req_header(conn, "accept") do
      [accept | _] ->
        case Regex.run(~r/application\/vnd\.prismatic\.v(\d+)\+json/, accept) do
          [_, version] -> version
          _ -> nil
        end

      [] ->
        nil
    end
  end

  defp extract_from_query(conn) do
    case conn.query_params do
      %Plug.Conn.Unfetched{} ->
        # Query params not yet fetched - try parsing from query string
        if conn.query_string && String.contains?(conn.query_string, "api_version=") do
          conn.query_string
          |> URI.decode_query()
          |> Map.get("api_version")
        else
          nil
        end

      params when is_map(params) ->
        Map.get(params, "api_version")
    end
  end

  defp extract_from_header(conn) do
    case Plug.Conn.get_req_header(conn, "x-api-version") do
      [version | _] -> version
      [] -> nil
    end
  end

  defp normalize_version(version) when is_binary(version) do
    version
    |> String.trim_leading("v")
    |> String.trim()
  end

  defp normalize_version(version) when is_integer(version) do
    Integer.to_string(version)
  end

  defp normalize_version(nil), do: default_version()

  defp default_version_configs do
    %{
      "1" => %{
        status: :active,
        release_date: ~D[2024-01-01],
        sunset_date: nil,
        handler: nil,
        transformers: [],
        changelog_url: "/api/changelog/v1"
      }
    }
  end
end

defmodule PrismaticApi.Versioning.VersionRouter.Plug do
  @moduledoc """
  Plug for version routing and deprecation warnings.
  """

  @behaviour Plug

  import Plug.Conn

  alias PrismaticApi.Versioning.VersionRouter

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, _opts) do
    version = VersionRouter.extract_version(conn)

    cond do
      not VersionRouter.supported?(version) ->
        conn
        |> put_status(400)
        |> Phoenix.Controller.json(%{
          ok: false,
          error: "Unsupported API version: #{version}",
          code: "UNSUPPORTED_VERSION",
          supported_versions: VersionRouter.list_versions() |> Enum.map(& &1.version)
        })
        |> halt()

      VersionRouter.deprecated?(version) ->
        warning = VersionRouter.deprecation_warning(version)

        conn
        |> put_resp_header("x-api-deprecation-warning", warning)
        |> put_resp_header("x-api-version", version)
        |> assign(:api_version, version)

      true ->
        conn
        |> put_resp_header("x-api-version", version)
        |> assign(:api_version, version)
    end
  end
end
