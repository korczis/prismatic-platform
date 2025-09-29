defmodule PrismaticWeb.LandingLiveV2 do
  @moduledoc """
  Ultra-modern, smooth, and lovely landing page with perfect UI/UX/DX.

  Features:
  - Stunning animated hero with particle effects
  - Smooth scroll animations and transitions
  - Perfect typography and spacing
  - Consistent Flowbite design language
  - Interactive feature showcases
  - Mobile-first responsive design
  - Accessibility-first approach
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:current_page, :home)
      |> assign(:page_title, "Prismatic Platform - Intelligence Reimagined")
      |> assign(:scroll_position, 0)
      |> assign(:features_visible, false)

    {:ok, socket}
  end

  @impl true
  def handle_event("scroll", %{"position" => position}, socket) do
    {:noreply, assign(socket, :scroll_position, position)}
  end

  @impl true
  def handle_event("features_in_view", _params, socket) do
    {:noreply, assign(socket, :features_visible, true)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-white dark:bg-gray-950 antialiased">
      <!-- Ultra-Modern Hero Section -->
      <section class="relative min-h-screen flex items-center justify-center overflow-hidden bg-gradient-to-br from-slate-900 via-purple-900 to-slate-900">
        <!-- Animated mesh gradient background -->
        <div class="absolute inset-0 bg-[linear-gradient(to_right,#4f4f4f2e_1px,transparent_1px),linear-gradient(to_bottom,#4f4f4f2e_1px,transparent_1px)] bg-[size:4rem_4rem] [mask-image:radial-gradient(ellipse_60%_50%_at_50%_0%,#000_70%,transparent_110%)]">
        </div>

        <!-- Floating gradient orbs -->
        <div class="absolute top-0 -left-4 w-96 h-96 bg-purple-500 rounded-full mix-blend-multiply filter blur-3xl opacity-20 animate-blob">
        </div>
        <div class="absolute top-0 -right-4 w-96 h-96 bg-yellow-500 rounded-full mix-blend-multiply filter blur-3xl opacity-20 animate-blob animation-delay-2000">
        </div>
        <div class="absolute -bottom-8 left-20 w-96 h-96 bg-pink-500 rounded-full mix-blend-multiply filter blur-3xl opacity-20 animate-blob animation-delay-4000">
        </div>

        <!-- Hero content -->
        <div class="relative z-10 max-w-7xl mx-auto px-6 sm:px-8 lg:px-12 py-32 text-center">
          <!-- Logo/Icon -->
          <div class="inline-flex items-center justify-center mb-8 animate-fade-in">
            <div class="relative">
              <div class="absolute inset-0 bg-gradient-to-r from-purple-600 to-pink-600 rounded-3xl blur-2xl opacity-50 animate-pulse">
              </div>
              <div class="relative w-24 h-24 bg-gradient-to-br from-purple-600 to-pink-600 rounded-3xl flex items-center justify-center shadow-2xl">
                <svg class="w-12 h-12 text-white" fill="currentColor" viewBox="0 0 24 24">
                  <path d="M12 2L2 7l10 5 10-5-10-5zM2 17l10 5 10-5M2 12l10 5 10-5" />
                </svg>
              </div>
            </div>
          </div>

          <!-- Heading -->
          <h1 class="text-6xl md:text-8xl font-black text-white mb-6 tracking-tight animate-fade-in-up">
            Intelligence
            <span class="block bg-gradient-to-r from-purple-400 via-pink-400 to-cyan-400 bg-clip-text text-transparent animate-gradient">
              Reimagined
            </span>
          </h1>

          <!-- Subheading -->
          <p class="text-xl md:text-2xl text-gray-300 mb-12 max-w-3xl mx-auto font-light leading-relaxed animate-fade-in-up animation-delay-200">
            The only platform you need for unified storage, OSINT intelligence,
            enterprise analytics, and AI-powered automation.
          </p>

          <!-- CTA Buttons -->
          <div class="flex flex-col sm:flex-row gap-4 justify-center items-center mb-16 animate-fade-in-up animation-delay-400">
            <.link
              navigate="/dashboard"
              class="group relative inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white overflow-hidden rounded-2xl transition-all duration-300 hover:scale-105"
            >
              <span class="absolute inset-0 w-full h-full bg-gradient-to-br from-purple-600 to-pink-600 group-hover:from-purple-500 group-hover:to-pink-500 transition-all duration-300">
              </span>
              <span class="relative flex items-center">
                <svg
                  class="w-5 h-5 mr-2 group-hover:rotate-12 transition-transform"
                  fill="none"
                  viewBox="0 0 24 24"
                  stroke="currentColor"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6"
                  />
                </svg>
                Start Exploring
              </span>
            </.link>

            <.link
              navigate="/osint"
              class="group inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white bg-white/10 hover:bg-white/20 backdrop-blur-sm rounded-2xl border border-white/20 transition-all duration-300 hover:scale-105"
            >
              <svg
                class="w-5 h-5 mr-2 group-hover:scale-110 transition-transform"
                fill="currentColor"
                viewBox="0 0 24 24"
              >
                <path d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z" />
              </svg>
              OSINT Intelligence
            </.link>
          </div>

          <!-- Stats -->
          <div class="grid grid-cols-2 md:grid-cols-4 gap-8 max-w-4xl mx-auto animate-fade-in-up animation-delay-600">
            <.stat_card number="6+" label="Storage Backends" />
            <.stat_card number="27K+" label="OSINT Sources" />
            <.stat_card number="15+" label="AI Agents" />
            <.stat_card number="99.9%" label="Uptime SLA" />
          </div>

          <!-- Scroll indicator -->
          <div class="absolute bottom-8 left-1/2 transform -translate-x-1/2 animate-bounce">
            <svg
              class="w-6 h-6 text-white/40"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M19 14l-7 7m0 0l-7-7m7 7V3"
              />
            </svg>
          </div>
        </div>
      </section>
      <!-- Feature Showcase -->
      <section class="py-32 bg-white dark:bg-gray-950">
        <div class="max-w-7xl mx-auto px-6 sm:px-8 lg:px-12">
          <!-- Section header -->
          <div class="text-center mb-20 animate-fade-in-up">
            <h2 class="text-5xl md:text-6xl font-black text-gray-900 dark:text-white mb-6">
              Complete Ecosystem
            </h2>
            <p class="text-xl text-gray-600 dark:text-gray-400 max-w-3xl mx-auto">
              Everything you need from storage to intelligence, analytics to automation.
            </p>
          </div>

          <!-- Feature grid -->
          <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
            <!-- OSINT Card -->
            <.feature_card
              title="OSINT Intelligence"
              description="27K+ European sources with advanced analysis tools"
              color="emerald"
              icon="shield-check"
              links={[
                {"Intelligence Hub", "/osint", "Main operations center"},
                {"EU Providers", "/osint/eu/providers", "27K sources"},
                {"Graph Analysis", "/osint/graph", "Maltego-style"},
                {"Email Investigation", "/osint/email", "Email-to-profile"}
              ]}
            />
            <!-- Storage Card -->
            <.feature_card
              title="Unified Storage"
              description="Multi-backend storage with seamless migration"
              color="indigo"
              icon="database"
              links={[
                {"Dashboard", "/dashboard", "System overview"},
                {"Adapters", "/adapters", "Backend management"},
                {"Migrations", "/migrations", "Data migration"},
                {"Analytics", "/analytics/operations", "Performance"}
              ]}
            />
            <!-- AI Card -->
            <.feature_card
              title="AI & Automation"
              description="15+ specialized AI agents and LLM integration"
              color="cyan"
              icon="cpu"
              links={[
                {"LLM Hub", "/llm", "Agent management"},
                {"IDE Workspace", "/ide", "Development"},
                {"Blackboard", "/blackboard", "Coordination"},
                {"Agents", "/agents", "AI agents"}
              ]}
            />
          </div>
        </div>
      </section>

      <!-- Enterprise Features -->
      <section class="py-32 bg-gradient-to-br from-gray-50 to-purple-50 dark:from-gray-900 dark:to-purple-950">
        <div class="max-w-7xl mx-auto px-6 sm:px-8 lg:px-12">
          <div class="text-center mb-20">
            <h2 class="text-5xl md:text-6xl font-black text-gray-900 dark:text-white mb-6">
              Enterprise Ready
            </h2>
            <p class="text-xl text-gray-600 dark:text-gray-400 max-w-3xl mx-auto">
              Built for scale with comprehensive analytics and monitoring.
            </p>
          </div>

          <div class="grid grid-cols-1 md:grid-cols-2 gap-8">
            <.enterprise_card
              title="Real-time Analytics"
              description="Comprehensive dashboards with Chart.js integration"
              features={[
                "Operations per second metrics",
                "System health monitoring",
                "Performance analytics",
                "Business intelligence"
              ]}
            />
            <.enterprise_card
              title="Legal Intelligence"
              description="Czech legal system integration with comprehensive analysis"
              features={[
                "Court case management",
                "Legal document processing",
                "Compliance tracking",
                "Performance analytics"
              ]}
            />
            <.enterprise_card
              title="Link Analysis"
              description="Advanced relationship mapping and investigation tools"
              features={[
                "Maltego-style graphs",
                "Entity relationships",
                "Network analysis",
                "Investigation tools"
              ]}
            />
            <.enterprise_card
              title="Financial Intelligence"
              description="Comprehensive financial analysis and fraud detection"
              features={[
                "Transaction analysis",
                "Risk assessment",
                "Fraud detection",
                "Business insights"
              ]}
            />
          </div>
        </div>
      </section>
      <!-- Final CTA -->
      <section class="py-32 bg-gradient-to-br from-purple-900 via-indigo-900 to-slate-900">
        <div class="max-w-4xl mx-auto px-6 sm:px-8 lg:px-12 text-center">
          <h2 class="text-5xl md:text-6xl font-black text-white mb-6">
            Ready to Transform Your Intelligence Operations?
          </h2>
          <p class="text-xl text-gray-300 mb-12">
            Join organizations using Prismatic Platform for next-generation intelligence.
          </p>
          <.link
            navigate="/dashboard"
            class="inline-flex items-center justify-center px-12 py-5 text-xl font-bold text-purple-900 bg-white hover:bg-gray-100 rounded-2xl shadow-2xl transition-all duration-300 hover:scale-105"
          >
            Get Started Now
            <svg
              class="w-6 h-6 ml-3"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6"
              />
            </svg>
          </.link>
        </div>
      </section>
    </div>
    """
  end

  # Components

  defp stat_card(assigns) do
    ~H"""
    <div class="text-center">
      <div class="text-4xl md:text-5xl font-black text-white mb-2">
        {@number}
      </div>
      <div class="text-sm text-gray-400 font-medium">
        {@label}
      </div>
    </div>
    """
  end

  defp feature_card(assigns) do
    color_classes = %{
      "emerald" => %{
        bg: "from-emerald-50 to-teal-50 dark:from-emerald-950 dark:to-teal-950",
        icon_bg: "from-emerald-600 to-teal-600",
        text: "text-emerald-700 dark:text-emerald-300",
        hover: "hover:bg-emerald-100 dark:hover:bg-emerald-900"
      },
      "indigo" => %{
        bg: "from-indigo-50 to-purple-50 dark:from-indigo-950 dark:to-purple-950",
        icon_bg: "from-indigo-600 to-purple-600",
        text: "text-indigo-700 dark:text-indigo-300",
        hover: "hover:bg-indigo-100 dark:hover:bg-indigo-900"
      },
      "cyan" => %{
        bg: "from-cyan-50 to-blue-50 dark:from-cyan-950 dark:to-blue-950",
        icon_bg: "from-cyan-600 to-blue-600",
        text: "text-cyan-700 dark:text-cyan-300",
        hover: "hover:bg-cyan-100 dark:hover:bg-cyan-900"
      }
    }

    classes = color_classes[assigns.color]

    assigns = assign(assigns, :classes, classes)

    ~H"""
    <div class={"group relative bg-gradient-to-br #{@classes.bg} rounded-3xl p-8 border border-gray-200 dark:border-gray-800 shadow-xl hover:shadow-2xl transition-all duration-500 hover:-translate-y-2"}>
      <!-- Icon -->
      <div class={"w-16 h-16 bg-gradient-to-br #{@classes.icon_bg} rounded-2xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform duration-300"}>
        <svg class="w-8 h-8 text-white" fill="currentColor" viewBox="0 0 24 24">
          <path d="M12 2L2 7l10 5 10-5-10-5zM2 17l10 5 10-5M2 12l10 5 10-5" />
        </svg>
      </div>

      <!-- Content -->
      <h3 class="text-2xl font-bold text-gray-900 dark:text-white mb-3">
        {@title}
      </h3>
      <p class="text-gray-600 dark:text-gray-400 mb-6">
        {@description}
      </p>

      <!-- Links -->
      <div class="space-y-2 mb-6">
        <%= for {label, path, desc} <- @links do %>
          <.link
            navigate={path}
            class={"block px-4 py-3 #{@classes.text} #{@classes.hover} rounded-xl transition-all duration-200 font-medium"}
          >
            <div class="flex items-center justify-between">
              <span>{label}</span>
              <span class="text-xs opacity-60">{desc}</span>
            </div>
          </.link>
        <% end %>
      </div>
    </div>
    """
  end

  defp enterprise_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-900 rounded-3xl p-8 border border-gray-200 dark:border-gray-800 shadow-xl hover:shadow-2xl transition-all duration-500 hover:-translate-y-2">
      <h3 class="text-2xl font-bold text-gray-900 dark:text-white mb-3">
        {@title}
      </h3>
      <p class="text-gray-600 dark:text-gray-400 mb-6">
        {@description}
      </p>
      <ul class="space-y-3">
        <%= for feature <- @features do %>
          <li class="flex items-start">
            <svg
              class="w-6 h-6 text-green-500 mr-3 flex-shrink-0"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M5 13l4 4L19 7"
              />
            </svg>
            <span class="text-gray-700 dark:text-gray-300">{feature}</span>
          </li>
        <% end %>
      </ul>
    </div>
    """
  end
end