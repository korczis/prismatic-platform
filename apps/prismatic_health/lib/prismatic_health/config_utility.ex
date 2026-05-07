defmodule PrismaticHealth.ConfigUtility do
  @moduledoc """
  Configuration utility functions for PrismaticHealth.

  Stateless utility functions for configuration management. Used internally
  by PrismaticHealth.Config GenServer and available for direct use.

  Provides environment-specific configuration with sensible defaults,
  validation, and runtime adaptation. Supports configuration from:
  - Application config
  - Environment variables
  - Runtime options
  - Default fallbacks

  ## Configuration Structure

      %{
        check_timeout: 5_000,
        circuit_breaker: %{
          failure_threshold: 5,
          reset_timeout: 30_000,
          success_threshold: 3
        },
        checkers: %{
          memory: %{enabled: true, warning_threshold: 80, critical_threshold: 95},
          disk_space: %{enabled: true, warning_threshold: 85, critical_threshold: 95},
          database: %{enabled: true, timeout: 3_000},
          redis: %{enabled: true, timeout: 2_000},
          external_apis: %{enabled: true, timeout: 10_000}
        },
        telemetry: %{
          enabled: true,
          log_level: :info,
          include_metadata: true
        }
      }

  ## Environment Variables

  Configuration can be overridden via environment variables:
  - `PRISMATIC_HEALTH_CHECK_TIMEOUT` - Default check timeout (ms)
  - `PRISMATIC_HEALTH_CIRCUIT_BREAKER_FAILURES` - Circuit breaker failure threshold
  - `PRISMATIC_HEALTH_CIRCUIT_BREAKER_TIMEOUT` - Circuit breaker reset timeout (ms)
  - `PRISMATIC_HEALTH_TELEMETRY_LEVEL` - Telemetry logging level
  """

  require Logger

  @type config :: map()
  @type config_key :: atom() | [atom()]

  @default_config %{
    check_timeout: 5_000,
    parallel_checks: true,
    max_concurrent_checks: 10,
    circuit_breaker: %{
      failure_threshold: 5,
      reset_timeout: 30_000,
      success_threshold: 3,
      timeout: 5_000
    },
    checkers: %{
      memory: %{
        enabled: true,
        warning_threshold: 80.0,
        critical_threshold: 95.0,
        check_interval: 30_000
      },
      disk_space: %{
        enabled: true,
        warning_threshold: 85.0,
        critical_threshold: 95.0,
        paths: ["/", "/tmp"],
        check_interval: 60_000
      },
      database: %{
        enabled: true,
        timeout: 3_000,
        check_interval: 30_000,
        max_connections: 5,
        query_timeout: 1_000
      },
      redis: %{
        enabled: true,
        timeout: 2_000,
        check_interval: 30_000,
        max_connections: 3
      },
      external_apis: %{
        enabled: true,
        timeout: 10_000,
        check_interval: 120_000,
        endpoints: []
      }
    },
    telemetry: %{
      enabled: true,
      log_level: :info,
      include_metadata: true,
      emit_metrics: true,
      handlers: [:logger, :prometheus]
    },
    environment: %{
      auto_detect: true,
      type: :auto,  # :development, :test, :staging, :production, :auto
      adapters: []
    }
  }

  @env_variable_mappings %{
    "PRISMATIC_HEALTH_CHECK_TIMEOUT" => [:check_timeout, :integer],
    "PRISMATIC_HEALTH_PARALLEL_CHECKS" => [:parallel_checks, :boolean],
    "PRISMATIC_HEALTH_MAX_CONCURRENT" => [:max_concurrent_checks, :integer],
    "PRISMATIC_HEALTH_CB_FAILURES" => [:circuit_breaker, :failure_threshold, :integer],
    "PRISMATIC_HEALTH_CB_TIMEOUT" => [:circuit_breaker, :reset_timeout, :integer],
    "PRISMATIC_HEALTH_CB_SUCCESS" => [:circuit_breaker, :success_threshold, :integer],
    "PRISMATIC_HEALTH_TELEMETRY_LEVEL" => [:telemetry, :log_level, :atom],
    "PRISMATIC_HEALTH_TELEMETRY_ENABLED" => [:telemetry, :enabled, :boolean],
    "PRISMATIC_HEALTH_ENVIRONMENT" => [:environment, :type, :atom]
  }

  ## Public API

  @doc """
  Load configuration from various sources.

  Priority order (highest to lowest):
  1. Runtime options
  2. Environment variables
  3. Application config
  4. Default config

  ## Examples

      iex> Config.load()
      %{check_timeout: 5000, ...}

      iex> Config.load(check_timeout: 10_000)
      %{check_timeout: 10000, ...}
  """
  @spec load(keyword()) :: config()
  def load(runtime_opts \\ []) do
    @default_config
    |> merge_application_config()
    |> merge_environment_variables()
    |> merge_runtime_options(runtime_opts)
    |> adapt_to_environment()
    |> validate_config()
  end

  @doc """
  Get a specific configuration value by key path.

  ## Examples

      iex> Config.get(config, :check_timeout)
      5000

      iex> Config.get(config, [:circuit_breaker, :failure_threshold])
      5

      iex> Config.get(config, [:missing, :key], :default)
      :default
  """
  @spec get(config(), config_key(), term()) :: term()
  def get(config, key, default \\ nil)

  def get(config, key, default) when is_atom(key) do
    Map.get(config, key, default)
  end

  def get(config, [key], default) do
    get(config, key, default)
  end

  def get(config, [key | rest], default) do
    case Map.get(config, key) do
      nil -> default
      nested_config when is_map(nested_config) -> get(nested_config, rest, default)
      _ -> default
    end
  end

  @doc """
  Update configuration at runtime.
  """
  @spec update(config(), config_key(), term()) :: config()
  def update(config, key, value) when is_atom(key) do
    Map.put(config, key, value)
  end

  def update(config, [key], value) do
    update(config, key, value)
  end

  def update(config, [key | rest], value) do
    nested = Map.get(config, key, %{})
    updated_nested = update(nested, rest, value)
    Map.put(config, key, updated_nested)
  end

  @doc """
  Validate configuration structure and values.
  """
  @spec validate(config()) :: {:ok, config()} | {:error, term()}
  def validate(config) do
    try do
      validated_config = validate_config(config)
      {:ok, validated_config}
    rescue
      error ->
        {:error, Exception.message(error)}
    catch
      kind, error ->
        {:error, {kind, error}}
    end
  end

  @doc """
  Get environment-specific defaults.
  """
  @spec environment_defaults(atom()) :: config()
  def environment_defaults(env) do
    case env do
      :test ->
        %{
          check_timeout: 1_000,
          circuit_breaker: %{failure_threshold: 2, reset_timeout: 5_000},
          telemetry: %{log_level: :warning},
          checkers: %{
            memory: %{enabled: false},
            disk_space: %{enabled: false},
            database: %{enabled: false},
            redis: %{enabled: false},
            external_apis: %{enabled: false}
          }
        }

      :development ->
        %{
          check_timeout: 10_000,
          telemetry: %{log_level: :debug},
          checkers: %{
            external_apis: %{check_interval: 300_000}  # Less frequent in dev
          }
        }

      :production ->
        %{
          check_timeout: 3_000,
          circuit_breaker: %{failure_threshold: 3, reset_timeout: 60_000},
          telemetry: %{log_level: :info},
          checkers: %{
            memory: %{warning_threshold: 85.0, critical_threshold: 95.0},
            disk_space: %{warning_threshold: 90.0, critical_threshold: 98.0}
          }
        }

      :staging ->
        %{
          check_timeout: 4_000,
          telemetry: %{log_level: :info}
        }

      _ ->
        %{}
    end
  end

  @doc """
  Detect current environment.
  """
  @spec detect_environment() :: atom()
  def detect_environment do
    cond do
      System.get_env("MIX_ENV") == "test" -> :test
      System.get_env("MIX_ENV") == "prod" -> :production
      System.get_env("MIX_ENV") == "staging" -> :staging
      System.get_env("MIX_ENV") == "dev" -> :development
      System.get_env("NODE_ENV") == "production" -> :production
      System.get_env("NODE_ENV") == "test" -> :test
      System.get_env("RAILS_ENV") == "production" -> :production
      System.get_env("RAILS_ENV") == "test" -> :test
      File.exists?("/.dockerenv") -> :production
      true -> :development
    end
  end

  ## Private Implementation

  defp merge_application_config(config) do
    app_config = Application.get_env(:prismatic_health, :config, %{})
    deep_merge(config, app_config)
  end

  defp merge_environment_variables(config) do
    Enum.reduce(@env_variable_mappings, config, fn {env_var, path_and_type}, acc ->
      case System.get_env(env_var) do
        nil ->
          acc

        value ->
          {path, type} = case path_and_type do
            [single_key, type] -> {single_key, type}
            path_list when is_list(path_list) -> {Enum.drop(path_list, -1), List.last(path_list)}
          end

          case parse_env_value(value, type) do
            {:ok, parsed_value} -> update(acc, path, parsed_value)
            {:error, _reason} -> acc
          end
      end
    end)
  end

  defp merge_runtime_options(config, opts) do
    opts_map = Enum.into(opts, %{})
    deep_merge(config, opts_map)
  end

  defp adapt_to_environment(config) do
    env = get(config, [:environment, :type], :auto)

    actual_env = if env == :auto do
      detect_environment()
    else
      env
    end

    env_defaults = environment_defaults(actual_env)
    base_config = deep_merge(config, env_defaults)

    base_config
    |> update([:environment, :type], actual_env)
    |> update([:environment, :detected_at], DateTime.utc_now())
  end

  defp validate_config(config) do
    config
    |> validate_timeouts()
    |> validate_thresholds()
    |> validate_circuit_breaker()
    |> validate_checkers()
    |> validate_telemetry()
  end

  defp validate_timeouts(config) do
    check_timeout = get(config, :check_timeout)
    unless is_integer(check_timeout) and check_timeout > 0 do
      raise ArgumentError, "check_timeout must be a positive integer, got: #{inspect(check_timeout)}"
    end

    max_concurrent = get(config, :max_concurrent_checks)
    unless is_integer(max_concurrent) and max_concurrent > 0 do
      raise ArgumentError, "max_concurrent_checks must be a positive integer, got: #{inspect(max_concurrent)}"
    end

    config
  end

  defp validate_thresholds(config) do
    checkers = get(config, :checkers, %{})

    Enum.each(checkers, fn {checker_name, checker_config} ->
      warning = Map.get(checker_config, :warning_threshold)
      critical = Map.get(checker_config, :critical_threshold)

      if warning && critical do
        unless is_number(warning) and is_number(critical) and warning <= critical do
          raise ArgumentError,
            "Invalid thresholds for #{checker_name}: warning=#{warning}, critical=#{critical}"
        end
      end
    end)

    config
  end

  defp validate_circuit_breaker(config) do
    cb_config = get(config, :circuit_breaker, %{})

    Enum.each([:failure_threshold, :reset_timeout, :success_threshold], fn key ->
      value = Map.get(cb_config, key)
      unless is_integer(value) and value > 0 do
        raise ArgumentError, "circuit_breaker.#{key} must be a positive integer, got: #{inspect(value)}"
      end
    end)

    config
  end

  defp validate_checkers(config) do
    checkers = get(config, :checkers, %{})

    Enum.each(checkers, fn {checker_name, checker_config} ->
      unless is_map(checker_config) do
        raise ArgumentError, "Checker config for #{checker_name} must be a map"
      end

      enabled = Map.get(checker_config, :enabled, true)
      unless is_boolean(enabled) do
        raise ArgumentError, "Checker #{checker_name}.enabled must be boolean"
      end
    end)

    config
  end

  defp validate_telemetry(config) do
    telemetry = get(config, :telemetry, %{})

    log_level = Map.get(telemetry, :log_level)
    valid_levels = [:emergency, :alert, :critical, :error, :warning, :notice, :info, :debug]
    unless log_level in valid_levels do
      raise ArgumentError, "telemetry.log_level must be one of #{inspect(valid_levels)}"
    end

    config
  end

  defp parse_env_value(value, type) do
    try do
      parsed = case type do
        :integer ->
          String.to_integer(value)

        :float ->
          String.to_float(value)

        :boolean ->
          case String.downcase(value) do
            v when v in ["true", "1", "yes", "on"] -> true
            v when v in ["false", "0", "no", "off"] -> false
            _ -> raise ArgumentError, "Invalid boolean value: #{value}"
          end

        :atom ->
          String.to_existing_atom(value)

        :string ->
          value

        _ ->
          value
      end

      {:ok, parsed}
    rescue
      _error ->
        {:error, :parse_failed}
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
