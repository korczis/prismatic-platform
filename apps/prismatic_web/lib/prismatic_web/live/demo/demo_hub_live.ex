defmodule PrismaticWeb.Demo.DemoHubLive do
  @moduledoc """
  Public demo hub - entry point for the Prismatic Platform demonstration.

  Shows available demo flows with clear labeling that all data is synthetic.
  No authentication required. No real data exposed.
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Prismatic Demo - Decision Infrastructure")
      |> assign(:demo_flows, demo_flows())

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900">
      <!-- Demo Mode Banner -->
      <div class="bg-yellow-600 px-4 py-2 text-center text-sm font-medium text-white">
        DEMO MODE - All data is synthetic. No real external queries are executed.
      </div>

      <div class="container mx-auto px-4 py-12 max-w-6xl">
        <!-- Header -->
        <div class="text-center mb-16">
          <h1 class="text-5xl font-bold text-white mb-4">
            Prismatic Platform
          </h1>
          <p class="text-xl text-gray-300 mb-2">
            Decision Infrastructure Demo
          </p>
          <p class="text-sm text-gray-500">
            "Expose behavior, not capability. Demonstrate system, not power."
          </p>
        </div>
        
    <!-- Demo Flow Cards -->
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-8 mb-16">
          <.link
            :for={flow <- @demo_flows}
            navigate={flow.path}
            class="group bg-gray-800 rounded-xl border border-gray-700 hover:border-blue-500 transition-all duration-300 p-6"
          >
            <div class="text-3xl mb-3">{flow.icon}</div>
            <h3 class="text-xl font-bold text-white mb-2 group-hover:text-blue-400 transition-colors">
              {flow.title}
            </h3>
            <p class="text-gray-400 text-sm mb-4">
              {flow.description}
            </p>
            <div class="flex flex-wrap gap-2">
              <span
                :for={tag <- flow.tags}
                class="text-xs bg-gray-700 text-gray-300 px-2 py-1 rounded"
              >
                {tag}
              </span>
            </div>
          </.link>
        </div>
        
    <!-- What You're Seeing Section -->
        <div class="bg-gray-800 rounded-xl border border-gray-700 p-8 mb-12">
          <h2 class="text-2xl font-bold text-white mb-6">What You're Seeing</h2>
          <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
            <div>
              <h3 class="text-lg font-semibold text-green-400 mb-3">Visible</h3>
              <ul class="space-y-2 text-gray-300 text-sm">
                <li class="flex items-start gap-2">
                  <span class="text-green-400 mt-0.5">&#10003;</span>
                  <span>How multi-agent decisions are made</span>
                </li>
                <li class="flex items-start gap-2">
                  <span class="text-green-400 mt-0.5">&#10003;</span>
                  <span>Step-by-step decision traces with confidence scores</span>
                </li>
                <li class="flex items-start gap-2">
                  <span class="text-green-400 mt-0.5">&#10003;</span>
                  <span>OSINT investigation pipeline (simulated)</span>
                </li>
                <li class="flex items-start gap-2">
                  <span class="text-green-400 mt-0.5">&#10003;</span>
                  <span>Due diligence workflow (synthetic data)</span>
                </li>
                <li class="flex items-start gap-2">
                  <span class="text-green-400 mt-0.5">&#10003;</span>
                  <span>Platform architecture and capabilities</span>
                </li>
              </ul>
            </div>
            <div>
              <h3 class="text-lg font-semibold text-red-400 mb-3">Protected</h3>
              <ul class="space-y-2 text-gray-300 text-sm">
                <li class="flex items-start gap-2">
                  <span class="text-red-400 mt-0.5">&#10007;</span>
                  <span>Real OSINT queries or external API calls</span>
                </li>
                <li class="flex items-start gap-2">
                  <span class="text-red-400 mt-0.5">&#10007;</span>
                  <span>Production data or real company information</span>
                </li>
                <li class="flex items-start gap-2">
                  <span class="text-red-400 mt-0.5">&#10007;</span>
                  <span>Internal scoring algorithms and weights</span>
                </li>
                <li class="flex items-start gap-2">
                  <span class="text-red-400 mt-0.5">&#10007;</span>
                  <span>Admin interfaces or system controls</span>
                </li>
                <li class="flex items-start gap-2">
                  <span class="text-red-400 mt-0.5">&#10007;</span>
                  <span>API keys, credentials, or internal endpoints</span>
                </li>
              </ul>
            </div>
          </div>
        </div>
        
    <!-- Platform Stats -->
        <div class="text-center text-gray-500 text-sm">
          <p>
            Prismatic Platform | 96 Apps | 552 Agents | 157 OSINT Adapters | 18-Pillar Doctrine
          </p>
          <p class="mt-1">
            Built with Elixir/OTP, Phoenix LiveView, and Flowbite
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp demo_flows do
    [
      %{
        title: "Email OSINT Investigation",
        description: "Watch a multi-engine email investigation unfold step by step with decision traces.",
        path: "/demo/osint/email",
        icon: "&#128231;",
        tags: ["OSINT", "Email", "Decision Trace"]
      },
      %{
        title: "Company Due Diligence",
        description: "Explore a simulated DD case with synthetic company data, risk scoring, and compliance checks.",
        path: "/demo/dd",
        icon: "&#128188;",
        tags: ["Due Diligence", "Risk Assessment", "Compliance"]
      },
      %{
        title: "Agent Decision Process",
        description: "See how multiple agents coordinate, vote, and reach consensus on investigation decisions.",
        path: "/demo/agents",
        icon: "&#129302;",
        tags: ["Multi-Agent", "Voting", "Consensus"]
      },
      %{
        title: "Decision Trace Explorer",
        description: "Dive into the decision-making pipeline. See every step, confidence score, and data source.",
        path: "/demo/decision-trace",
        icon: "&#128269;",
        tags: ["Observability", "Trace", "Confidence"]
      },
      %{
        title: "Platform Architecture",
        description: "Explore the 96-app umbrella architecture, domain boundaries, and system design.",
        path: "/demo/architecture",
        icon: "&#127959;",
        tags: ["Architecture", "OTP", "Design"]
      },
      %{
        title: "System Health",
        description: "View synthetic system health metrics, doctrine compliance, and platform statistics.",
        path: "/demo/health",
        icon: "&#128154;",
        tags: ["Health", "Metrics", "Observability"]
      }
    ]
  end
end
