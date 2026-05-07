defmodule PrismaticWeb.Components.Footer do
  @moduledoc """
  Reusable footer component for the Prismatic Platform.

  Provides a consistent footer across all layouts with the confidentiality
  notice and GHL License link. Eliminates footer HTML duplication between
  `app.html.heex`, `app_fullwidth.html.heex`, and any future layouts.

  ## Usage

      <.platform_footer />
      <.platform_footer glossary_href="/glossary" />

  ## Variants

  The footer adapts to its container - when placed inside `sm:ml-64`
  (sidebar layouts), it naturally centers within the content area.
  On public pages, it centers within the full viewport.
  """

  use Phoenix.Component
  use Gettext, backend: PrismaticWeb.Gettext

  @doc """
  Renders the platform footer with confidentiality notice and license link.

  ## Attributes

  - `glossary_href` - Path for the GHL License link. Defaults to `/hub/glossary`
    for sidebar layouts. Use `/glossary` for public pages.

  ## Examples

      <.platform_footer />
      <.platform_footer glossary_href="/glossary" />
  """
  attr :glossary_href, :string, default: "/hub/glossary"

  @spec platform_footer(map()) :: Phoenix.LiveView.Rendered.t()
  def platform_footer(assigns) do
    ~H"""
    <footer class="py-12 px-4 bg-gray-950 border-t border-white/5 text-center text-xs text-gray-500">
      <div class="max-w-screen-xl mx-auto">
        <p class="font-bold text-gray-400">{gettext("CONFIDENTIAL AND PROPRIETARY")}</p>
        <p class="mt-1 italic">
          {gettext("Property of Prismatic Platform. Unauthorized distribution prohibited.")}
        </p>
        <p class="mt-2">
          <.link navigate={@glossary_href} class="hover:text-indigo-400 transition-colors">
            {gettext("GHL License")}
          </.link>
        </p>
      </div>
    </footer>
    """
  end
end
