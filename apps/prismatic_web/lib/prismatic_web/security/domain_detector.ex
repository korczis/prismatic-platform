defmodule PrismaticWeb.Security.DomainDetector do
  @moduledoc """
  Automatic Domain Detection for CSP Configuration

  Detects current deployment environment and automatically configures
  appropriate domains for CSP headers. Eliminates manual configuration
  for different deployment targets.

  Detection Methods:
  - Environment variables (PHX_HOST, FLY_APP_NAME, etc.)
  - HTTP request analysis
  - DNS resolution
  - Platform-specific detection (Fly.io, Render, Heroku)

  Supported Platforms:
  - Fly.io ({FLY_APP_NAME}.fly.dev)
  - Custom domains (PHX_HOST)
  - Local development (localhost:4000)
  - Testing (localhost:4002)
  """

  require Logger
  alias PrismaticWeb.Security.ContentSecurityPolicy

  @doc """
  Detect current environment and return domain configuration.
  """
  def detect_current_environment do
    environment = detect_environment()
    domains = detect_domains(environment)
    detected_hosts = detect_runtime_hosts()

    {:ok,
     %{
       environment: environment,
       domains: domains,
       detected_hosts: detected_hosts,
       platform: detect_platform(),
       timestamp: DateTime.utc_now()
     }}
  end

  @doc """
  Detect domains and automatically update CSP configuration.
  """
  def detect_and_update do
    {:ok, result} = detect_current_environment()

    case ContentSecurityPolicy.update_config(%{allowed_domains: result.domains ++ result.detected_hosts}) do
      {:ok, updated_config} ->
        {:ok,
         %{
           detected: result,
           csp_updated: true,
           environment: result.environment,
           new_domains: updated_config.allowed_domains
         }}

      {:error, reason} ->
        {:error, "Failed to update CSP: #{reason}"}
    end
  end

  @doc """
  Get currently allowed domains from CSP configuration.
  """
  def get_allowed_domains do
    config = ContentSecurityPolicy.get_current_config()

    %{
      primary: config.primary_domain,
      all: config.allowed_domains,
      detected: detect_runtime_hosts(),
      environment: config.environment,
      auto_detection: auto_detection_enabled?()
    }
  end

  @doc """
  Health check for domain detector.
  """
  def health_check do
    try do
      {:ok, result} = detect_current_environment()

      %{
        status: :healthy,
        environment: result.environment,
        platform: result.platform,
        domain_count: length(result.domains),
        detection_methods: available_detection_methods(),
        last_detection: result.timestamp
      }
    catch
      _type, reason ->
        %{
          status: :unhealthy,
          error: inspect(reason),
          available_methods: available_detection_methods()
        }
    end
  end

  ## Private Detection Functions

  defp detect_environment do
    phx_host = System.get_env("PHX_HOST")

    cond do
      System.get_env("FLY_APP_NAME") -> :fly_production
      System.get_env("RENDER_SERVICE_NAME") -> :render_production
      System.get_env("HEROKU_APP_NAME") -> :heroku_production
      is_binary(phx_host) and phx_host =~ "prismatic-reality.com" -> :custom_production
      System.get_env("MIX_ENV") == "prod" -> :production
      System.get_env("MIX_ENV") == "test" -> :test
      true -> :development
    end
  end

  defp detect_platform do
    cond do
      System.get_env("FLY_APP_NAME") -> :fly_io
      System.get_env("RENDER_SERVICE_NAME") -> :render
      System.get_env("HEROKU_APP_NAME") -> :heroku
      System.get_env("PHX_HOST") -> :custom
      true -> :local
    end
  end

  defp detect_domains(environment) do
    case environment do
      env when env in [:fly_production, :production] ->
        [
          detect_fly_domain(),
          System.get_env("PHX_HOST")
        ]
        |> Enum.filter(&(&1 != nil))
        |> Enum.uniq()

      :custom_production ->
        [
          System.get_env("PHX_HOST", "prismatic-reality.com"),
          "prismatic-reality.com"
        ]

      :render_production ->
        [
          detect_render_domain(),
          System.get_env("PHX_HOST", "prismatic-reality.com")
        ]
        |> Enum.filter(&(&1 != nil))

      :heroku_production ->
        [
          detect_heroku_domain(),
          System.get_env("PHX_HOST", "prismatic-reality.com")
        ]
        |> Enum.filter(&(&1 != nil))

      :test ->
        ["localhost:4002", "127.0.0.1:4002"]

      _ ->
        ["localhost:4000", "127.0.0.1:4000"]
    end
  end

  defp detect_runtime_hosts do
    hosts = []

    # Try to detect from current HTTP requests (if available)
    hosts = hosts ++ detect_from_requests()

    # Add environment-based detection
    hosts = hosts ++ detect_from_environment()

    # Add DNS-based detection
    hosts = hosts ++ detect_from_dns()

    hosts
    |> Enum.filter(&(&1 != nil))
    |> Enum.uniq()
  end

  defp detect_fly_domain do
    app_name = System.get_env("FLY_APP_NAME")
    if app_name, do: "#{app_name}.fly.dev", else: nil
  end

  defp detect_render_domain do
    service_name = System.get_env("RENDER_SERVICE_NAME")
    if service_name, do: "#{service_name}.onrender.com", else: nil
  end

  defp detect_heroku_domain do
    app_name = System.get_env("HEROKU_APP_NAME")
    if app_name, do: "#{app_name}.herokuapp.com", else: nil
  end

  defp detect_from_requests do
    # This would analyze recent HTTP requests to determine accessed domains
    # For now, return empty list - could be enhanced with request tracking
    []
  end

  defp detect_from_environment do
    # Check various environment variables that might contain domain info
    env_vars = [
      "PUBLIC_URL",
      "DOMAIN",
      "BASE_URL",
      "APP_URL",
      "CANONICAL_HOST"
    ]

    for env_var <- env_vars, url <- [System.get_env(env_var)], url != nil do
      extract_host_from_url(url)
    end
    |> Enum.filter(&(&1 != nil))
  end

  defp detect_from_dns do
    # Could implement reverse DNS lookup for current IP
    # For now, return empty list
    []
  end

  defp extract_host_from_url(url) when is_binary(url) do
    case URI.parse(url) do
      %URI{host: host, port: nil} when host != nil -> host
      %URI{host: host, port: port} when host != nil -> "#{host}:#{port}"
      _ -> nil
    end
  end

  defp extract_host_from_url(_), do: nil

  defp auto_detection_enabled? do
    # Could be configurable via environment or application config
    System.get_env("CSP_AUTO_DETECTION", "true") == "true"
  end

  defp available_detection_methods do
    methods = []

    methods =
      if System.get_env("FLY_APP_NAME"),
        do: ["fly_io" | methods],
        else: methods

    methods =
      if System.get_env("RENDER_SERVICE_NAME"),
        do: ["render" | methods],
        else: methods

    methods =
      if System.get_env("HEROKU_APP_NAME"),
        do: ["heroku" | methods],
        else: methods

    methods =
      if System.get_env("PHX_HOST"),
        do: ["environment" | methods],
        else: methods

    if length(methods) == 0,
      do: ["local"],
      else: methods
  end
end