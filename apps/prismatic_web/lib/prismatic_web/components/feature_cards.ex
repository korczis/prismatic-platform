defmodule PrismaticWeb.Components.FeatureCards do
  @moduledoc """
  Reusable card components for feature navigation and status display.

  Provides three card variants following Flowbite design principles with
  dark theme optimization and consistent interaction patterns.

  ## Components

  - `feature_card/1` - Clickable navigation card with gradient icon, description,
    and feature checklist. Used for choosing analysis types, tool categories, etc.
  - `stat_badge_card/1` - Status card displaying a count with a semantic status badge.
    Used for intelligence summaries, metric overviews, etc.
  - `status_card/1` - Compact status card with semantic badge and description.
    Used for health checks, domain analysis status, etc.

  ## Example Usage

      <.feature_card
        title="Email Analysis"
        description="Investigate email addresses"
        icon="envelope"
        href={~p"/hub/osint/analyze/email"}
        features={["Identity resolution", "Breach detection"]}
        color="from-blue-600 to-blue-700"
      />

      <.stat_badge_card
        title="Social Media"
        count="7"
        status={:active}
        description="Profiles discovered"
      />

      <.status_card
        title="DNS Health"
        status={:healthy}
        description="DNS configuration OK"
      />
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents, only: [icon: 1]

  # -- Status color maps (module-level constants) --

  @stat_badge_colors %{
    active: %{bg: "bg-blue-500/10", text: "text-blue-300"},
    warning: %{bg: "bg-red-500/10", text: "text-red-300"},
    info: %{bg: "bg-purple-500/10", text: "text-purple-300"},
    success: %{bg: "bg-green-500/10", text: "text-green-300"}
  }

  @stat_badge_labels %{
    active: "Active",
    warning: "Alert",
    info: "Info",
    success: "Good"
  }

  @status_card_colors %{
    healthy: %{bg: "bg-green-500/10", text: "text-green-300"},
    secure: %{bg: "bg-blue-500/10", text: "text-blue-300"},
    clean: %{bg: "bg-green-500/10", text: "text-green-300"},
    checking: %{bg: "bg-yellow-500/10", text: "text-yellow-300"}
  }

  @status_card_labels %{
    healthy: "Healthy",
    secure: "Secure",
    clean: "Clean",
    checking: "Checking"
  }

  @default_badge_color %{bg: "bg-gray-950", text: "text-gray-300"}

  # -- feature_card --

  @doc """
  Clickable navigation card with a gradient icon, description, and feature checklist.

  Designed for presenting a set of options the user can choose from, such as
  analysis types, tool categories, or feature areas.

  ## Examples

      <.feature_card
        title="Infrastructure Simulation"
        description="Multi-agent domain intelligence"
        icon="building-office"
        href={~p"/hub/osint/analyze/domain"}
        features={["Threat modeling", "Risk assessment"]}
        color="from-green-600 to-green-700"
      />
  """
  attr :title, :string, required: true, doc: "Card heading text"
  attr :description, :string, required: true, doc: "Short description paragraph"
  attr :icon, :string, required: true, doc: "Heroicon name without 'hero-' prefix"
  attr :href, :string, required: true, doc: "Navigation target path"
  attr :features, :list, required: true, doc: "List of feature bullet strings"
  attr :color, :string, default: "from-blue-600 to-blue-700", doc: "Tailwind gradient classes for icon background"

  @spec feature_card(term()) :: term()
  def feature_card(assigns) do
    ~H"""
    <.link
      navigate={@href}
      class="block p-6 bg-white/[0.03] border border-white/5 rounded-lg shadow hover:shadow-xl transition-all duration-200 group hover:border-blue-600 hover:scale-[1.02]"
    >
      <div class="flex items-center mb-4">
        <div class={"w-12 h-12 rounded-lg bg-gradient-to-br #{@color} flex items-center justify-center mr-4 shadow-md group-hover:shadow-lg transition-shadow duration-200"}>
          <.icon name={"hero-#{@icon}"} class="w-6 h-6 text-white" />
        </div>
        <div class="flex-1">
          <h3 class="text-lg font-semibold text-white group-hover:text-blue-400 transition-colors duration-200">
            {@title}
          </h3>
        </div>
      </div>
      <p class="text-gray-400 text-sm mb-4 leading-relaxed">
        {@description}
      </p>
      <ul class="space-y-2">
        <li :for={feature <- @features} class="flex items-center text-sm text-gray-400">
          <.icon name="hero-check-circle" class="w-4 h-4 text-green-400 mr-3 flex-shrink-0" />
          <span class="leading-relaxed">{feature}</span>
        </li>
      </ul>
    </.link>
    """
  end

  # -- stat_badge_card --

  @doc """
  Status card displaying a prominent count value with a semantic status badge.

  Used for intelligence summaries, metric overviews, and dashboards where a
  single number with status context is the primary information.

  ## Examples

      <.stat_badge_card
        title="Security Breaches"
        count="2"
        status={:warning}
        description="Email found in data breaches"
      />
  """
  attr :title, :string, required: true, doc: "Card heading text"
  attr :count, :string, required: true, doc: "Prominent value to display"

  attr :status, :atom,
    default: :info,
    values: [:active, :warning, :info, :success],
    doc: "Semantic status for badge color"

  attr :description, :string, required: true, doc: "Short context below the count"

  @spec stat_badge_card(term()) :: term()
  def stat_badge_card(assigns) do
    colors = Map.get(@stat_badge_colors, assigns.status, @default_badge_color)
    label = Map.get(@stat_badge_labels, assigns.status, "Neutral")
    assigns = assign(assigns, badge_classes: "#{colors.bg} #{colors.text}", badge_label: label)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow p-6">
      <div class="flex items-center justify-between mb-2">
        <h4 class="text-lg font-semibold text-white">{@title}</h4>
        <span class={"inline-flex items-center px-2 py-1 rounded-full text-xs font-medium #{@badge_classes}"}>
          {@badge_label}
        </span>
      </div>
      <div class="text-3xl font-bold text-white mb-1">{@count}</div>
      <p class="text-sm text-gray-300">{@description}</p>
    </div>
    """
  end

  # -- status_card --

  @doc """
  Compact status card with a semantic badge and description line.

  Used for health checks, domain analysis status indicators, and any context
  where a title + status + short description suffices.

  ## Examples

      <.status_card
        title="SSL Security"
        status={:secure}
        description="Certificate valid and configured"
      />

      <.status_card
        title="Threat Intel"
        status={:checking}
        description="Scanning blacklists..."
      />
  """
  attr :title, :string, required: true, doc: "Card heading text"
  attr :status, :atom, default: :checking, values: [:healthy, :secure, :clean, :checking], doc: "Semantic status"
  attr :description, :string, required: true, doc: "Short context text"

  @spec status_card(term()) :: term()
  def status_card(assigns) do
    colors = Map.get(@status_card_colors, assigns.status, @default_badge_color)
    label = Map.get(@status_card_labels, assigns.status, "Unknown")
    assigns = assign(assigns, badge_classes: "#{colors.bg} #{colors.text}", badge_label: label)

    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow p-6">
      <div class="flex items-center justify-between mb-2">
        <h4 class="text-lg font-semibold text-white">{@title}</h4>
        <span class={"inline-flex items-center px-2 py-1 rounded-full text-xs font-medium #{@badge_classes}"}>
          {@badge_label}
        </span>
      </div>
      <p class="text-sm text-gray-300">{@description}</p>
    </div>
    """
  end
end
