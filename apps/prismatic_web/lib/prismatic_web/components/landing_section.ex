# DOCS:EXEMPT - moduledoc covers all public component slots/attrs
defmodule PrismaticWeb.Components.LandingSection do
  @moduledoc """
  Reusable section shell for the public landing page.

  Encapsulates the visual grammar of the canonical "Modules" section
  (`<section id="modules">` in `decision_landing_live.ex`) so every other
  landing section follows the same shell:

    * outer `<section>`: `border-t border-white/[0.08] py-20 sm:py-24`
    * inner container: `mx-auto max-w-7xl px-4 sm:px-6 lg:px-8`
    * header row: optional eyebrow + responsive `text-2xl sm:text-3xl` h2,
      with an optional right-aligned trailing CTA
    * accessibility: matching `id` / `aria-labelledby` for each heading

  ## Slots

    * `:heading_extra` — content rendered after the h2 (e.g. a `<p>` subtitle)
    * `:trailing` — right-aligned content (e.g. "All articles →")
    * `:inner_block` — section body

  ## Example

      <.landing_section
        id="ecosystem"
        eyebrow="Ecosystem"
        title="Experiment. Learn. Integrate."
        heading_id="ecosystem-heading"
      >
        <:heading_extra>
          <p class="mt-4 text-gray-400">
            Six interconnected surfaces for every stage of adoption.
          </p>
        </:heading_extra>
        ...body...
      </.landing_section>
  """
  use Phoenix.Component

  attr :id, :string, default: nil, doc: "Section anchor id (`<section id={...}>`)."
  attr :heading_id, :string, default: nil, doc: "Heading id wired to aria-labelledby."
  attr :eyebrow, :string, default: nil, doc: "Small uppercase kicker above the title."
  attr :title, :any, required: true, doc: "Section h2 (string or rendered HEEx)."
  attr :class, :string, default: "", doc: "Extra classes appended to the <section>."
  attr :inner_class, :string, default: "", doc: "Extra classes on the inner container."
  attr :variant, :atom, values: [:default, :centered, :flush], default: :default

  slot :heading_extra, doc: "Content rendered below the h2 (subtitle, meta)."

  slot :trailing,
    doc: "Right-aligned slot inside the header row (e.g. CTA link).",
    required: false

  slot :inner_block, required: true

  def landing_section(assigns) do
    ~H"""
    <section
      id={@id}
      class={[
        "border-t border-white/[0.08] py-20 sm:py-24",
        @class
      ]}
      aria-labelledby={@heading_id}
    >
      <div class={["mx-auto max-w-7xl px-4 sm:px-6 lg:px-8", @inner_class]}>
        <div class={[
          @variant == :centered && "max-w-2xl mx-auto text-center mb-10 sm:mb-12",
          @variant == :default && "flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between mb-10 sm:mb-12",
          @variant == :flush && "max-w-xl mb-10"
        ]}>
          <div class={[@variant != :centered && "max-w-xl"]}>
            <span
              :if={@eyebrow}
              class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-semibold uppercase tracking-widest text-red-600"
            >
              {@eyebrow}
            </span>
            <h2
              id={@heading_id}
              class={[
                "font-bold leading-tight text-white",
                "text-2xl sm:text-3xl",
                @eyebrow && "mt-4"
              ]}
            >
              {@title}
            </h2>
            <%= for extra <- @heading_extra do %>
              {render_slot(extra)}
            <% end %>
          </div>
          <%= for cta <- @trailing do %>
            <div class="shrink-0">{render_slot(cta)}</div>
          <% end %>
        </div>

        {render_slot(@inner_block)}
      </div>
    </section>
    """
  end
end
