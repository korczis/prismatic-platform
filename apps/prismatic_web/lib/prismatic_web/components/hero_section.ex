# TACH:EXEMPT - Pure UI presentation component, no business logic
# DOCS:NO_DOC_OK - @doc exists but attrs push it >3 lines from def (Phoenix pattern)
# KNOW:INTERNAL - Internal UI component, not a domain concept
defmodule PrismaticWeb.Components.HeroSection do
  @moduledoc """
  Unified hero section component for landing-style pages.

  Provides a consistent hero pattern with gradient backgrounds,
  animated elements, and CTA slots. Used by landing pages,
  product pages, and feature showcases.

  ## Examples

      <.hero_section title="Due Diligence Platform" subtitle="Comprehensive M&A investigation toolkit">
        <:cta>
          <.link navigate="/hub/dd/investigate" class="btn-primary">Start Investigation</.link>
        </:cta>
      </.hero_section>

      <.hero_section
        title="OSINT Intelligence"
        subtitle="127 sources, real-time monitoring"
        gradient="from-blue-900 via-indigo-800 to-slate-900"
        min_height="min-h-[70vh]"
      >
        <:badge>
          <span class="text-indigo-400">New</span> Advanced threat detection
        </:badge>
        <:cta>
          <button class="btn-primary">Explore</button>
          <button class="btn-secondary">Learn More</button>
        </:cta>
        <:visual>
          <div id="risk-gauge" phx-hook="RiskGauge"></div>
        </:visual>
      </.hero_section>
  """

  use Phoenix.Component

  # ---------------------------------------------------------------------------
  # hero_section/1
  # ---------------------------------------------------------------------------

  @doc """
  Renders a landing-page hero section with consistent styling.
  """
  attr :title, :string, required: true
  attr :subtitle, :string, default: nil
  attr :gradient, :string, default: "from-indigo-900 via-blue-800 to-slate-900"
  attr :min_height, :string, default: "min-h-[80vh]"
  attr :container_width, :string, default: "max-w-screen-xl"
  attr :class, :string, default: ""
  attr :rest, :global

  slot :badge, doc: "Optional badge/pill above the title"
  slot :cta, doc: "Call-to-action buttons below subtitle"
  slot :visual, doc: "Optional right-side visual element (chart, animation, etc.)"
  slot :inner_block, doc: "Additional content below CTA"

  @spec hero_section(map()) :: Phoenix.LiveView.Rendered.t()
  def hero_section(assigns) do
    has_visual = assigns.visual != []

    assigns = assign(assigns, :has_visual, has_visual)

    ~H"""
    <section class={["relative overflow-hidden flex items-center", "bg-gradient-to-br #{@gradient}", @min_height, @class]} {@rest}>
      <%!-- Ambient glow effect --%>
      <div class="absolute top-1/4 left-1/2 -translate-x-1/2 w-[600px] h-[600px] bg-indigo-500/10 rounded-full blur-[120px] pointer-events-none">
      </div>

      <div class={["relative z-10 px-4 py-16 mx-auto lg:py-28", @container_width]}>
        <div class={if @has_visual, do: "grid lg:grid-cols-12 gap-12 items-center", else: ""}>
          <%!-- Text content --%>
          <div class={if @has_visual, do: "lg:col-span-7", else: "max-w-3xl mx-auto text-center"}>
            <%!-- Badge --%>
            <div :if={@badge != []} class="mb-8">
              <span class="inline-flex items-center gap-2 px-3 py-1.5 text-xs font-medium text-white/90 bg-white/10 backdrop-blur-sm rounded-full border border-white/10">
                {render_slot(@badge)}
              </span>
            </div>

            <%!-- Title --%>
            <h1 class="text-4xl md:text-5xl lg:text-6xl font-extrabold tracking-tight text-white mb-6">
              {@title}
            </h1>

            <%!-- Subtitle --%>
            <p :if={@subtitle} class="text-lg md:text-xl text-gray-300 mb-8 max-w-2xl">
              {@subtitle}
            </p>

            <%!-- CTA buttons --%>
            <div :if={@cta != []} class="flex flex-col sm:flex-row gap-4 sm:items-center">
              {render_slot(@cta)}
            </div>
          </div>

          <%!-- Visual element --%>
          <div :if={@has_visual} class="lg:col-span-5">
            {render_slot(@visual)}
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
end
