defmodule PrismaticIrPvmWebWeb.Router do
  use PrismaticIrPvmWebWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PrismaticIrPvmWebWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :assign_tenant_id
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", PrismaticIrPvmWebWeb do
    pipe_through :browser

    get "/", PageController, :home

    live "/workflows", WorkflowLive.Index, :index
    live "/workflows/new", WorkflowLive.New, :new
    live "/workflows/:id", WorkflowLive.Show, :show
    live "/workflows/:id/edit", WorkflowLive.Edit, :edit

    live "/executions", ExecutionLive.Index, :index
    live "/executions/:id", ExecutionLive.Show, :show
  end

  # Enable LiveDashboard in development
  if Application.compile_env(:prismatic_ir_pvm_web, :dev_routes) do
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: PrismaticIrPvmWebWeb.Telemetry
    end
  end

  # Assigns default tenant_id for development (multi-tenancy support)
  defp assign_tenant_id(conn, _opts) do
    tenant_id = get_session(conn, :tenant_id) || "default-tenant"
    Plug.Conn.assign(conn, :tenant_id, tenant_id)
  end
end
