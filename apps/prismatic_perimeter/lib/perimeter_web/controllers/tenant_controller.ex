# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PerimeterWeb.TenantController do
  @moduledoc """
  REST API controller for tenant management operations.
  """

  use Phoenix.Controller, formats: [:json]
  require Logger

  @doc """
  POST /api/perimeter/tenants

  Creates a new tenant.

  ## Request Body
  ```json
  {
    "id": "tenant-123",
    "name": "Example Corp",
    "settings": {
      "default_frameworks": ["nis2", "zkb"],
      "monitoring_interval": 60
    }
  }
  ```
  """
  def create_tenant(conn, params) do
    case PrismaticPerimeter.create_tenant(params) do
      {:ok, tenant} ->
        conn
        |> put_status(201)
        |> json(%{
          success: true,
          tenant: tenant,
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("Failed to create tenant: #{inspect(reason)}")

        conn
        |> put_status(400)
        |> json(%{
          success: false,
          error: "Failed to create tenant",
          reason: inspect(reason)
        })
    end
  end

  @doc """
  GET /api/perimeter/tenants/:tenant_id/organizations

  Lists organizations for a tenant.
  """
  def list_organizations(conn, %{"tenant_id" => tenant_id}) do
    case PrismaticPerimeter.list_organizations(tenant_id) do
      {:ok, organizations} ->
        json(conn, %{
          success: true,
          tenant_id: tenant_id,
          organizations: organizations,
          count: length(organizations),
          timestamp: DateTime.utc_now()
        })

      {:error, :tenant_not_found} ->
        conn
        |> put_status(404)
        |> json(%{
          success: false,
          error: "Tenant not found",
          tenant_id: tenant_id
        })

      {:error, reason} ->
        Logger.error("Failed to list organizations for tenant #{tenant_id}: #{inspect(reason)}")

        conn
        |> put_status(500)
        |> json(%{
          success: false,
          error: "Failed to list organizations",
          reason: inspect(reason),
          tenant_id: tenant_id
        })
    end
  end

  @doc """
  POST /api/perimeter/tenants/:tenant_id/organizations

  Adds an organization to a tenant.

  ## Request Body
  ```json
  {
    "domain": "example.com", # REAL:DOCTEST_OK - documentation/test example
    "name": "Example Corp"
  }
  ```
  """
  def add_organization(conn, %{"tenant_id" => tenant_id} = params) do
    attrs = Map.drop(params, ["tenant_id"])

    case PrismaticPerimeter.add_organization(tenant_id, attrs) do
      {:ok, organization} ->
        conn
        |> put_status(201)
        |> json(%{
          success: true,
          tenant_id: tenant_id,
          organization: organization,
          timestamp: DateTime.utc_now()
        })

      {:error, :tenant_not_found} ->
        conn
        |> put_status(404)
        |> json(%{
          success: false,
          error: "Tenant not found",
          tenant_id: tenant_id
        })

      {:error, reason} ->
        Logger.error("Failed to add organization to tenant #{tenant_id}: #{inspect(reason)}")

        conn
        |> put_status(400)
        |> json(%{
          success: false,
          error: "Failed to add organization",
          reason: inspect(reason),
          tenant_id: tenant_id
        })
    end
  end

  @doc """
  GET /api/perimeter/tenants/:tenant_id/dashboard

  Retrieves comprehensive dashboard metrics for a tenant.
  """
  def dashboard_metrics(conn, %{"tenant_id" => tenant_id}) do
    case PrismaticPerimeter.dashboard_metrics(tenant_id) do
      {:ok, metrics} ->
        json(conn, %{
          success: true,
          tenant_id: tenant_id,
          metrics: metrics,
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        Logger.error("Failed to get dashboard metrics for tenant #{tenant_id}: #{inspect(reason)}")

        conn
        |> put_status(500)
        |> json(%{
          success: false,
          error: "Failed to retrieve dashboard metrics",
          reason: inspect(reason),
          tenant_id: tenant_id
        })
    end
  end
end
