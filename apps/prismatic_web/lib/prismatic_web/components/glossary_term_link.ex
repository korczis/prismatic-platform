defmodule PrismaticWeb.Components.GlossaryTermLink do
  @moduledoc """
  Inline link to a glossary term, wired to the GlossaryHover JS hook.

  Renders an `<a>` to `/glossary/:slug` with the `data-glossary-hover` attribute
  and `phx-hook="GlossaryHover"` so the existing hover-card infrastructure
  (server-rendered via `PrismaticWeb.GlossaryHoverComponent`) lights up on
  pointer-over.

  ## Usage

      <.glossary_term_link slug="osint" />
      <.glossary_term_link slug="due-diligence" text="DD" />
      <.glossary_term_link slug="audit-trail" class="font-medium" />
      <.glossary_term_link slug="kyc" hover={false} />

  When `text` is omitted, the slug is humanized (`"actor-model"` → `"Actor model"`).
  """

  use Phoenix.Component
  use PrismaticWeb, :verified_routes

  attr :slug, :string, required: true, doc: "Glossary term slug, e.g. \"osint\""
  attr :text, :string, default: nil, doc: "Display text. Defaults to humanized slug."
  attr :class, :string, default: nil, doc: "Extra classes appended to defaults."
  attr :hover, :boolean, default: true, doc: "Enable hover-card hook. Default true."
  attr :rest, :global

  def glossary_term_link(assigns) do
    assigns =
      assigns
      |> assign_new(:display_text, fn -> assigns.text || humanize_slug(assigns.slug) end)
      |> assign_new(:link_class, fn ->
        base = "text-teal-400 hover:text-teal-300 underline decoration-dotted underline-offset-2"
        if assigns.class, do: base <> " " <> assigns.class, else: base
      end)

    ~H"""
    <.link
      navigate={~p"/glossary/#{@slug}"}
      class={@link_class}
      data-glossary-hover={if @hover, do: @slug, else: nil}
      phx-hook={if @hover, do: "GlossaryHover", else: nil}
      id={if @hover, do: "glossary-link-#{@slug}-#{System.unique_integer([:positive])}", else: nil}
      {@rest}
    >
      {@display_text}
    </.link>
    """
  end

  defp humanize_slug(slug) when is_binary(slug) do
    slug
    |> String.replace("-", " ")
    |> String.capitalize()
  end
end
