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
  @spec mount(term(), term(), term()) :: term()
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
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("scroll", %{"position" => position}, socket) do
    {:noreply, assign(socket, :scroll_position, position)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("features_in_view", _params, socket) do
    {:noreply, assign(socket, :features_visible, true)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="landing-page-wrapper min-h-screen bg-white dark:bg-gray-950 antialiased">
      <!-- Ultra-Modern Hero Section -->
      <section class="relative min-h-screen flex items-center justify-center overflow-hidden bg-slate-900 dark:bg-slate-950 isolate">
        <!-- Animated mesh gradient background -->
        <div class="absolute inset-0 z-0 bg-[linear-gradient(to_right,#4f4f4f2e_1px,transparent_1px),linear-gradient(to_bottom,#4f4f4f2e_1px,transparent_1px)] bg-[size:4rem_4rem] [mask-image:radial-gradient(ellipse_60%_50%_at_50%_0%,#000_70%,transparent_110%)]">
        </div>
        
    <!-- Floating gradient orbs - constrained within hero section -->
        <div class="absolute top-0 -left-4 w-96 h-96 bg-indigo-500 rounded-full mix-blend-multiply filter blur-3xl opacity-20 animate-blob z-1 pointer-events-none">
        </div>
        <div class="absolute top-0 -right-4 w-96 h-96 bg-yellow-500 rounded-full mix-blend-multiply filter blur-3xl opacity-20 animate-blob animation-delay-2000 z-1 pointer-events-none">
        </div>
        <div class="absolute -bottom-8 left-20 w-96 h-96 bg-blue-500 rounded-full mix-blend-multiply filter blur-3xl opacity-20 animate-blob animation-delay-4000 z-1 pointer-events-none">
        </div>
        
    <!-- Hero content -->
        <div class="relative z-10 max-w-7xl mx-auto px-6 sm:px-8 lg:px-12 py-32 text-center">
          <!-- Logo/Icon -->
          <div class="inline-flex items-center justify-center mb-8 animate-fade-in">
            <div class="relative">
              <div class="absolute inset-0 bg-indigo-600 rounded-3xl blur-2xl opacity-50 animate-pulse"></div>
              <div class="relative w-24 h-24 bg-indigo-600 rounded-3xl flex items-center justify-center shadow-2xl">
                <svg class="w-12 h-12 text-white" fill="currentColor" viewBox="0 0 24 24">
                  <path d="M12 2L2 7l10 5 10-5-10-5zM2 17l10 5 10-5M2 12l10 5 10-5" />
                </svg>
              </div>
            </div>
          </div>
          
    <!-- Heading -->
          <h1 class="text-6xl md:text-8xl font-black text-white mb-6 tracking-tight animate-fade-in-up">
            Intelligence
            <span class="block text-indigo-400">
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
              class="group inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white bg-indigo-600 hover:bg-indigo-700 rounded-2xl transition-all duration-300 hover:scale-105"
            >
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
            <.landing_stat_card number="6+" label="Storage Backends" />
            <.landing_stat_card number="27K+" label="OSINT Sources" />
            <.landing_stat_card number="15+" label="AI Agents" />
            <.landing_stat_card number="99.9%" label="Uptime SLA" />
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
      <section class="relative py-32 bg-white dark:bg-gray-950 z-10">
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
      <section class="relative py-32 bg-gray-50 dark:bg-gray-900 z-10">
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
      <section class="relative py-32 bg-indigo-900 dark:bg-indigo-950 z-10">
        <div class="max-w-4xl mx-auto px-6 sm:px-8 lg:px-12 text-center">
          <h2 class="text-5xl md:text-6xl font-black text-white mb-6">
            Ready to Transform Your Intelligence Operations?
          </h2>
          <p class="text-xl text-gray-300 mb-12">
            Join organizations using Prismatic Platform for next-generation intelligence.
          </p>
          <.link
            navigate="/dashboard"
            class="inline-flex items-center justify-center px-12 py-5 text-xl font-bold text-indigo-900 bg-white hover:bg-gray-100 rounded-2xl shadow-2xl transition-all duration-300 hover:scale-105"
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

  defp landing_stat_card(assigns) do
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
        card_bg: "bg-green-50 dark:bg-green-950",
        icon_bg: "bg-green-600",
        text: "text-green-800 dark:text-green-300",
        border: "border-green-200 dark:border-green-800",
        hover: "hover:bg-green-100 dark:hover:bg-green-900"
      },
      "indigo" => %{
        card_bg: "bg-indigo-50 dark:bg-indigo-950",
        icon_bg: "bg-indigo-600",
        text: "text-indigo-800 dark:text-indigo-300",
        border: "border-indigo-200 dark:border-indigo-800",
        hover: "hover:bg-indigo-100 dark:hover:bg-indigo-900"
      },
      "cyan" => %{
        card_bg: "bg-blue-50 dark:bg-blue-950",
        icon_bg: "bg-blue-600",
        text: "text-blue-800 dark:text-blue-300",
        border: "border-blue-200 dark:border-blue-800",
        hover: "hover:bg-blue-100 dark:hover:bg-blue-900"
      }
    }

    classes = color_classes[assigns.color]

    assigns = assign(assigns, :classes, classes)

    ~H"""
    <div class={"group relative #{@classes.card_bg} rounded-3xl p-8 border #{@classes.border} shadow-xl hover:shadow-2xl transition-all duration-500 hover:-translate-y-2"}>
      <!-- Icon -->
      <div class={"w-16 h-16 #{@classes.icon_bg} text-white rounded-2xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform duration-300"}>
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
