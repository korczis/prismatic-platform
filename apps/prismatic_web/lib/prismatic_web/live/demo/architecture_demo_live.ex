defmodule PrismaticWeb.Demo.ArchitectureDemoLive do
  @moduledoc """
  Platform architecture explorer for demo mode.

  Shows the 96-app umbrella architecture, domain boundaries,
  and system design. All data derived from real filesystem
  structure - no sensitive implementation details exposed.
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Architecture - Demo")
      |> assign(:domains, architecture_domains())
      |> assign(:selected_domain, nil)

    {:ok, socket}
  end

  @impl true
  def handle_event("select_domain", %{"domain" => domain}, socket) do
    new_domain = if socket.assigns.selected_domain == domain, do: nil, else: domain
    {:noreply, assign(socket, :selected_domain, new_domain)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900">
      <div class="bg-yellow-600 px-4 py-2 text-center text-sm font-medium text-white">
        DEMO MODE - Architecture overview from real codebase structure.
      </div>

      <div class="container mx-auto px-4 py-8 max-w-5xl">
        <div class="mb-8">
          <.link navigate="/demo" class="text-blue-400 hover:text-blue-300 text-sm">
            &larr; Back to Demo Hub
          </.link>
          <h1 class="text-3xl font-bold text-white mt-2">Platform Architecture</h1>
          <p class="text-gray-400 mt-1">
            96-app Elixir/OTP umbrella with domain-driven boundaries.
          </p>
        </div>
        
    <!-- Architecture Overview -->
        <div class="bg-gray-800 rounded-xl border border-gray-700 p-6 mb-6">
          <h2 class="text-lg font-bold text-white mb-4">Technology Stack</h2>
          <div class="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm">
            <div class="bg-gray-700 rounded-lg p-3">
              <p class="text-purple-400 font-semibold">Runtime</p>
              <p class="text-gray-300">Elixir 1.19 / OTP 28</p>
            </div>
            <div class="bg-gray-700 rounded-lg p-3">
              <p class="text-purple-400 font-semibold">Web</p>
              <p class="text-gray-300">Phoenix 1.7 + LiveView</p>
            </div>
            <div class="bg-gray-700 rounded-lg p-3">
              <p class="text-purple-400 font-semibold">Database</p>
              <p class="text-gray-300">PostgreSQL + Meilisearch</p>
            </div>
            <div class="bg-gray-700 rounded-lg p-3">
              <p class="text-purple-400 font-semibold">UI</p>
              <p class="text-gray-300">Tailwind + Flowbite</p>
            </div>
          </div>
        </div>
        
    <!-- Domain Map -->
        <div class="mb-6">
          <h2 class="text-lg font-bold text-white mb-4">Domain Architecture</h2>
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            <div
              :for={domain <- @domains}
              phx-click="select_domain"
              phx-value-domain={domain.id}
              class={[
                "bg-gray-800 rounded-xl border p-5 cursor-pointer transition-all",
                if(@selected_domain == domain.id,
                  do: "border-blue-500 bg-gray-750",
                  else: "border-gray-700 hover:border-gray-500"
                )
              ]}
            >
              <div class="flex items-center justify-between mb-2">
                <h3 class="text-white font-semibold">{domain.name}</h3>
                <span class="text-xs text-gray-500">{domain.app_count} apps</span>
              </div>
              <p class="text-gray-400 text-sm mb-3">{domain.description}</p>
              
    <!-- Expanded detail -->
              <div :if={@selected_domain == domain.id} class="mt-3 pt-3 border-t border-gray-700">
                <p class="text-xs text-gray-500 mb-2">Key applications:</p>
                <div class="flex flex-wrap gap-1">
                  <span
                    :for={app <- domain.apps}
                    class="text-xs bg-gray-700 text-gray-300 px-2 py-0.5 rounded"
                  >
                    {app}
                  </span>
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- OTP Patterns -->
        <div class="bg-gray-800 rounded-xl border border-gray-700 p-6 mb-6">
          <h2 class="text-lg font-bold text-white mb-4">OTP Supervision Architecture</h2>
          <div class="space-y-3 text-sm font-mono">
            <div class="text-gray-300">Prismatic.Application (Supervisor)</div>
            <div class="ml-4 text-gray-400">
              <div>+-- InfrastructureSupervisor (Repo, PubSub, Finch)</div>
              <div>+-- MCPSupervisor (Model Context Protocol)</div>
              <div>+-- OSINTSupervisor (157 adapters, sources)</div>
              <div>+-- ConsciousnessSupervisor (Mycelium, Living Intelligence)</div>
              <div>+-- RuntimeSupervisor (Agents, Crawlers)</div>
              <div>+-- ApplicationSupervisor (Business logic)</div>
              <div class="text-yellow-400">+-- Demo.SimulationEngine (when DEMO_MODE=true)</div>
              <div class="text-yellow-400">+-- Demo.Telemetry (when DEMO_MODE=true)</div>
            </div>
          </div>
        </div>

        <div class="text-center text-gray-500 text-xs">
          Architecture derived from real codebase structure | No implementation details exposed
        </div>
      </div>
    </div>
    """
  end

  defp architecture_domains do
    [
      %{
        id: "core",
        name: "Core Platform",
        description: "Central business logic, storage API, and configuration management.",
        app_count: 12,
        apps: ["prismatic", "prismatic_core", "prismatic_kernel", "prismatic_system"]
      },
      %{
        id: "osint",
        name: "OSINT Intelligence",
        description: "157 self-registering adapters for open source intelligence gathering.",
        app_count: 8,
        apps: ["prismatic_osint_core", "prismatic_osint_sources", "prismatic_osint_network"]
      },
      %{
        id: "dd",
        name: "Due Diligence",
        description: "Entity investigation, case management, and evidence-based scoring.",
        app_count: 3,
        apps: ["prismatic_dd", "prismatic_presales", "prismatic_compliance"]
      },
      %{
        id: "web",
        name: "Web Interface",
        description: "Phoenix LiveView dashboards with Flowbite design system.",
        app_count: 5,
        apps: ["prismatic_web", "prismatic_api", "prismatic_hawkeye_web", "sparkline"]
      },
      %{
        id: "storage",
        name: "Polyglot Storage",
        description: "6-adapter persistence: PostgreSQL, ETS, Meilisearch, DuckDB, Redis, KuzuDB.",
        app_count: 8,
        apps: ["prismatic_storage_core", "prismatic_storage_ecto", "prismatic_storage_ets"]
      },
      %{
        id: "intelligence",
        name: "AI & Intelligence",
        description: "LLM orchestration, agent coordination, and decision infrastructure.",
        app_count: 10,
        apps: ["prismatic_agents", "prismatic_claude", "prismatic_mcp", "prismatic_nabla"]
      },
      %{
        id: "security",
        name: "Security & Compliance",
        description: "CER compliance, perimeter scanning, and quantum security.",
        app_count: 6,
        apps: ["prismatic_cer", "prismatic_perimeter", "prismatic_quantum_security"]
      },
      %{
        id: "observability",
        name: "Observability",
        description: "Telemetry, health monitoring, and quality intelligence.",
        app_count: 4,
        apps: ["prismatic_telemetry", "prismatic_health", "prismatic_quality_intelligence"]
      },
      %{
        id: "evolution",
        name: "Self-Evolution",
        description: "Living intelligence, mycelial networks, and autonomous improvement.",
        app_count: 5,
        apps: ["prismatic_mycelial_nx", "prismatic_transcendence", "prismatic_bifurcation"]
      }
    ]
  end
end
