defmodule PrismaticWeb.API.SecurityController do
  @moduledoc """
  Dynamic Security Configuration API

  Provides runtime-configurable security settings including CSP, CORS,
  and domain configuration. Eliminates hardcoded domain management.

  Endpoints:
  - GET /api/security/csp-config - Current CSP configuration
  - PUT /api/security/csp-config - Update CSP configuration
  - GET /api/security/domains - Current allowed domains
  - POST /api/security/domains/detect - Auto-detect current domain context
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Security.ContentSecurityPolicy
  alias PrismaticWeb.Security.DomainDetector

  @doc """
  GET /api/security/csp-config

  Returns current CSP configuration with all allowed domains and sources.
  """
  def get_csp_config(conn, _params) do
    config = ContentSecurityPolicy.get_current_config()

    json(conn, %{
      csp_header: config.header,
      allowed_domains: config.allowed_domains,
      script_sources: config.script_sources,
      style_sources: config.style_sources,
      connect_sources: config.connect_sources,
      last_updated: config.updated_at,
      environment: config.environment
    })
  end

  @doc """
  PUT /api/security/csp-config

  Updates CSP configuration with new domains or sources.
  """
  def update_csp_config(conn, %{"config" => config_params}) do
    # Convert string keys to atoms for ContentSecurityPolicy
    atomized_config =
      Enum.reduce(config_params, %{}, fn
        {"allowed_domains", v}, acc -> Map.put(acc, :allowed_domains, v)
        {"script_sources", v}, acc -> Map.put(acc, :script_sources, v)
        {"style_sources", v}, acc -> Map.put(acc, :style_sources, v)
        {"connect_sources", v}, acc -> Map.put(acc, :connect_sources, v)
        _other, acc -> acc
      end)

    case ContentSecurityPolicy.update_config(atomized_config) do
      {:ok, new_config} ->
        json(conn, %{
          success: true,
          allowed_domains: new_config.allowed_domains,
          message: "CSP configuration updated successfully"
        })

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          success: false,
          error: reason,
          message: "Failed to update CSP configuration"
        })
    end
  end

  @doc """
  GET /api/security/domains

  Lists all currently allowed domains across all CSP directives.
  """
  def get_domains(conn, _params) do
    domains = DomainDetector.get_allowed_domains()

    json(conn, %{
      primary_domain: domains.primary,
      allowed_domains: domains.all,
      detected_domains: domains.detected,
      environment: domains.environment,
      auto_detection_enabled: domains.auto_detection
    })
  end

  @doc """
  POST /api/security/domains/detect

  Auto-detects current deployment context and updates CSP accordingly.
  """
  def detect_domains(conn, _params) do
    case DomainDetector.detect_and_update() do
      {:ok, result} ->
        json(conn, %{
          success: true,
          detected_domains: result.new_domains,
          csp_updated: result.csp_updated,
          environment: result.environment,
          message: "Domain detection completed successfully"
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{
          success: false,
          error: reason,
          message: "Failed to detect domains"
        })
    end
  end

  @doc """
  GET /api/security/status

  Health check for security configuration system.
  """
  def get_status(conn, _params) do
    csp_health = ContentSecurityPolicy.health_check()
    detector_health = DomainDetector.health_check()

    status = %{
      csp_manager: %{
        status: csp_health.status,
        domain_count: Map.get(csp_health, :domain_count, 0),
        config_valid: Map.get(csp_health, :config_valid, false)
      },
      domain_detector: %{
        status: detector_health.status,
        environment: Map.get(detector_health, :environment)
      },
      config_valid: ContentSecurityPolicy.validate_current_config(),
      last_update: DateTime.to_iso8601(ContentSecurityPolicy.get_last_update())
    }

    json(conn, status)
  end
end
