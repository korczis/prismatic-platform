# TACH:EXEMPT - Pure presentation primitives, tested via prismatic_layout_test.exs
# DOCS:NO_DOC_OK - @doc bodies sit above attr declarations, Phoenix component pattern
# KNOW:INTERNAL - Internal UI primitives, no domain knowledge coverage
defmodule PrismaticWeb.Components.PrismaticLayout do
  @moduledoc """
  Unified layout primitives for the Prismatic design system.

  This module provides the variant-aware containers and page-grammar
  primitives documented in `docs/design/PRISMATIC_DESIGN_SYSTEM.md`.

  Companion modules already cover their own slots:

    * `PrismaticWeb.Components.HeroSection` — `<.hero_section>`
    * `PrismaticWeb.Components.PageHeader` — `<.page_header>`
    * `PrismaticWeb.Components.Tabs` — `<.tab_nav>`, `<.tab_nav_links>`
    * `PrismaticWeb.Components.UnifiedTable` — `<.unified_sidebar_layout>`,
      `<.unified_page_header>`, `<.unified_seo>`
    * `PrismaticWeb.Components.Density` — density presets

  This module fills the remaining gaps:

    * `inner_container/1` — six variants (marketing_full, content, app,
      dashboard, case_detail, docs_article)
    * `section/1` — content section with optional eyebrow/border/bg
    * `metadata_bar/1` — strip of timestamps/tags/author/status
    * `cta_group/1` — CTA button cluster
    * `card/1` — generic dark card with eyebrow/title/meta/actions

  ## Usage

      import PrismaticWeb.Components.PrismaticLayout

      <.inner_container variant={:case_detail}>
        <.page_header title="Acme Corp DD" />
        <.section eyebrow="Findings" title="Risk Profile">
          <.card title="Sanctions" meta="Updated 2h ago">
            <p>...</p>
          </.card>
        </.section>
        <.metadata_bar>
          <:item label="Updated">2 hours ago</:item>
          <:item label="Status">In review</:item>
        </.metadata_bar>
        <.cta_group>
          <:primary navigate={~p"/hub/dd/cases/123/investigate"}>Continue</:primary>
          <:secondary href={~p"/hub/dd/cases"}>Back to cases</:secondary>
        </.cta_group>
      </.inner_container>
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents, only: [icon: 1]

  alias Phoenix.LiveView.Rendered

  # ---------------------------------------------------------------------------
  # inner_container/1 — variant-aware page wrapper
  # ---------------------------------------------------------------------------

  @container_classes %{
    marketing_full: "max-w-none",
    content: "max-w-screen-xl mx-auto px-4 sm:px-6 lg:px-8",
    app: "max-w-screen-2xl mx-auto p-4",
    dashboard: "max-w-none p-4",
    case_detail: "max-w-screen-xl mx-auto px-4 sm:px-6 lg:px-8",
    docs_article: "max-w-3xl mx-auto px-4 sm:px-6"
  }

  @typedoc "Container variant — see docs/design/PRISMATIC_DESIGN_SYSTEM.md §1.1"
  @type variant ::
          :marketing_full | :content | :app | :dashboard | :case_detail | :docs_article

  @doc """
  Renders a variant-aware page-content container.

  Six variants map to canonical width/padding combinations:

    * `:marketing_full` — landing pages, no width clamp
    * `:content` — articles, glossary terms (max 1280px)
    * `:app` — hub default (max 1536px)
    * `:dashboard` — wide analytics, no width clamp
    * `:case_detail` — DD/OSINT case views (max 1280px)
    * `:docs_article` — long-form prose (max 768px)

  Raises `KeyError` for unknown variants — silent fallback would mask config
  mistakes (NMND).

  ## Attributes

    * `:variant` (required) — one of the six atoms above
    * `:class` — additional Tailwind classes
    * `:rest` — additional HTML attributes
  """
  attr :variant, :atom,
    required: true,
    values: [:marketing_full, :content, :app, :dashboard, :case_detail, :docs_article]

  attr :class, :string, default: ""
  attr :rest, :global

  slot :inner_block, required: true

  @spec inner_container(map()) :: Rendered.t()
  def inner_container(assigns) do
    container_class = Map.fetch!(@container_classes, assigns.variant)

    assigns = assign(assigns, :container_class, container_class)

    ~H"""
    <div
      data-prismatic-container={@variant}
      class={[@container_class, @class]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # section/1 — content section with optional eyebrow/border/bg
  # ---------------------------------------------------------------------------

  @doc """
  Renders a content section block.

  ## Attributes

    * `:eyebrow` — small uppercase label above the title (e.g., "Findings")
    * `:title` — section heading (rendered as `<h2>`)
    * `:subtitle` — secondary description below the title
    * `:bordered` — wraps with `border border-white/5` (default false)
    * `:bg` — background variant: `:none` (default), `:panel` (gray-950 card)
    * `:class` — additional Tailwind classes
    * `:id` — element id for in-page anchor links

  ## Slots

    * `:inner_block` — section body
    * `:actions` — optional right-aligned controls next to the title
  """
  attr :eyebrow, :string, default: nil
  attr :title, :string, default: nil
  attr :subtitle, :string, default: nil
  attr :bordered, :boolean, default: false
  attr :bg, :atom, default: :none, values: [:none, :panel]
  attr :class, :string, default: ""
  attr :id, :string, default: nil
  attr :rest, :global

  slot :inner_block, required: true
  slot :actions

  @spec section(map()) :: Rendered.t()
  def section(assigns) do
    bg_class = section_bg_class(assigns.bg)
    border_class = if assigns.bordered, do: "border border-white/5 rounded-xl p-6", else: ""

    assigns =
      assigns
      |> assign(:bg_class, bg_class)
      |> assign(:border_class, border_class)
      |> assign(:has_header, assigns.eyebrow || assigns.title || assigns.subtitle)

    ~H"""
    <section
      id={@id}
      class={["space-y-4", @bg_class, @border_class, @class]}
      {@rest}
    >
      <div :if={@has_header} class="flex items-start justify-between gap-4">
        <div class="flex-1 min-w-0">
          <p :if={@eyebrow} class="text-xs font-semibold uppercase tracking-wider text-gray-400 mb-1">
            {@eyebrow}
          </p>
          <h2 :if={@title} class="text-xl sm:text-2xl font-bold text-white tracking-tight">
            {@title}
          </h2>
          <p :if={@subtitle} class="text-sm text-gray-400 mt-1">
            {@subtitle}
          </p>
        </div>
        <div :if={@actions != []} class="flex-shrink-0 flex items-center gap-2">
          {render_slot(@actions)}
        </div>
      </div>
      <div>
        {render_slot(@inner_block)}
      </div>
    </section>
    """
  end

  # ---------------------------------------------------------------------------
  # metadata_bar/1 — strip of label/value pairs
  # ---------------------------------------------------------------------------

  @doc """
  Renders a strip of label/value metadata items.

  Typical use: case page showing "Updated", "Status", "Owner", "Tags" inline.

  ## Slots

    * `:item` — each metadata item (one slot entry per cell)
      * `:label` (required) — small uppercase label (e.g., "Status")

  ## Example

      <.metadata_bar>
        <:item label="Updated">2 hours ago</:item>
        <:item label="Status">In review</:item>
        <:item label="Owner">tomas@example.com</:item>
      </.metadata_bar>
  """
  attr :class, :string, default: ""
  attr :rest, :global

  slot :item, required: true do
    attr :label, :string, required: true
  end

  @spec metadata_bar(map()) :: Rendered.t()
  def metadata_bar(assigns) do
    ~H"""
    <dl
      class={[
        "flex flex-wrap items-center gap-x-6 gap-y-3",
        "text-xs sm:text-sm border-t border-b border-white/5 py-3",
        @class
      ]}
      {@rest}
    >
      <div :for={item <- @item} class="flex flex-col min-w-0">
        <dt class="text-[11px] font-semibold uppercase tracking-wider text-gray-500">
          {item.label}
        </dt>
        <dd class="text-gray-200 mt-0.5 truncate">
          {render_slot(item)}
        </dd>
      </div>
    </dl>
    """
  end

  # ---------------------------------------------------------------------------
  # cta_group/1 — CTA button cluster
  # ---------------------------------------------------------------------------

  @doc """
  Renders a CTA button cluster (terminal call-to-action).

  Each `:primary` slot renders a high-contrast button (white bg, dark text).
  Each `:secondary` slot renders a low-contrast link-button (transparent with
  border).

  Either `:navigate` or `:href` MUST be set on each slot entry.

  ## Slots

    * `:primary` — primary CTAs (rendered first)
      * `:navigate` — LiveView navigate path
      * `:href` — external URL (use either navigate OR href)
    * `:secondary` — secondary CTAs (rendered after primaries)
      * `:navigate`, `:href` — same semantics

  ## Example

      <.cta_group>
        <:primary navigate={~p"/hub/dd/cases/new"}>Start a case</:primary>
        <:secondary href={~p"/glossary/due-diligence"}>What is DD?</:secondary>
      </.cta_group>
  """
  attr :align, :atom, default: :center, values: [:left, :center, :right]
  attr :class, :string, default: ""
  attr :rest, :global

  slot :primary do
    attr :navigate, :string
    attr :href, :string
  end

  slot :secondary do
    attr :navigate, :string
    attr :href, :string
  end

  @spec cta_group(map()) :: Rendered.t()
  def cta_group(assigns) do
    align_class = cta_align_class(assigns.align)
    assigns = assign(assigns, :align_class, align_class)

    ~H"""
    <div
      class={["flex flex-wrap gap-3 pt-2", @align_class, @class]}
      {@rest}
    >
      <.link
        :for={cta <- @primary}
        navigate={cta[:navigate]}
        href={cta[:href]}
        class={[
          "inline-flex items-center justify-center px-7 py-3.5",
          "text-sm font-semibold text-gray-950 rounded-lg",
          "bg-white hover:bg-gray-100 transition-all duration-200 shadow-lg",
          "focus:outline-none focus:ring-2 focus:ring-white/40 focus:ring-offset-2 focus:ring-offset-gray-950"
        ]}
      >
        {render_slot(cta)}
        <.icon name="hero-arrow-right" class="w-4 h-4 ml-2" />
      </.link>

      <.link
        :for={cta <- @secondary}
        navigate={cta[:navigate]}
        href={cta[:href]}
        class={[
          "inline-flex items-center justify-center px-7 py-3.5",
          "text-sm font-semibold text-gray-300 rounded-lg",
          "border border-white/10 hover:bg-white/5 hover:text-white",
          "transition-all duration-200",
          "focus:outline-none focus:ring-2 focus:ring-white/30 focus:ring-offset-2 focus:ring-offset-gray-950"
        ]}
      >
        {render_slot(cta)}
      </.link>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # card/1 — generic dark card
  # ---------------------------------------------------------------------------

  @doc """
  Renders a generic dark card with optional eyebrow/title/meta/actions.

  ## Attributes

    * `:eyebrow` — small uppercase label above the title
    * `:title` — card heading
    * `:meta` — secondary metadata text (e.g., "Updated 2h ago")
    * `:href` — if set, the entire card becomes a link (LiveView navigate)
    * `:tone` — color accent: `:default`, `:success`, `:warning`, `:danger`, `:info`
    * `:class` — additional Tailwind classes

  ## Slots

    * `:inner_block` — card body
    * `:actions` — optional right-aligned controls (e.g., status badge)
  """
  attr :eyebrow, :string, default: nil
  attr :title, :string, default: nil
  attr :meta, :string, default: nil
  attr :href, :string, default: nil
  attr :tone, :atom, default: :default, values: [:default, :success, :warning, :danger, :info]
  attr :class, :string, default: ""
  attr :rest, :global

  slot :inner_block
  slot :actions

  @spec card(map()) :: Rendered.t()
  def card(assigns) do
    tone_classes = card_tone_classes(assigns.tone)

    assigns =
      assigns
      |> assign(:tone_classes, tone_classes)
      |> assign(:has_header, assigns.eyebrow || assigns.title || assigns.meta)

    ~H"""
    <.link
      :if={@href}
      navigate={@href}
      class={[
        "block rounded-xl p-4 sm:p-5 transition-all duration-200",
        "hover:border-white/20 focus:outline-none focus:ring-2 focus:ring-white/20",
        @tone_classes,
        @class
      ]}
      {@rest}
    >
      <div :if={@has_header} class="flex items-start justify-between gap-3 mb-3">
        <div class="flex-1 min-w-0">
          <p
            :if={@eyebrow}
            class="text-[11px] font-semibold uppercase tracking-wider text-gray-500 mb-1"
          >
            {@eyebrow}
          </p>
          <h3 :if={@title} class="text-base font-semibold text-white truncate">
            {@title}
          </h3>
          <p :if={@meta} class="text-xs text-gray-400 mt-0.5">
            {@meta}
          </p>
        </div>
        <div :if={@actions != []} class="flex-shrink-0 flex items-center gap-2">
          {render_slot(@actions)}
        </div>
      </div>
      <div :if={@inner_block != []} class="text-sm text-gray-300">
        {render_slot(@inner_block)}
      </div>
    </.link>
    <div
      :if={!@href}
      class={[
        "rounded-xl p-4 sm:p-5",
        @tone_classes,
        @class
      ]}
      {@rest}
    >
      <div :if={@has_header} class="flex items-start justify-between gap-3 mb-3">
        <div class="flex-1 min-w-0">
          <p
            :if={@eyebrow}
            class="text-[11px] font-semibold uppercase tracking-wider text-gray-500 mb-1"
          >
            {@eyebrow}
          </p>
          <h3 :if={@title} class="text-base font-semibold text-white truncate">
            {@title}
          </h3>
          <p :if={@meta} class="text-xs text-gray-400 mt-0.5">
            {@meta}
          </p>
        </div>
        <div :if={@actions != []} class="flex-shrink-0 flex items-center gap-2">
          {render_slot(@actions)}
        </div>
      </div>
      <div :if={@inner_block != []} class="text-sm text-gray-300">
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  @spec section_bg_class(:none | :panel) :: String.t()
  defp section_bg_class(:none), do: ""
  defp section_bg_class(:panel), do: "bg-gray-950 shadow-lg rounded-xl border border-white/5 p-6"

  @spec cta_align_class(:left | :center | :right) :: String.t()
  defp cta_align_class(:left), do: "justify-start"
  defp cta_align_class(:center), do: "justify-center"
  defp cta_align_class(:right), do: "justify-end"

  @spec card_tone_classes(:default | :success | :warning | :danger | :info) :: String.t()
  defp card_tone_classes(:default), do: "bg-gray-900 border border-white/5"
  defp card_tone_classes(:success), do: "bg-emerald-950/30 border border-emerald-500/20"
  defp card_tone_classes(:warning), do: "bg-amber-950/30 border border-amber-500/20"
  defp card_tone_classes(:danger), do: "bg-red-950/30 border border-red-500/20"
  defp card_tone_classes(:info), do: "bg-blue-950/30 border border-blue-500/20"
end
