defmodule PrismaticHawkeyeWeb.PageController do
  use PrismaticHawkeyeWeb, :controller

  def index(conn, _params) do
    json(conn, %{
      message: "Hawkeye Visitor Intelligence",
      status: "operational",
      version: "0.1.0",
      port: System.get_env("PORT", "4001")
    })
  end
end