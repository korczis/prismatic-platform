defmodule PrismaticStorage.Config do
  @moduledoc """
  Configuration management for Prismatic Storage adapters and system settings.

  This module provides centralized configuration management for the Prismatic
  Storage system, including adapter configuration, routing rules, and system
  parameters.

  ## Features

  - **Adapter configuration** - Centralized adapter setup and parameters
  - **Runtime configuration** - Dynamic configuration updates
  - **Configuration validation** - Ensure configurations are valid
  - **Environment-based config** - Support for different environments
  - **Configuration merging** - Combine default and custom configurations
  - **Hot reloading** - Update configurations without restart

  ## Examples

      # Get adapter configuration
      PrismaticStorage.Config.get_adapter_config(:cache)

      # Validate adapter configuration
      PrismaticStorage.Config.validate_adapter_config(:cache, config)

      # Update adapter configuration
      PrismaticStorage.Config.update_adapter_config(:cache, new_config)

  """

  require Logger

  @type adapter_name :: atom()
  @type adapter_config :: {module(), keyword()}
  @type config_key :: atom() | String.t()
  @type config_value :: term()
  @type config_result :: {:ok, term()} | {:error, term()}

  @default_config %{
    adapters: [],
    default_adapter: nil,
    routing: %{
      read_preference: [],
      write_targets: [],
      consistency: :eventual
    },
    monitoring: %{
      telemetry: true,
      health_check_interval: :timer.minutes(5),
      metrics_collection_interval: :timer.minutes(1)
    },
    timeouts: %{
      default_timeout: 5000,
      health_check_timeout: 3000,
      migration_timeout: :timer.minutes(30)
    }
  }

  @doc """
  Gets the complete Prismatic Storage configuration.

  ## Examples

      iex> PrismaticStorage.Config.get_config()
      {:ok, %{
        adapters: [
          cache: {PrismaticStorageEts, []},
          database: {PrismaticStorageEcto, [repo: MyApp.Repo]}
        ],
        default_adapter: :cache,
        routing: %{read_preference: [:cache, :database]}
      }}

  """
  @spec get_config() :: config_result()
  def get_config do
    # Get configuration from application environment
    app_config = Application.get_env(:prismatic_storage, PrismaticStorage, %{})

    # Merge with defaults
    config = deep_merge(@default_config, app_config)

    # Validate the configuration
    case validate_config(config) do
      :ok -> {:ok, config}
      {:error, reason} -> {:error, {:invalid_config, reason}}
    end
  rescue
    exception ->
      Logger.error("Error getting configuration: #{inspect(exception)}")
      {:error, {:config_exception, exception}}
  end

  @doc """
  Gets configuration for a specific adapter.

  ## Examples

      # Get cache adapter configuration
      PrismaticStorage.Config.get_adapter_config(:cache)
      # => {:ok, {PrismaticStorageEts, [max_size: 100_000]}}

      # Non-existent adapter returns error
      PrismaticStorage.Config.get_adapter_config(:nonexistent)
      # => {:error, :adapter_not_configured}

  """
  @spec get_adapter_config(adapter_name()) :: config_result()
  def get_adapter_config(adapter_name) do
    case get_config() do
      {:ok, config} ->
        adapters = Map.get(config, :adapters) || []

        case Keyword.get(adapters, adapter_name) do
          nil -> {:error, :adapter_not_configured}
          adapter_config -> {:ok, adapter_config}
        end

      error ->
        error
    end
  end

  @doc """
  Gets a specific configuration value by key path.

  ## Examples

      iex> PrismaticStorage.Config.get_config_value([:routing, :read_preference])
      {:ok, [:cache, :database]}

      iex> PrismaticStorage.Config.get_config_value(:default_adapter)
      {:ok, :cache}

      iex> PrismaticStorage.Config.get_config_value([:nonexistent, :key])
      {:error, :config_key_not_found}

  """
  @spec get_config_value(config_key() | [config_key()]) :: config_result()
  def get_config_value(key_path) when is_list(key_path) do
    case get_config() do
      {:ok, config} ->
        case get_nested_value(config, key_path) do
          {:ok, value} -> {:ok, value}
          :error -> {:error, :config_key_not_found}
        end

      error ->
        error
    end
  end

  @spec get_config_value(term()) :: {:ok, term()} | {:error, term()}
  def get_config_value(key) when is_atom(key) do
    get_config_value([key])
  end

  @doc """
  Updates configuration for a specific adapter.

  ## Examples

      iex> new_config = {PrismaticStorageEts, [max_size: 200_000]}
      iex> PrismaticStorage.Config.update_adapter_config(:cache, new_config)
      :ok

  """
  @spec update_adapter_config(adapter_name(), adapter_config()) :: :ok | {:error, term()}
  def update_adapter_config(adapter_name, new_config) do
    case validate_adapter_config(adapter_name, new_config) do
      :ok ->
        case get_config() do
          {:ok, current_config} ->
            updated_adapters = Keyword.put(current_config.adapters, adapter_name, new_config)
            updated_config = Map.put(current_config, :adapters, updated_adapters)

            # Update application environment
            Application.put_env(:prismatic_storage, PrismaticStorage, updated_config)

            # Notify about configuration change
            :telemetry.execute(
              [:prismatic_storage, :config, :adapter_updated],
              %{},
              %{adapter_name: adapter_name, config: new_config}
            )

            :ok

          error ->
            error
        end

      error ->
        error
    end
  end

  @doc """
  Updates a specific configuration value.

  ## Examples

      iex> PrismaticStorage.Config.update_config_value(:default_adapter, :database)
      :ok

      iex> PrismaticStorage.Config.update_config_value([:routing, :consistency], :strong)
      :ok

  """
  @spec update_config_value(config_key() | [config_key()], config_value()) ::
          :ok | {:error, term()}
  @spec update_config_value(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_config_value(key_path, new_value) when is_list(key_path) do
    case get_config() do
      {:ok, current_config} ->
        case update_nested_value(current_config, key_path, new_value) do
          {:ok, updated_config} ->
            # Validate the updated configuration
            case validate_config(updated_config) do
              :ok ->
                Application.put_env(:prismatic_storage, PrismaticStorage, updated_config)

                :telemetry.execute(
                  [:prismatic_storage, :config, :value_updated],
                  %{},
                  %{key_path: key_path, value: new_value}
                )

                :ok

              error ->
                error
            end

          error ->
            error
        end

      error ->
        error
    end
  end

  @spec update_config_value(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_config_value(key, new_value) when is_atom(key) do
    update_config_value([key], new_value)
  end

  @doc """
  Validates adapter configuration.

  ## Examples

      iex> config = {PrismaticStorageEts, [max_size: 100_000]}
      iex> PrismaticStorage.Config.validate_adapter_config(:cache, config)
      :ok

      iex> invalid_config = {NonExistentAdapter, []}
      iex> PrismaticStorage.Config.validate_adapter_config(:cache, invalid_config)
      {:error, :invalid_adapter_module}

  """
  @spec validate_adapter_config(adapter_name(), adapter_config()) :: :ok | {:error, term()}
  def validate_adapter_config(adapter_name, {adapter_module, opts}) do
    cond do
      not is_atom(adapter_name) ->
        {:error, :invalid_adapter_name}

      not is_atom(adapter_module) ->
        {:error, :invalid_adapter_module}

      not Code.ensure_loaded?(adapter_module) ->
        {:error, :adapter_module_not_found}

      not function_exported?(adapter_module, :new, 1) ->
        {:error, :adapter_missing_new_function}

      not is_list(opts) ->
        {:error, :invalid_adapter_options}

      true ->
        # Try to validate adapter-specific configuration
        validate_adapter_specific_config(adapter_module, opts)
    end
  end

  @spec validate_adapter_config(term(), term()) :: :ok | {:error, term()}
  def validate_adapter_config(_adapter_name, _invalid_config) do
    {:error, :invalid_adapter_config_format}
  end

  @doc """
  Validates the complete Prismatic Storage configuration.

  ## Examples

      iex> config = %{adapters: [], default_adapter: nil}
      iex> PrismaticStorage.Config.validate_config(config)
      :ok

  """
  @spec validate_config(map()) :: :ok | {:error, term()}
  def validate_config(config) when is_map(config) do
    with :ok <- validate_adapters_config(Map.get(config, :adapters)),
         :ok <-
           validate_default_adapter(Map.get(config, :default_adapter), Map.get(config, :adapters)),
         :ok <- validate_routing_config(Map.get(config, :routing)),
         :ok <- validate_monitoring_config(Map.get(config, :monitoring)) do
      validate_timeouts_config(Map.get(config, :timeouts))
    end
  end

  @spec validate_config(term()) :: :ok | {:error, term()}
  def validate_config(_config) do
    {:error, :config_must_be_map}
  end

  @doc """
  Reloads configuration from the application environment.

  ## Examples

      iex> PrismaticStorage.Config.reload_config()
      :ok

  """
  @spec reload_config() :: :ok | {:error, term()}
  def reload_config do
    case get_config() do
      {:ok, config} ->
        # Emit telemetry event for configuration reload
        :telemetry.execute(
          [:prismatic_storage, :config, :reloaded],
          %{},
          %{config: config, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
        )

        Logger.info("Prismatic Storage configuration reloaded")
        :ok

      {:error, reason} ->
        Logger.error("Failed to reload configuration: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Gets the default configuration template.

  Returns a map with:
  - `:adapters` - List of configured adapters
  - `:default_adapter` - Default adapter name or nil
  - `:routing` - Routing configuration map

  ## Example

      config = PrismaticStorage.Config.get_default_config()
      # => %{adapters: [], default_adapter: nil, routing: %{...}}

  """
  @spec get_default_config() :: map()
  def get_default_config do
    @default_config
  end

  @doc """
  Generates a configuration template for a specific environment.

  ## Examples

      iex> PrismaticStorage.Config.generate_config_template(:development)
      %{
        adapters: [
          cache: {PrismaticStorageEts, []},
          database: {PrismaticStorageEcto, [repo: MyApp.Repo]}
        ],
        default_adapter: :cache
      }

  """
  @spec generate_config_template(atom()) :: map()
  def generate_config_template(environment) do
    case environment do
      :development ->
        %{
          adapters: [
            cache: {PrismaticStorageEts, [max_size: 10_000]},
            database: {PrismaticStorageEcto, [repo: MyApp.Repo]}
          ],
          default_adapter: :cache,
          routing: %{
            read_preference: [:cache, :database],
            write_targets: [:database, :cache]
          },
          monitoring: %{
            telemetry: true,
            health_check_interval: :timer.minutes(1)
          }
        }

      :test ->
        %{
          adapters: [
            test_cache: {PrismaticStorageEts, [name: :test_cache]},
            test_database: {PrismaticStorage.MockAdapter, []}
          ],
          default_adapter: :test_cache,
          monitoring: %{
            telemetry: false,
            health_check_interval: :timer.minutes(10)
          }
        }

      :production ->
        %{
          adapters: [
            cache:
              {PrismaticStorageRedis,
               [
                 host: {:system, "REDIS_HOST"},
                 port: {:system, "REDIS_PORT", type: :integer},
                 database: 0
               ]},
            database:
              {PrismaticStorageEcto,
               [
                 repo: MyApp.Repo,
                 pool_size: 20
               ]},
            search:
              {PrismaticStorageMeilisearch,
               [
                 host: {:system, "MEILISEARCH_HOST"},
                 api_key: {:system, "MEILISEARCH_API_KEY"}
               ]}
          ],
          default_adapter: :cache,
          routing: %{
            read_preference: [:cache, :database],
            write_targets: [:database, :cache, :search],
            consistency: :eventual
          },
          monitoring: %{
            telemetry: true,
            health_check_interval: :timer.minutes(5),
            metrics_collection_interval: :timer.minutes(1)
          },
          timeouts: %{
            default_timeout: 5000,
            health_check_timeout: 3000,
            migration_timeout: :timer.hours(2)
          }
        }

      _ ->
        @default_config
    end
  end

  # Private functions

  defp validate_adapters_config(nil), do: :ok

  defp validate_adapters_config(adapters) when is_list(adapters) do
    Enum.reduce_while(adapters, :ok, fn {name, config}, _acc ->
      case validate_adapter_config(name, config) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp validate_adapters_config(_), do: {:error, :adapters_must_be_list}

  defp validate_default_adapter(nil, _adapters), do: :ok

  defp validate_default_adapter(default_adapter, adapters) when is_list(adapters) do
    if Keyword.has_key?(adapters, default_adapter) do
      :ok
    else
      {:error, :default_adapter_not_in_adapters_list}
    end
  end

  defp validate_default_adapter(_default_adapter, _adapters), do: :ok

  defp validate_routing_config(nil), do: :ok

  defp validate_routing_config(routing) when is_map(routing) do
    # Validate routing configuration structure
    valid_keys = [:read_preference, :write_targets, :consistency]
    invalid_keys = Map.keys(routing) -- valid_keys

    if invalid_keys != [] do
      {:error, {:invalid_routing_keys, invalid_keys}}
    else
      :ok
    end
  end

  defp validate_routing_config(_), do: {:error, :routing_must_be_map}

  defp validate_monitoring_config(nil), do: :ok

  defp validate_monitoring_config(monitoring) when is_map(monitoring) do
    # Validate monitoring configuration
    valid_keys = [:telemetry, :health_check_interval, :metrics_collection_interval]
    invalid_keys = Map.keys(monitoring) -- valid_keys

    if invalid_keys != [] do
      {:error, {:invalid_monitoring_keys, invalid_keys}}
    else
      :ok
    end
  end

  defp validate_monitoring_config(_), do: {:error, :monitoring_must_be_map}

  defp validate_timeouts_config(nil), do: :ok

  defp validate_timeouts_config(timeouts) when is_map(timeouts) do
    # Validate timeouts configuration
    valid_keys = [:default_timeout, :health_check_timeout, :migration_timeout]
    invalid_keys = Map.keys(timeouts) -- valid_keys

    if invalid_keys != [] do
      {:error, {:invalid_timeout_keys, invalid_keys}}
    else
      :ok
    end
  end

  defp validate_timeouts_config(_), do: {:error, :timeouts_must_be_map}

  defp validate_adapter_specific_config(adapter_module, opts) do
    # Try to validate adapter-specific configuration if the adapter supports it
    if function_exported?(adapter_module, :validate_config, 1) do
      case adapter_module.validate_config(opts) do
        :ok -> :ok
        {:error, reason} -> {:error, {:adapter_config_invalid, reason}}
      end
    else
      # If adapter doesn't provide validation, assume it's valid
      :ok
    end
  rescue
    exception ->
      Logger.warning(
        "Error validating adapter config for #{adapter_module}: #{inspect(exception)}"
      )

      # Don't fail validation for adapter-specific validation errors
      :ok
  end

  defp get_nested_value(map, [key]) when is_map(map) do
    case Map.get(map, key) do
      nil -> :error
      value -> {:ok, value}
    end
  end

  defp get_nested_value(map, [key | rest]) when is_map(map) do
    case Map.get(map, key) do
      nil -> :error
      nested_map when is_map(nested_map) -> get_nested_value(nested_map, rest)
      _ -> :error
    end
  end

  defp get_nested_value(_map, _path), do: :error

  defp update_nested_value(map, [key], value) when is_map(map) do
    {:ok, Map.put(map, key, value)}
  end

  defp update_nested_value(map, [key | rest], value) when is_map(map) do
    case Map.get(map, key) do
      nested_map when is_map(nested_map) ->
        case update_nested_value(nested_map, rest, value) do
          {:ok, updated_nested} -> {:ok, Map.put(map, key, updated_nested)}
          error -> error
        end

      nil ->
        # Create nested structure
        case create_nested_structure(rest, value) do
          {:ok, nested_structure} -> {:ok, Map.put(map, key, nested_structure)}
          error -> error
        end

      _ ->
        {:error, :cannot_update_non_map_value}
    end
  end

  defp update_nested_value(_map, _path, _value), do: {:error, :invalid_update_target}

  defp create_nested_structure([key], value) do
    {:ok, %{key => value}}
  end

  defp create_nested_structure([key | rest], value) do
    case create_nested_structure(rest, value) do
      {:ok, nested} -> {:ok, %{key => nested}}
      error -> error
    end
  end

  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, fn _key, left_val, right_val ->
      if is_map(left_val) and is_map(right_val) do
        deep_merge(left_val, right_val)
      else
        right_val
      end
    end)
  end

  defp deep_merge(_left, right), do: right
end
