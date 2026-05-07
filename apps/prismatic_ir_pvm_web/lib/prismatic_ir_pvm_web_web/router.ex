# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticIrPvmWebWeb.Router do
  @moduledoc false
  use PrismaticIrPvmWebWeb, :router

  pipeline :browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, html: {PrismaticIrPvmWebWeb.Layouts, :root})
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
  end

  pipeline :api do
    plug(:accepts, ["json"])
  end

  scope "/", PrismaticIrPvmWebWeb do
    pipe_through(:browser)

    get("/", PageController, :index)

    # Workflow routes
    live("/workflows", WorkflowLive.Index, :index)
    live("/workflows/new", WorkflowLive.New, :new)
    live("/workflows/:id", WorkflowLive.Show, :show)
    live("/workflows/:id/edit", WorkflowLive.Edit, :edit)

    # Execution routes
    live("/executions", ExecutionLive.Index, :index)
    live("/executions/:id", ExecutionLive.Show, :show)
  end

  scope "/api", PrismaticIrPvmWebWeb do
    pipe_through(:api)
  end
end
