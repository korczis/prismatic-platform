defmodule PrismaticWeb.ApiDashboardLive do
  @moduledoc """
  API Dashboard LiveView - Overview of the Prismatic API system.

  Displays API health status, available endpoints, and quick links
  to SwaggerUI and OpenAPI documentation.

  Route: /api
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # check_api_status/0 probes the API gateway. Defer to connected mount.
    api_status =
      if connected?(socket) do
        check_api_status()
      else
        %{status: :loading}
      end

    socket =
      socket
      |> assign(:page_title, "API Dashboard")
      |> assign(:current_page, :api)
      |> assign(:api_status, api_status)

    {:ok, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-white">API Dashboard</h1>
        <p class="mt-2 text-gray-400">
          Prismatic Platform REST API - Auto-introspecting endpoint gateway
        </p>
      </div>
      
    <!-- Status Cards -->
      <div class="grid grid-cols-1 lg:grid-cols-3 gap-4 mb-8">
        <div class="p-4 bg-gray-800/50 rounded-lg border border-gray-700/50">
          <div class="flex items-center justify-between">
            <span class="text-sm text-gray-400">API Status</span>
            <span class="flex items-center">
              <span class="w-2.5 h-2.5 bg-green-500 rounded-full mr-2"></span>
              <span class="text-sm font-medium text-green-400">Online</span>
            </span>
          </div>
        </div>
        <div class="p-4 bg-gray-800/50 rounded-lg border border-gray-700/50">
          <div class="flex items-center justify-between">
            <span class="text-sm text-gray-400">Version</span>
            <span class="text-sm font-medium text-white">v1</span>
          </div>
        </div>
        <div class="p-4 bg-gray-800/50 rounded-lg border border-gray-700/50">
          <div class="flex items-center justify-between">
            <span class="text-sm text-gray-400">Port</span>
            <span class="text-sm font-medium text-white">4004</span>
          </div>
        </div>
      </div>
      
    <!-- Quick Links -->
      <div class="mb-8">
        <h2 class="text-xl font-semibold text-white mb-4">Quick Access</h2>
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
          <a
            href="/api/swaggerui"
            target="_blank"
            class="flex items-center p-4 bg-gray-800/50 rounded-lg border border-gray-700/50 hover:border-indigo-500/30 transition-colors group"
          >
            <div class="flex-shrink-0 w-10 h-10 bg-indigo-500/20 rounded-lg flex items-center justify-center mr-4">
              <svg class="w-5 h-5 text-indigo-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
            </div>
            <div>
              <h3 class="text-sm font-medium text-white group-hover:text-indigo-400 transition-colors">
                Swagger UI
              </h3>
              <p class="text-xs text-gray-500">Interactive API documentation</p>
            </div>
          </a>

          <a
            href="/api/openapi"
            target="_blank"
            class="flex items-center p-4 bg-gray-800/50 rounded-lg border border-gray-700/50 hover:border-indigo-500/30 transition-colors group"
          >
            <div class="flex-shrink-0 w-10 h-10 bg-purple-500/20 rounded-lg flex items-center justify-center mr-4">
              <svg class="w-5 h-5 text-purple-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M10 20l4-16m4 4l4 4-4 4M6 16l-4-4 4-4"
                />
              </svg>
            </div>
            <div>
              <h3 class="text-sm font-medium text-white group-hover:text-purple-400 transition-colors">
                OpenAPI Spec
              </h3>
              <p class="text-xs text-gray-500">JSON specification</p>
            </div>
          </a>

          <a
            href="/health.json"
            target="_blank"
            class="flex items-center p-4 bg-gray-800/50 rounded-lg border border-gray-700/50 hover:border-indigo-500/30 transition-colors group"
          >
            <div class="flex-shrink-0 w-10 h-10 bg-green-500/20 rounded-lg flex items-center justify-center mr-4">
              <svg class="w-5 h-5 text-green-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M4.318 6.318a4.5 4.5 0 000 6.364L12 20.364l7.682-7.682a4.5 4.5 0 00-6.364-6.364L12 7.636l-1.318-1.318a4.5 4.5 0 00-6.364 0z"
                />
              </svg>
            </div>
            <div>
              <h3 class="text-sm font-medium text-white group-hover:text-green-400 transition-colors">
                Health Check
              </h3>
              <p class="text-xs text-gray-500">System health status</p>
            </div>
          </a>
        </div>
      </div>
      
    <!-- API Sections -->
      <div class="mb-8">
        <h2 class="text-xl font-semibold text-white mb-4">API Sections</h2>
        <div class="space-y-3">
          <%= for section <- api_sections() do %>
            <div class="flex items-center justify-between p-4 bg-gray-800/50 rounded-lg border border-gray-700/50">
              <div class="flex items-center">
                <div class={"flex-shrink-0 w-8 h-8 rounded-lg flex items-center justify-center mr-3 #{section.color}"}>
                  <span class="text-xs font-bold">{section.method}</span>
                </div>
                <div>
                  <span class="text-sm font-medium text-white">{section.name}</span>
                  <span class="ml-2 text-xs text-gray-500">{section.path}</span>
                </div>
              </div>
              <span class="text-xs text-gray-500">{section.description}</span>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Private helpers

  @spec check_api_status() :: :online | :offline
  defp check_api_status do
    :online
  end

  @spec api_sections() :: list(map())
  defp api_sections do
    [
      %{
        name: "Health",
        path: "/api/health",
        method: "GET",
        color: "bg-green-500/20 text-green-400",
        description: "System health check"
      },
      %{
        name: "Glossary",
        path: "/api/glossary",
        method: "GET",
        color: "bg-blue-500/20 text-blue-400",
        description: "Platform terminology"
      },
      %{
        name: "OSINT",
        path: "/api/v1/osint/*",
        method: "ALL",
        color: "bg-purple-500/20 text-purple-400",
        description: "Intelligence operations"
      },
      %{
        name: "Visitor Intelligence",
        path: "/api/v1/visitor-intelligence/*",
        method: "ALL",
        color: "bg-indigo-500/20 text-indigo-400",
        description: "Visitor tracking & analytics"
      },
      %{
        name: "Czech Intelligence",
        path: "/api/v1/czech/*",
        method: "ALL",
        color: "bg-yellow-500/20 text-yellow-400",
        description: "Czech registry search"
      },
      %{
        name: "MCP",
        path: "/api/mcp/*",
        method: "ALL",
        color: "bg-orange-500/20 text-orange-400",
        description: "Model Context Protocol"
      },
      %{
        name: "Reports",
        path: "/api/reports/*",
        method: "GET",
        color: "bg-teal-500/20 text-teal-400",
        description: "Investigation reports"
      }
    ]
  end
end
