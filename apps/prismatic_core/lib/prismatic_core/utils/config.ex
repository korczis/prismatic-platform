defmodule PrismaticCore.Utils.Config do
  @moduledoc """
  Configuration utilities and management for the Prismatic Platform.

  This module provides centralized configuration management patterns,
  validation, and runtime configuration helpers used across all
  Prismatic applications.

  ## Features

  - Environment-specific configuration loading
  - Configuration validation and type checking
  - Runtime configuration updates
  - Configuration merging and inheritance
  - Secret management integration
  - Configuration change notifications

  ## Examples

      # Get configuration with defaults
      config = PrismaticCore.Utils.Config.get(:my_app, :database, %{
        pool_size: 10,
        timeout: 5000
      })

      # Validate configuration
      {:ok, validated} = PrismaticCore.Utils.Config.validate(:database, config, [
        {:pool_size, :integer, min: 1, max: 100},
        {:timeout, :integer, min: 1000}
      ])

      # Environment-specific configuration
      {:ok, config} = PrismaticCore.Utils.Config.load_env_config("database.yml")

  """

  require Logger

  @type config_key :: atom() | String.t()
  @type config_value :: any()
  @type config_spec :: {atom(), atom(), keyword()}
  @type validation_result :: {:ok, map()} | {:error, term()}

  @doc """
  Gets a configuration value with optional default.

  ## Parameters

    - `app` - Application name
    - `key` - Configuration key (can be nested using dot notation)
    - `default` - Default value if key is not found

  ## Returns

    - Configuration value or default

  ## Examples

      iex> PrismaticCore.Utils.Config.get(:prismatic_core, :cache_size, 1000)
      1000

      iex> PrismaticCore.Utils.Config.get(:my_app, "database.pool_size", 10)
      10

  """
  @spec get(atom(), config_key(), config_value()) :: config_value()
  def get(app, key, default \\ nil) when is_atom(app) do
    case get_nested(app, key) do
      nil -> default
      value -> value
    end
  end

  @doc """
  Gets a required configuration value, raising if not found.

  ## Parameters

    - `app` - Application name
    - `key` - Configuration key

  ## Returns

    - Configuration value

  ## Raises

    - `RuntimeError` if configuration is not found

  ## Examples

      iex> PrismaticCore.Utils.Config.get_required(:prismatic_core, :required_setting)
      ** (RuntimeError) Required configuration not found: prismatic_core.required_setting

  """
  @spec get_required(atom(), config_key()) :: config_value()
  def get_required(app, key) when is_atom(app) do
    case get_nested(app, key) do
      nil -> raise "Required configuration not found: #{app}.#{key}"
      value -> value
    end
  end

  @doc """
  Puts a configuration value at runtime.

  ## Parameters

    - `app` - Application name
    - `key` - Configuration key
    - `value` - Configuration value

  ## Returns

    - `:ok`

  ## Examples

      iex> PrismaticCore.Utils.Config.put(:my_app, :cache_size, 2000)
      :ok

  """
  @spec put(atom(), config_key(), config_value()) :: :ok
  def put(app, key, value) when is_atom(app) do
    current_config = Application.get_all_env(app) |> Enum.into(%{})
    new_config = put_nested(current_config, key, value)

    # Update each top-level key individually
    Enum.each(new_config, fn {k, v} ->
      Application.put_env(app, k, v)
    end)

    # Notify about configuration change (if PubSub is available)
    try do
      Phoenix.PubSub.broadcast(
        PrismaticCore.PubSub,
        "config_changes",
        {:config_changed, app, key, value}
      )
    rescue
      ArgumentError -> :ok  # PubSub not running (e.g., in tests)
    end

    :ok
  end

  @doc """
  Validates configuration against a specification.

  ## Parameters

    - `context` - Context name for error messages
    - `config` - Configuration map to validate
    - `spec` - List of validation specifications

  ## Returns

    - `{:ok, validated_config}` or `{:error, reasons}`

  ## Examples

      config = %{pool_size: 10, timeout: 5000}
      spec = [
        {:pool_size, :integer, min: 1, max: 100},
        {:timeout, :integer, min: 1000}
      ]

      {:ok, validated} = PrismaticCore.Utils.Config.validate(:database, config, spec)

  """
  @spec validate(atom(), map(), [config_spec()]) :: validation_result()
  @doc """
  Executes validate.

    iex> PrismaticCore.Utils.Config.validate(arg_1, %{}, arg_1)
    result

    iex> PrismaticCore.Utils.Config.validate(arg_2, %{}, arg_2)
    result

    iex> PrismaticCore.Utils.Config.validate(arg_3, %{}, arg_3)
    result
  """
  def validate(context, config, spec) when is_atom(context) and is_map(config) and is_list(spec) do
    case validate_fields(config, spec, []) do
      [] -> {:ok, config}
      errors -> {:error, {context, errors}}
    end
  end

  @doc """
  Loads configuration from environment variables.

  ## Parameters

    - `prefix` - Environment variable prefix
    - `mappings` - Map of config keys to environment variable names

  ## Returns

    - Map of configuration values

  ## Examples

      mappings = %{
        database_url: "DATABASE_URL",
        redis_url: "REDIS_URL",
        secret_key: "SECRET_KEY_BASE"
      }

      config = PrismaticCore.Utils.Config.from_env("MYAPP", mappings)

  """
  @spec from_env(String.t(), map()) :: map()
  @doc """
  Creates from env given prefix and given mappings.

    iex> PrismaticCore.Utils.Config.from_env(make_ref(), %{})
    created_value

    iex> PrismaticCore.Utils.Config.from_env(make_ref(), %{})
    created_value

    iex> PrismaticCore.Utils.Config.from_env(make_ref(), %{})
    created_value
  """
  def from_env(prefix, mappings) when is_binary(prefix) and is_map(mappings) do
    mappings
    |> Enum.reduce(%{}, fn {config_key, env_var}, acc ->
      full_env_var = "#{prefix}_#{env_var}"

      case System.get_env(full_env_var) do
        nil -> acc
        value -> Map.put(acc, config_key, parse_env_value(value))
      end
    end)
  end

  @doc """
  Merges configuration maps with deep merging support.

  ## Parameters

    - `base` - Base configuration map
    - `override` - Override configuration map

  ## Returns

    - Merged configuration map

  ## Examples

      base = %{database: %{pool_size: 10, timeout: 5000}}
      override = %{database: %{pool_size: 20}}

      merged = PrismaticCore.Utils.Config.merge(base, override)
      # => %{database: %{pool_size: 20, timeout: 5000}}

  """
  @spec merge(map(), map()) :: map()
  @doc """
  Executes merge.

    iex> PrismaticCore.Utils.Config.merge(arg_1, "id_1")
    result

    iex> PrismaticCore.Utils.Config.merge(arg_2, "id_2")
    result

    iex> PrismaticCore.Utils.Config.merge(arg_3, "id_3")
    result
  """
  def merge(base, override) when is_map(base) and is_map(override) do
    Map.merge(base, override, fn
      _key, v1, v2 when is_map(v1) and is_map(v2) ->
        merge(v1, v2)

      _key, _v1, v2 ->
        v2
    end)
  end

  @doc """
  Gets the current environment (dev, test, prod).

  ## Returns

    - Environment atom

  ## Examples

      iex> env = PrismaticCore.Utils.Config.env()
      iex> is_atom(env)
      true

  """
  @spec env() :: atom()
  def env do
    Application.get_env(:prismatic_core, :environment, Mix.env())
  end

  @doc """
  Checks if running in a specific environment.

  ## Parameters

    - `environment` - Environment to check

  ## Returns

    - Boolean

  ## Examples

      iex> is_boolean(PrismaticCore.Utils.Config.env?(:test))
      true

  """
  @spec env?(atom()) :: boolean()
  def env?(environment) when is_atom(environment) do
    env() == environment
  end

  @doc """
  Subscribes to configuration change notifications.

  ## Parameters

    - `subscriber_pid` - Process to receive notifications

  ## Returns

    - `:ok`

  ## Examples

      PrismaticCore.Utils.Config.subscribe_to_changes(self())

      # Will receive messages like:
      # {:config_changed, :my_app, :cache_size, 2000}

  """
  @spec subscribe_to_changes(pid()) :: :ok
  @doc """
  Subscribes to changes given subscriber pid.

    iex> PrismaticCore.Utils.Config.subscribe_to_changes("id_1")
    result

    iex> PrismaticCore.Utils.Config.subscribe_to_changes("id_2")
    result

    iex> PrismaticCore.Utils.Config.subscribe_to_changes("id_3")
    result
  """
  def subscribe_to_changes(subscriber_pid) when is_pid(subscriber_pid) do
    Phoenix.PubSub.subscribe(PrismaticCore.PubSub, "config_changes")
  end

  # Private helper functions

  defp get_nested(app, key) when is_binary(key) do
    keys = String.split(key, ".") |> Enum.map(&String.to_existing_atom/1)

    case keys do
      # Single key - use Application.get_env directly
      [single_key] ->
        Application.get_env(app, single_key)

      # Nested keys - use get_in on converted map
      _nested_keys ->
        config = Application.get_all_env(app) |> Enum.into(%{})
        get_in(config, keys)
    end
  rescue
    ArgumentError -> nil
  end

  defp get_nested(app, key) when is_atom(key) do
    Application.get_env(app, key)
  end

  defp put_nested(config, key, value) when is_binary(key) do
    keys = String.split(key, ".") |> Enum.map(&String.to_existing_atom/1)
    put_in(config, keys, value)
  rescue
    ArgumentError -> config
  end

  defp put_nested(config, key, value) when is_atom(key) do
    Map.put(config, key, value)
  end

  defp validate_fields(_config, [], errors), do: Enum.reverse(errors)

  defp validate_fields(config, [{field, type, opts} | rest], errors) do
    case Map.get(config, field) do
      nil ->
        if Keyword.get(opts, :required, true) do
          validate_fields(config, rest, [{field, "is required"} | errors])
        else
          validate_fields(config, rest, errors)
        end

      value ->
        case validate_type(value, type, opts) do
          :ok -> validate_fields(config, rest, errors)
          {:error, reason} -> validate_fields(config, rest, [{field, reason} | errors])
        end
    end
  end

  defp validate_type(value, :integer, opts) when is_integer(value) do
    validate_range(value, opts)
  end

  defp validate_type(value, :string, opts) when is_binary(value) do
    validate_string_length(value, opts)
  end

  defp validate_type(value, :boolean, _opts) when is_boolean(value) do
    :ok
  end

  defp validate_type(value, :atom, _opts) when is_atom(value) do
    :ok
  end

  defp validate_type(_value, type, _opts) do
    {:error, "must be of type #{type}"}
  end

  defp validate_range(value, opts) do
    min = Keyword.get(opts, :min)
    max = Keyword.get(opts, :max)

    cond do
      min && value < min -> {:error, "must be at least #{min}"}
      max && value > max -> {:error, "must be at most #{max}"}
      true -> :ok
    end
  end

  defp validate_string_length(value, opts) do
    min_length = Keyword.get(opts, :min_length)
    max_length = Keyword.get(opts, :max_length)
    length = String.length(value)

    cond do
      min_length && length < min_length -> {:error, "must be at least #{min_length} characters"}
      max_length && length > max_length -> {:error, "must be at most #{max_length} characters"}
      true -> :ok
    end
  end

  defp parse_env_value(value) do
    cond do
      value == "true" -> true
      value == "false" -> false
      value == "nil" -> nil
      String.match?(value, ~r/^\d+$/) -> String.to_integer(value)
      String.match?(value, ~r/^\d+\.\d+$/) -> String.to_float(value)
      true -> value
    end
  end
end
