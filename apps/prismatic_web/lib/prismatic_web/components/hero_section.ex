# TACH:EXEMPT - Pure UI presentation component, no business logic
# DOCS:NO_DOC_OK - @doc exists but attrs push it >3 lines from def (Phoenix pattern)
# KNOW:INTERNAL - Internal UI component, not a domain concept
defmodule PrismaticWeb.Components.HeroSection do
  @moduledoc """
  Unified hero section component for all pages (Able-inspired, Prismatic-adapted).

  Provides two variants:
  - **Primary** (default): Full gradient background with ambient glow for landing/feature pages
  - **Compact**: Clean dark background with gradient text accent for sub-pages and tabs

  Every page in the platform MUST use this component as its first visual element.

  ## Examples

      <%!-- Primary hero for landing pages --%>
      <.hero_section
        title="Presales Analyzer"
        accent="Analyzer"
        subtitle="AI platform for presales automation"
        accent_gradient="from-blue-500 to-cyan-500"
      >
        <:badge>
          <span class="text-emerald-400">Live</span> Intelligence Platform
        </:badge>
        <:cta>
          <.hero_cta_primary navigate={~p"/hub/dashboard"}>Open Dashboard</.hero_cta_primary>
          <.hero_cta_secondary navigate={~p"/investigate"}>New Case</.hero_cta_secondary>
        </:cta>
      </.hero_section>

      <%!-- Compact hero for sub-pages/tabs --%>
      <.hero_section
        title="Knowledge"
        accent="Base"
        subtitle="Growing knowledge base with company profiles"
        variant="compact"
        accent_gradient="from-purple-500 to-pink-500"
        icon="hero-academic-cap"
      >
        <:stat value="142" label="Companies" color="text-blue-500" />
        <:stat value="38" label="Competitors" color="text-purple-500" />
        <:stat value="95" label="Technologies" color="text-cyan-500" />
      </.hero_section>
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents, only: [icon: 1]

  # ---------------------------------------------------------------------------
  # hero_section/1 - Unified hero for ALL pages
  # ---------------------------------------------------------------------------

  alias Phoenix.LiveView.Rendered

  @doc """
  Renders a hero section with consistent Able-inspired styling.

  ## Variants

  - `"primary"` (default): Full gradient background, larger text, ambient glow
  - `"compact"`: Clean dark bg, gradient text accent, smaller text, optional icon
  """
  attr :title, :string, required: true
  attr :accent, :string, default: nil, doc: "Word(s) in the title to render with gradient text"
  attr :subtitle, :string, default: nil
  attr :variant, :string, default: "primary", values: ["primary", "compact"]

  attr :accent_gradient, :string,
    default: "from-blue-500 to-cyan-500",
    doc: "Gradient for accent text (e.g. from-purple-500 to-pink-500)"

  attr :bg_gradient, :string,
    # Promo-aligned: flat black brutalist hero (matches sites/promo/templates/index.html:23).
    # Pages override via `bg_gradient={...}` for per-section accents if needed.
    default: "from-gray-950 via-black to-gray-950",
    doc: "Background gradient (primary variant only)"

  attr :icon, :string, default: nil, doc: "Heroicon name for compact variant (e.g. hero-academic-cap)"
  attr :container_width, :string, default: "max-w-5xl"
  attr :class, :string, default: ""
  attr :rest, :global

  slot :badge, doc: "Optional badge/pill above the title"
  slot :cta, doc: "Call-to-action buttons below subtitle"

  slot :stat, doc: "Stat cards below hero (compact variant)" do
    attr :value, :string, required: true
    attr :label, :string, required: true
    attr :color, :string
  end

  slot :visual, doc: "Optional right-side visual element (primary variant)"
  slot :inner_block, doc: "Additional content below hero"

  @spec hero_section(map()) :: Rendered.t()
  def hero_section(assigns) do
    has_visual = assigns.visual != []

    assigns = assign(assigns, :has_visual, has_visual)

    case assigns.variant do
      "compact" -> hero_compact(assigns)
      _ -> hero_primary(assigns)
    end
  end

  # ---------------------------------------------------------------------------
  # Primary variant - full gradient background hero
  # ---------------------------------------------------------------------------

  defp hero_primary(assigns) do
    ~H"""
    <section
      class={["relative overflow-hidden", "bg-gradient-to-br #{@bg_gradient}", @class]}
      data-hero="primary"
      {@rest}
    >
      <%!-- Ambient glow — promo-aligned red brand accent (subtle) --%>
      <div class="absolute top-1/4 left-1/2 -translate-x-1/2 w-[600px] h-[600px] bg-red-500/5 rounded-full blur-[120px] pointer-events-none" />

      <div class={["relative z-10 px-4 py-16 mx-auto lg:py-24", @container_width]}>
        <div class={if @has_visual, do: "grid lg:grid-cols-12 gap-12 items-center", else: ""}>
          <div class={if @has_visual, do: "lg:col-span-7", else: "text-center"}>
            <%!-- Badge --%>
            <div :if={@badge != []} class="mb-6">
              <span class="inline-flex items-center gap-2 px-3 py-1.5 text-xs font-medium text-white/90 bg-white/10 backdrop-blur-sm rounded-full border border-white/10">
                {render_slot(@badge)}
              </span>
            </div>

            <%!-- Title with optional gradient accent --%>
            <h1 class="text-4xl sm:text-6xl font-black tracking-tight text-white leading-tight mb-6">
              <%= if @accent do %>
                {String.replace(@title, @accent, "")}
                <span class={"bg-gradient-to-r #{@accent_gradient} bg-clip-text text-transparent"}>
                  {@accent}
                </span>
              <% else %>
                {@title}
              <% end %>
            </h1>

            <%!-- Subtitle --%>
            <p :if={@subtitle} class="text-lg sm:text-xl text-gray-300 mb-8 max-w-2xl leading-relaxed mx-auto">
              {@subtitle}
            </p>

            <%!-- CTA buttons --%>
            <div :if={@cta != []} class="flex flex-wrap justify-center gap-3 pt-2">
              {render_slot(@cta)}
            </div>
          </div>

          <%!-- Visual element --%>
          <div :if={@has_visual} class="lg:col-span-5">
            {render_slot(@visual)}
          </div>
        </div>

        <%!-- Stat cards below hero content --%>
        <div :if={@stat != []} class="grid grid-cols-2 sm:grid-cols-4 gap-4 mt-12">
          <div
            :for={stat <- @stat}
            class="bg-white/5 border border-white/10 rounded-xl p-4 text-center hover:border-white/20 transition-colors"
          >
            <div class={["text-2xl sm:text-3xl font-black leading-none", stat[:color] || "text-white"]}>
              {stat.value}
            </div>
            <div class="text-xs text-gray-400 uppercase tracking-wider mt-1.5 font-medium">
              {stat.label}
            </div>
          </div>
        </div>

        <%!-- Additional content --%>
        <div :if={@inner_block != []}>
          {render_slot(@inner_block)}
        </div>
      </div>
    </section>
    """
  end

  # ---------------------------------------------------------------------------
  # Compact variant - clean dark bg with gradient text
  # ---------------------------------------------------------------------------

  defp hero_compact(assigns) do
    ~H"""
    <section
      class={["text-center space-y-5 py-10 sm:py-14", @class]}
      data-hero="compact"
      {@rest}
    >
      <%!-- Optional icon --%>
      <div :if={@icon} class="flex justify-center mb-4">
        <span class={"w-16 h-16 #{accent_icon_color(@accent_gradient)}"}>
          <.icon name={@icon} class="w-16 h-16" />
        </span>
      </div>

      <%!-- Badge --%>
      <div :if={@badge != []} class="flex justify-center">
        <span class="inline-flex items-center gap-2 px-3 py-1.5 text-xs font-medium text-gray-300 bg-white/5 dark:bg-white/5 rounded-full border border-gray-700">
          {render_slot(@badge)}
        </span>
      </div>

      <%!-- Title with gradient accent --%>
      <h1 class="text-3xl sm:text-5xl font-black tracking-tight text-white leading-tight">
        <%= if @accent do %>
          {String.replace(@title, @accent, "")}
          <span class={"bg-gradient-to-r #{@accent_gradient} bg-clip-text text-transparent"}>
            {@accent}
          </span>
        <% else %>
          {@title}
        <% end %>
      </h1>

      <%!-- Subtitle --%>
      <p :if={@subtitle} class="text-lg text-gray-400 max-w-2xl mx-auto leading-relaxed">
        {@subtitle}
      </p>

      <%!-- CTA buttons --%>
      <div :if={@cta != []} class="flex flex-wrap justify-center gap-3 pt-4">
        {render_slot(@cta)}
      </div>

      <%!-- Stat cards --%>
      <div :if={@stat != []} class={["grid gap-4 pt-4", stat_grid_cols(length(@stat))]}>
        <div
          :for={stat <- @stat}
          class="bg-gray-900 border border-gray-800 rounded-xl p-4 text-center hover:border-gray-700 transition-colors"
        >
          <div class={["text-2xl sm:text-3xl font-black leading-none", stat[:color] || "text-white"]}>
            {stat.value}
          </div>
          <div class="text-xs text-gray-400 uppercase tracking-wider mt-1.5 font-medium">
            {stat.label}
          </div>
        </div>
      </div>

      <%!-- Additional content --%>
      <div :if={@inner_block != []}>
        {render_slot(@inner_block)}
      </div>
    </section>
    """
  end

  # ---------------------------------------------------------------------------
  # CTA Button helpers - DRY button styling
  # ---------------------------------------------------------------------------

  @doc """
  Primary CTA button (white background, dark text).
  """
  attr :navigate, :string, default: nil
  attr :href, :string, default: nil
  attr :class, :string, default: ""
  attr :rest, :global
  slot :inner_block, required: true

  @spec hero_cta_primary(map()) :: Rendered.t()
  def hero_cta_primary(assigns) do
    ~H"""
    <.link
      navigate={@navigate}
      href={@href}
      class={[
        "inline-flex items-center justify-center px-7 py-3.5 text-sm font-semibold text-gray-950 rounded-lg bg-white hover:bg-gray-100 transition-all duration-200 shadow-lg",
        @class
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
      <svg class="w-4 h-4 ml-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
      </svg>
    </.link>
    """
  end

  @doc """
  Secondary CTA button (transparent with border).
  """
  attr :navigate, :string, default: nil
  attr :href, :string, default: nil
  attr :class, :string, default: ""
  attr :rest, :global
  slot :inner_block, required: true

  @spec hero_cta_secondary(map()) :: Rendered.t()
  def hero_cta_secondary(assigns) do
    ~H"""
    <.link
      navigate={@navigate}
      href={@href}
      class={[
        "inline-flex items-center justify-center px-7 py-3.5 text-sm font-semibold text-gray-300 border border-white/10 rounded-lg hover:bg-white/5 hover:text-white transition-all duration-200",
        @class
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </.link>
    """
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  defp stat_grid_cols(count) when count <= 2, do: "grid-cols-2"
  defp stat_grid_cols(count) when count <= 4, do: "grid-cols-2 sm:grid-cols-4"
  defp stat_grid_cols(count) when count <= 6, do: "grid-cols-2 sm:grid-cols-3 lg:grid-cols-6"
  defp stat_grid_cols(_), do: "grid-cols-2 sm:grid-cols-4"

  defp accent_icon_color(gradient) do
    cond do
      String.contains?(gradient, "purple") -> "text-purple-500"
      String.contains?(gradient, "blue") -> "text-blue-500"
      String.contains?(gradient, "green") or String.contains?(gradient, "emerald") -> "text-green-500"
      String.contains?(gradient, "red") or String.contains?(gradient, "rose") -> "text-red-500"
      String.contains?(gradient, "cyan") or String.contains?(gradient, "teal") -> "text-cyan-500"
      String.contains?(gradient, "orange") or String.contains?(gradient, "amber") -> "text-orange-500"
      String.contains?(gradient, "pink") -> "text-pink-500"
      # Promo-aligned default: red brand accent (was indigo).
      true -> "text-red-500"
    end
  end
end
