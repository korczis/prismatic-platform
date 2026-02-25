defmodule PerimeterWeb.Router do
  @moduledoc """
  Router for Prismatic Perimeter standalone web server.

  Provides Swagger UI and API endpoints for External Attack Surface Management.
  """

  use Phoenix.Router
  import Plug.Conn
  import Phoenix.Controller

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
  end

  # Health check endpoint
  scope "/", PerimeterWeb do
    pipe_through :api

    get "/health", HealthController, :index
  end

  # Swagger UI documentation
  scope "/api/perimeter" do
    pipe_through :browser

    get "/docs", PerimeterWeb.DocsController, :index
  end

  # Main API endpoints
  scope "/api/perimeter" do
    pipe_through :api

    # OpenAPI spec endpoint
    get "/openapi.json", PerimeterWeb.OpenAPIController, :spec

    # Discovery endpoints
    post "/discover", PerimeterWeb.DiscoveryController, :discover
    get "/attack-surface/:domain", PerimeterWeb.DiscoveryController, :get_attack_surface
    post "/discover-certificates", PerimeterWeb.DiscoveryController, :discover_certificates
    post "/analyze-certificate", PerimeterWeb.DiscoveryController, :analyze_certificate

    # Monitoring endpoints
    post "/monitoring/start", PerimeterWeb.MonitoringController, :start_monitoring
    delete "/monitoring/:monitor_id", PerimeterWeb.MonitoringController, :stop_monitoring
    get "/monitoring/:monitor_id", PerimeterWeb.MonitoringController, :get_monitoring_status

    # Risk assessment endpoints
    post "/risk/assess", PerimeterWeb.RiskController, :assess_risk
    get "/security-rating/:domain", PerimeterWeb.RiskController, :security_rating

    # Compliance endpoints
    post "/compliance/assess", PerimeterWeb.ComplianceController, :assess_compliance
    get "/compliance/nis2/:domain", PerimeterWeb.ComplianceController, :nis2_compliance
    get "/compliance/zkb/:domain", PerimeterWeb.ComplianceController, :zkb_compliance

    # Threat intelligence endpoints
    get "/threat-intelligence/:domain", PerimeterWeb.ThreatIntelligenceController, :threat_intelligence

    # Tenant management endpoints
    post "/tenants", PerimeterWeb.TenantController, :create_tenant
    get "/tenants/:tenant_id/organizations", PerimeterWeb.TenantController, :list_organizations
    post "/tenants/:tenant_id/organizations", PerimeterWeb.TenantController, :add_organization
    get "/tenants/:tenant_id/dashboard", PerimeterWeb.TenantController, :dashboard_metrics
  end
end
