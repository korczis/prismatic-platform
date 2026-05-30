# TACH:EXEMPT - Pure presentation primitive, tested via page_shell_test.exs
# KNOW:INTERNAL - Internal UI shell primitive, no domain knowledge coverage
defmodule PrismaticWeb.Components.PageShell do
  @moduledoc """
  Centrální page shell pro všechny `/hub` stránky (Central page shell).

  ## 🇨🇿 Proč existuje

  Před tímto modulem renderoval `app.html.heex` obsah LiveView "nahý" — bez
  jednotného containeru. Každý z ~540 LiveView souborů si proto sám hand-codoval
  šířku containeru (`max-w-7xl`, `max-w-screen-xl`, `max-w-none`, …), padding a
  hlavičku. Výsledkem byl vizuální drift: stejné sidebar menu, ale každá stránka
  vypadala jinak.

  `page_shell/1` je jediný zdroj pravdy pro:

    * **responsive container** — mobile-first padding (`p-4 sm:p-6 lg:p-8`),
      konzistentní max-width centrování na velkých monitorech
    * **volitelnou hlavičku** — title + subtitle + breadcrumbs (deleguje na
      kanonický `PrismaticWeb.Components.PageHeader.page_header/1`)
    * **full-bleed escape** — stránky co řídí vlastní plátno (graph explorer,
      mapy, wide dashboardy) opt-out přes `full_bleed`

  Plně FLLM-compliant (čisté Tailwind utility, žádné inline styly), mobile-first.

  ## Použití v layoutu (default pro všechny stránky)

  `app.html.heex` obaluje `{@inner_content}` do `page_shell` a čte options z
  assigns. Stránka, která nic nenastaví, dostane jen sjednocený container (žádná
  hlavička → žádné zdvojení s vlastním `<h1>` legacy stránek).

  ## Opt-in hlavička (migrované stránky)

      def mount(_params, _session, socket) do
        {:ok,
         assign(socket,
           shell_title: "Breach Intelligence",
           shell_subtitle: "Continuous data-breach monitoring",
           shell_breadcrumbs: [
             %{label: "OSINT", href: ~p"/hub/osint"},
             %{label: "Breach Detection"}
           ]
         )}
      end

  Stránka pak SMAŽE svůj inline `<h1>`/container — o vše se postará shell.

  ## Full-bleed opt-out (graph, mapy)

      assign(socket, shell_full_bleed: true)

  ## Přímé volání v šabloně (alternativa k layout-mode)

      <.page_shell title="Cases" max_width={:narrow}>
        <.cases_table cases={@cases} />
      </.page_shell>
  """
  use Phoenix.Component

  import PrismaticWeb.Components.PageHeader, only: [page_header: 1]

  @max_width_classes %{
    wide: "max-w-screen-2xl",
    narrow: "max-w-screen-xl",
    prose: "max-w-3xl",
    full: "max-w-none"
  }

  @typedoc "Container max-width preset"
  @type max_width :: :wide | :narrow | :prose | :full

  @doc """
  Renders the central page shell.

  ## Attributes

    * `:full_bleed` — when `true`, skips the container + header and renders the
      inner block raw (for pages that own their full-width layout). Default `false`.
    * `:max_width` — container width preset: `:wide` (1536px, default),
      `:narrow` (1280px), `:prose` (768px), `:full` (no clamp).
    * `:title` — when set, renders a `page_header` above the content. Leave `nil`
      for legacy pages that render their own heading (avoids double headers).
    * `:subtitle` — secondary description, forwarded to `page_header`.
    * `:breadcrumbs` — ordered list of `%{label, href}` maps (last item is the
      current page, rendered without a link).
    * `:class` — extra Tailwind classes on the container.
    * `:rest` — additional HTML attributes on the container.

  ## Slots

    * `:inner_block` (required) — page content.
    * `:actions` — optional right-aligned header controls (only rendered when
      `:title` is set; forwarded to `page_header`).
  """
  attr :full_bleed, :boolean, default: false
  attr :max_width, :atom, default: :wide, values: [:wide, :narrow, :prose, :full]
  attr :title, :string, default: nil
  attr :subtitle, :string, default: nil
  attr :breadcrumbs, :list, default: []
  attr :class, :string, default: ""
  attr :rest, :global

  slot :inner_block, required: true
  slot :actions

  @spec page_shell(map()) :: Phoenix.LiveView.Rendered.t()
  def page_shell(assigns) do
    width_class = Map.fetch!(@max_width_classes, assigns.max_width)
    assigns = assign(assigns, :width_class, width_class)

    ~H"""
    <%= if @full_bleed do %>
      {render_slot(@inner_block)}
    <% else %>
      <div
        data-page-shell={@max_width}
        class={[
          @width_class,
          "mx-auto w-full px-4 py-4 sm:px-6 sm:py-6 lg:px-8 lg:py-8",
          @class
        ]}
        {@rest}
      >
        <.page_header
          :if={@title}
          title={@title}
          subtitle={@subtitle}
          breadcrumb_items={@breadcrumbs}
        >
          <:actions :if={@actions != []}>
            {render_slot(@actions)}
          </:actions>
        </.page_header>
        {render_slot(@inner_block)}
      </div>
    <% end %>
    """
  end
end
