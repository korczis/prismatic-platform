defmodule PrismaticWeb.Components.ExecutiveCommandCard do
  @moduledoc """
  Executive Command Card Component

  Enhanced card component optimized for C-level dashboards with:
  - Premium visual design with gradients and animations
  - Business intelligence metrics
  - Action-oriented CTAs
  - SEO-friendly routing
  """
  use PrismaticWeb, :live_component

  @impl true
  def update(%{card: card, animated: animated, delay: delay}, socket) do
    {:ok,
     socket
     |> assign(:card, card)
     |> assign(:animated, animated)
     |> assign(:delay, delay)}
  end

  @impl true
  def handle_event("navigate_to_detail", %{"route" => route}, socket) do
    {:noreply, push_navigate(socket, to: route)}
  end

  @impl true
  def handle_event("learn_more", %{"topic" => topic}, socket) do
    route = "/glossary/#{topic}"
    {:noreply, push_navigate(socket, to: route)}
  end

  @impl true
  def handle_event("view_labs", %{"category" => category}, socket) do
    route = "/labs/#{category}"
    {:noreply, push_navigate(socket, to: route)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div
      class={"group relative rounded-2xl border backdrop-blur-sm shadow-xl hover:shadow-2xl transform hover:-translate-y-2 transition-all duration-500 #{@card.border_color} #{if @animated, do: "animate-slide-in-up opacity-100", else: "opacity-0"}"}
      style={"animation-delay: #{@delay}ms"}
    >
      <!-- Gradient Background -->
      <div class={"absolute inset-0 bg-gradient-to-br #{@card.gradient} opacity-10 group-hover:opacity-15 transition-opacity duration-300 rounded-2xl"}>
      </div>
      
    <!-- Card Content -->
      <div class="relative p-8">
        <!-- Header Section -->
        <div class="flex items-start justify-between mb-6">
          <!-- Icon -->
          <div class={"w-16 h-16 rounded-2xl bg-gradient-to-br #{@card.gradient} flex items-center justify-center shadow-lg group-hover:scale-110 transition-transform duration-300"}>
            <.icon name={"hero-#{@card.icon}"} class="w-8 h-8 text-white" />
          </div>
          
    <!-- Status Indicator -->
          <div class="flex items-center space-x-2">
            <div class="w-3 h-3 bg-green-400 rounded-full animate-pulse"></div>
            <span class="text-xs text-green-400 font-medium">ACTIVE</span>
          </div>
        </div>
        
    <!-- Title & Subtitle -->
        <div class="mb-4">
          <h3 class="text-2xl font-bold text-white mb-2 group-hover:text-blue-200 transition-colors">
            {@card.title}
          </h3>
          <p class="text-sm font-medium text-blue-300 opacity-80">
            {@card.subtitle}
          </p>
        </div>
        
    <!-- Description -->
        <p class="text-gray-300 leading-relaxed mb-6 text-sm">
          {@card.description}
        </p>
        
    <!-- Metrics Grid -->
        <div class="grid grid-cols-3 gap-3 mb-6">
          <%= for {metric, index} <- Enum.with_index(@card.metrics) do %>
            <div class="bg-white/5 backdrop-blur-sm border border-white/10 rounded-lg p-3">
              <div class={"text-lg font-bold text-white group-hover:text-blue-200 transition-colors #{if @animated, do: "animate-pulse", else: ""}"}>
                {metric.value}
              </div>
              <div class="text-xs text-gray-400 mb-1">{metric.label}</div>
              <div class="text-xs text-green-400 font-medium">{metric.trend}</div>
            </div>
          <% end %>
        </div>
        
    <!-- Features List -->
        <div class="mb-6">
          <h4 class="text-sm font-semibold text-gray-300 mb-3">Key Capabilities:</h4>
          <ul class="space-y-2">
            <%= for {feature, index} <- Enum.with_index(@card.features) do %>
              <li class="flex items-center text-sm text-gray-400">
                <div class="w-1.5 h-1.5 bg-blue-400 rounded-full mr-3"></div>
                {feature}
              </li>
            <% end %>
          </ul>
        </div>
        
    <!-- Action Buttons -->
        <div class="flex flex-col space-y-3">
          <!-- Primary CTA -->
          <button
            phx-click="navigate_to_detail"
            phx-target={@myself}
            phx-value-route={@card.route}
            class={"w-full inline-flex items-center justify-center px-6 py-3 bg-gradient-to-r #{@card.gradient} text-white font-semibold rounded-xl hover:#{@card.hover_gradient} transform hover:scale-105 transition-all duration-300 shadow-lg"}
          >
            <span class="flex-1 text-center">{@card.cta}</span>
            <.icon name="hero-arrow-right" class="w-4 h-4 ml-2" />
          </button>
          
    <!-- Secondary Actions -->
          <div class="flex space-x-2">
            <button
              phx-click="learn_more"
              phx-target={@myself}
              phx-value-topic={@card.id}
              class="flex-1 inline-flex items-center justify-center px-4 py-2 bg-white/5 backdrop-blur-sm border border-white/20 text-white text-sm font-medium rounded-lg hover:bg-white/10 transition-all duration-300"
            >
              <.icon name="hero-book-open" class="w-4 h-4 mr-2" /> Learn More
            </button>

            <button
              phx-click="view_labs"
              phx-target={@myself}
              phx-value-category={@card.id}
              class="flex-1 inline-flex items-center justify-center px-4 py-2 bg-white/5 backdrop-blur-sm border border-white/20 text-white text-sm font-medium rounded-lg hover:bg-white/10 transition-all duration-300"
            >
              <.icon name="hero-beaker" class="w-4 h-4 mr-2" /> Explore Labs
            </button>
          </div>
        </div>
        
    <!-- Integration Indicators -->
        <div class="mt-4 pt-4 border-t border-white/10">
          <div class="flex items-center justify-between text-xs text-gray-500">
            <div class="flex items-center space-x-2">
              <.icon name="hero-link" class="w-3 h-3" />
              <span>Integrated with Glossary, Labs & Apps</span>
            </div>
            <div class="flex space-x-1">
              <div class="w-2 h-2 bg-blue-400 rounded-full"></div>
              <div class="w-2 h-2 bg-purple-400 rounded-full"></div>
              <div class="w-2 h-2 bg-emerald-400 rounded-full"></div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Hover Glow Effect -->
      <div class={"absolute inset-0 bg-gradient-to-br #{@card.gradient} opacity-0 group-hover:opacity-5 transition-opacity duration-500 rounded-2xl pointer-events-none"}>
      </div>
    </div>
    """
  end
end
