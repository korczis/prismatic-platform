defmodule Prismatic.Config do
  @moduledoc """
  Centralized configuration management for Prismatic platform.

  Provides a single point of configuration for URLs, ports, timeouts, and other
  application settings that were previously hardcoded throughout the codebase.

  ## Usage

  Instead of hardcoding values:
  ```
  # DON'T DO THIS
  url = "http://localhost:4000/api/endpoint"
  timeout = 30_000
  ```

  Use centralized configuration:
  ```
  # DO THIS
  url = Prismatic.Config.get_api_url("/endpoint")
  timeout = Prismatic.Config.get(:default_timeout)
  ```

  ## Environment Variables

  Many settings can be overridden via environment variables:
  - `PRISMATIC_HOST` - Override default host (default: localhost)
  - `PRISMATIC_PORT` - Override default port (default: 4000)
  - `PRISMATIC_API_TIMEOUT` - Override API timeout (default: 30_000ms)
  - `PRISMATIC_TEST_PORT` - Override test server port (default: 4001)
  """

  @doc """
  Get configuration value by key.

  ## Examples

      iex> Prismatic.Config.get(:default_timeout)
      30000

      iex> Prismatic.Config.get(:unknown_key, "default")
      "default"
  """
  @spec get(atom(), any()) :: any()
  def get(key, default \\ nil) do
    case key do
      :host ->
        System.get_env("PRISMATIC_HOST", "localhost")

      :port ->
        System.get_env("PRISMATIC_PORT", "4000") |> String.to_integer()

      :test_port ->
        System.get_env("PRISMATIC_TEST_PORT", "4001") |> String.to_integer()

      :meilisearch_port ->
        System.get_env("MEILISEARCH_PORT", "7700") |> String.to_integer()

      :postgres_port ->
        System.get_env("POSTGRES_PORT", "5432") |> String.to_integer()

      :redis_port ->
        System.get_env("REDIS_PORT", "6379") |> String.to_integer()

      :default_timeout ->
        System.get_env("PRISMATIC_API_TIMEOUT", "30000") |> String.to_integer()

      :slow_timeout ->
        System.get_env("PRISMATIC_SLOW_TIMEOUT", "120000") |> String.to_integer()

      :health_check_timeout ->
        System.get_env("PRISMATIC_HEALTH_TIMEOUT", "5000") |> String.to_integer()

      _ ->
        default
    end
  end

  @doc """
  Get base URL for the application.

  ## Examples

      iex> Prismatic.Config.get_base_url()
      "http://localhost:4000"

      iex> Prismatic.Config.get_base_url(:https)
      "https://localhost:4000"
  """
  @spec get_base_url(atom()) :: String.t()
  def get_base_url(scheme \\ :http) do
    host = get(:host)
    port = get(:port)
    "#{scheme}://#{host}:#{port}"
  end

  @doc """
  Get API URL with optional path.

  ## Examples

      iex> Prismatic.Config.get_api_url()
      "http://localhost:4000/api"

      iex> Prismatic.Config.get_api_url("/endpoint")
      "http://localhost:4000/api/endpoint"
  """
  @spec get_api_url(String.t()) :: String.t()
  def get_api_url(path \\ "") do
    base_url = get_base_url()
    "#{base_url}/api#{path}"
  end

  @doc """
  Get test server URL for testing.

  ## Examples

      iex> Prismatic.Config.get_test_url()
      "http://localhost:4001"

      iex> Prismatic.Config.get_test_url("/success")
      "http://localhost:4001/success"
  """
  @spec get_test_url(String.t()) :: String.t()
  def get_test_url(path \\ "") do
    host = get(:host)
    port = get(:test_port)
    "http://#{host}:#{port}#{path}"
  end

  @doc """
  Get service URL for external services.

  ## Examples

      iex> Prismatic.Config.get_service_url(:meilisearch)
      "http://localhost:7700"

      iex> Prismatic.Config.get_service_url(:postgres)
      "postgres://localhost:5432"
  """
  @spec get_service_url(atom()) :: String.t()
  def get_service_url(service) do
    host = get(:host)

    case service do
      :meilisearch ->
        port = get(:meilisearch_port)
        "http://#{host}:#{port}"

      :redis ->
        port = get(:redis_port)
        "redis://#{host}:#{port}"

      :postgres ->
        port = get(:postgres_port)
        "postgres://#{host}:#{port}"

      _ ->
        raise ArgumentError, "Unknown service: #{inspect(service)}"
    end
  end

  @doc """
  Get timeout configuration for different operations.

  ## Examples

      iex> Prismatic.Config.get_timeout(:default)
      30000

      iex> Prismatic.Config.get_timeout(:slow)
      120000
  """
  @spec get_timeout(atom()) :: integer()
  def get_timeout(type) do
    case type do
      :default -> get(:default_timeout)
      :slow -> get(:slow_timeout)
      :health_check -> get(:health_check_timeout)
      _ -> get(:default_timeout)
    end
  end

  @doc """
  Check if running in test environment.
  """
  @spec test_env?() :: boolean()
  def test_env? do
    (Application.get_env(:prismatic, :environment) || Application.get_env(:prismatic, :env)) ==
      :test
  end

  @doc """
  Check if running in production environment.
  """
  @spec prod_env?() :: boolean()
  def prod_env? do
    (Application.get_env(:prismatic, :environment) || Application.get_env(:prismatic, :env, :prod)) ==
      :prod
  end

  @doc """
  Check if running in development environment.
  """
  @spec dev_env?() :: boolean()
  def dev_env? do
    (Application.get_env(:prismatic, :environment) || Application.get_env(:prismatic, :env)) ==
      :dev
  end
end
