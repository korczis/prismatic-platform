defmodule Prismatic.MCP.Resources do
  @moduledoc """
  Resource management for MCP protocol - handles resources/list and resources/read.

  Supports URI schemes:
  - file://path/to/file - Code files
  - db://table/id - Database records
  - config://key - Configuration values
  - cache://key - Cache entries
  """

  require Logger

  @type uri :: String.t()
  @type resource :: %{
          uri: String.t(),
          name: String.t(),
          mimeType: String.t(),
          description: String.t() | nil
        }

  @doc """
  Lists available resources by URI scheme.

  ## Options

  - `:scheme` - Filter by URI scheme (file, db, config, cache)
  - `:limit` - Maximum number of resources to return

  ## Examples

      iex> Resources.list_resources()
      [%{uri: "config://app", name: "Application Config", ...}, ...]

      iex> Resources.list_resources(scheme: "file")
      [%{uri: "file://lib/app.ex", name: "app.ex", ...}, ...]
  """
  @spec list_resources(opts :: keyword()) :: [resource()]
  def list_resources(opts \\ []) do
    scheme = Keyword.get(opts, :scheme)
    limit = Keyword.get(opts, :limit, 100)

    resources =
      case scheme do
        "file" -> list_file_resources()
        "config" -> list_config_resources()
        "cache" -> list_cache_resources()
        "db" -> list_db_resources()
        nil -> list_all_resources()
        _ -> []
      end

    Enum.take(resources, limit)
  end

  @doc """
  Reads a resource based on its URI scheme.

  ## URI Schemes

  - `file://path/to/file` - Reads file from filesystem
  - `config://key` - Reads configuration value
  - `cache://key` - Reads from cache
  - `db://table/id` - Reads database record

  ## Examples

      iex> Resources.read_resource("config://app_name")
      {:ok, %{uri: "config://app_name", mimeType: "text/plain", text: "prismatic"}}

      iex> Resources.read_resource("file://lib/app.ex")
      {:ok, %{uri: "file://lib/app.ex", mimeType: "text/x-elixir", text: "defmodule..."}}
  """
  @spec read_resource(uri :: String.t()) :: {:ok, map()} | {:error, term()}
  def read_resource(uri) when is_binary(uri) do
    case URI.parse(uri) do
      %URI{scheme: "file", path: path} when not is_nil(path) ->
        read_file_resource(path)

      %URI{scheme: "config", host: key} when not is_nil(key) ->
        read_config_resource(key)

      %URI{scheme: "config", path: "/" <> key} ->
        read_config_resource(key)

      %URI{scheme: "cache", host: key} when not is_nil(key) ->
        read_cache_resource(key)

      %URI{scheme: "cache", path: "/" <> key} ->
        read_cache_resource(key)

      %URI{scheme: "db", host: table, path: "/" <> id} when not is_nil(table) ->
        read_db_resource(table, id)

      _ ->
        {:error, :invalid_uri_scheme}
    end
  end

  # Private functions for listing resources

  defp list_all_resources do
    list_config_resources() ++
      list_file_resources() ++
      list_cache_resources() ++
      list_db_resources()
  end

  defp list_config_resources do
    # List application configuration
    [
      %{
        uri: "config://app",
        name: "Application Configuration",
        mimeType: "application/json",
        description: "Main application configuration"
      },
      %{
        uri: "config://mcp",
        name: "MCP Configuration",
        mimeType: "application/json",
        description: "MCP server configuration"
      },
      %{
        uri: "config://storage",
        name: "Storage Configuration",
        mimeType: "application/json",
        description: "Storage adapter configuration"
      }
    ]
  end

  defp list_file_resources do
    # List key project files
    base_path = Application.get_env(:prismatic, :workspace_dir, ".")

    [
      %{
        uri: "file://#{base_path}/mix.exs",
        name: "mix.exs",
        mimeType: "text/x-elixir",
        description: "Project configuration"
      },
      %{
        uri: "file://#{base_path}/config/config.exs",
        name: "config.exs",
        mimeType: "text/x-elixir",
        description: "Application configuration"
      },
      %{
        uri: "file://#{base_path}/README.md",
        name: "README.md",
        mimeType: "text/markdown",
        description: "Project documentation"
      }
    ]
  end

  defp list_cache_resources do
    # List cache entries - could be expanded to query actual cache
    [
      %{
        uri: "cache://system_state",
        name: "System State Cache",
        mimeType: "application/json",
        description: "Cached system state"
      }
    ]
  end

  defp list_db_resources do
    # List database resources - placeholder
    [
      %{
        uri: "db://users/list",
        name: "Users Table",
        mimeType: "application/json",
        description: "Database users table"
      }
    ]
  end

  # Private functions for reading resources

  defp read_file_resource(path) do
    # Security: Ensure path is within allowed directories
    base_path = Application.get_env(:prismatic, :workspace_dir, ".") |> Path.expand()
    full_path = Path.expand(path, base_path)

    if String.starts_with?(full_path, base_path) do
      case File.read(full_path) do
        {:ok, content} ->
          {:ok,
           %{
             uri: "file://#{path}",
             mimeType: detect_mime_type(path),
             text: content
           }}

        {:error, :enoent} ->
          {:error, :not_found}

        {:error, reason} ->
          {:error, reason}
      end
    else
      Logger.warning("Attempted to read file outside workspace: #{full_path}")
      {:error, :access_denied}
    end
  end

  defp read_config_resource(key) do
    case key do
      "app" ->
        config = Application.get_all_env(:prismatic)
        config_map = sanitize_config_for_json(config)

        {:ok,
         %{
           uri: "config://app",
           mimeType: "application/json",
           text: Jason.encode!(config_map, pretty: true)
         }}

      "mcp" ->
        config = Application.get_env(:prismatic, :mcp, %{})
        config_map = sanitize_config_for_json(config)

        {:ok,
         %{
           uri: "config://mcp",
           mimeType: "application/json",
           text: Jason.encode!(config_map, pretty: true)
         }}

      "storage" ->
        config = Application.get_env(:prismatic, PrismaticStorage, %{})
        config_map = sanitize_config_for_json(config)

        {:ok,
         %{
           uri: "config://storage",
           mimeType: "application/json",
           text: Jason.encode!(config_map, pretty: true)
         }}

      _ ->
        # SECURITY: Validate config key against whitelist to prevent atom table exhaustion
        case safe_config_key_to_atom(key) do
          nil ->
            {:error, :not_found}

          config_atom ->
            case Application.get_env(:prismatic, config_atom) do
              nil ->
                {:error, :not_found}

              value ->
                {:ok,
                 %{
                   uri: "config://#{key}",
                   mimeType: "text/plain",
                   text: inspect(value)
                 }}
            end
        end
    end
  end

  # Sanitize config for JSON encoding (convert keyword lists and tuples)
  defp sanitize_config_for_json(config) when is_list(config) do
    # Check if it's a keyword list (all elements are {atom, value} tuples)
    is_keyword =
      Enum.all?(config, fn
        {key, _value} when is_atom(key) -> true
        _ -> false
      end)

    if is_keyword do
      # Convert keyword list to map
      config
      |> Enum.map(fn {key, value} -> {key, sanitize_config_for_json(value)} end)
      |> Enum.into(%{})
    else
      # Regular list - sanitize each element
      Enum.map(config, &sanitize_config_for_json/1)
    end
  end

  defp sanitize_config_for_json(config) when is_map(config) do
    Map.new(config, fn {key, value} -> {key, sanitize_config_for_json(value)} end)
  end

  defp sanitize_config_for_json(config) when is_tuple(config) do
    config |> Tuple.to_list() |> sanitize_config_for_json()
  end

  defp sanitize_config_for_json(config), do: config

  defp read_cache_resource(key) do
    # Try to read from ETS cache or similar
    case :ets.whereis(:mcp_cache) do
      :undefined ->
        {:error, :cache_not_available}

      _table ->
        case :ets.lookup(:mcp_cache, key) do
          [{^key, value}] ->
            {:ok,
             %{
               uri: "cache://#{key}",
               mimeType: "application/json",
               text: Jason.encode!(value, pretty: true)
             }}

          [] ->
            {:error, :not_found}
        end
    end
  end

  defp read_db_resource(_table, _id) do
    # Placeholder for database resource reading
    # In production, this would query the actual database
    {:error, :not_implemented}
  end

  # MIME type detection based on file extension
  defp detect_mime_type(path) do
    extension = Path.extname(path) |> String.downcase()

    case extension do
      ".ex" -> "text/x-elixir"
      ".exs" -> "text/x-elixir"
      ".eex" -> "text/x-elixir"
      ".heex" -> "text/x-elixir"
      ".md" -> "text/markdown"
      ".json" -> "application/json"
      ".yaml" -> "text/yaml"
      ".yml" -> "text/yaml"
      ".txt" -> "text/plain"
      ".html" -> "text/html"
      ".css" -> "text/css"
      ".js" -> "text/javascript"
      ".ts" -> "text/typescript"
      ".xml" -> "application/xml"
      ".sql" -> "text/x-sql"
      _ -> "application/octet-stream"
    end
  end

  # SECURITY: Whitelist of allowed configuration keys to prevent atom table exhaustion
  @allowed_config_keys ~w(
    repo endpoint finch telemetry phoenix live_view error_handler
    pubsub_server instrumenters secret_key_base live_view_signing_salt
    log_level logger ecto_repos generators code_reloader
    mcp osint storage crawlers agents investigations
    blackboard prompt_library embedding_cache
  )

  # SECURITY: Atom map with compile-time atoms (zero runtime memory leak risk)
  # Using atoms directly instead of String.to_atom to satisfy static analysis
  @allowed_config_atoms %{
    "repo" => :repo,
    "endpoint" => :endpoint,
    "finch" => :finch,
    "telemetry" => :telemetry,
    "phoenix" => :phoenix,
    "live_view" => :live_view,
    "error_handler" => :error_handler,
    "pubsub_server" => :pubsub_server,
    "instrumenters" => :instrumenters,
    "secret_key_base" => :secret_key_base,
    "live_view_signing_salt" => :live_view_signing_salt,
    "log_level" => :log_level,
    "logger" => :logger,
    "ecto_repos" => :ecto_repos,
    "generators" => :generators,
    "code_reloader" => :code_reloader,
    "mcp" => :mcp,
    "osint" => :osint,
    "storage" => :storage,
    "crawlers" => :crawlers,
    "agents" => :agents,
    "investigations" => :investigations,
    "blackboard" => :blackboard,
    "prompt_library" => :prompt_library,
    "embedding_cache" => :embedding_cache
  }

  defp safe_config_key_to_atom(key) when is_binary(key) do
    case Map.get(@allowed_config_atoms, key) do
      nil ->
        # Not in whitelist - reject with warning
        Logger.warning("[MCP Resources] Blocked unsafe config key: #{key}")
        nil

      atom ->
        # Whitelisted key - return pre-created compile-time atom
        atom
    end
  end

  defp safe_config_key_to_atom(_), do: nil
end
