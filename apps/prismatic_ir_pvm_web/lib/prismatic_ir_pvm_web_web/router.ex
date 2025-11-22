defmodule PrismaticIrPvmWebWeb.Router do
  use PrismaticIrPvmWebWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PrismaticIrPvmWebWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", PrismaticIrPvmWebWeb do
    pipe_through :browser

    get "/", PageController, :index
    live "/workflows/:id", WorkflowLive, :show
  end

  scope "/api", PrismaticIrPvmWebWeb do
    pipe_through :api
  end
end
