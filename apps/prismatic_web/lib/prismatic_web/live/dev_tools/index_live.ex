defmodule PrismaticWeb.DevTools.IndexLive do
  @moduledoc """
  Development tools dashboard for the Prismatic platform.

  Provides a centralized interface for developer utilities, diagnostics,
  and debugging tools.
  """

  use PrismaticWeb, :live_view

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :page_title, "Development Tools")}
  end

  @impl Phoenix.LiveView
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end
end
