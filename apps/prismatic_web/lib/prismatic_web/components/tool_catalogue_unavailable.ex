defmodule PrismaticWeb.Components.ToolCatalogueUnavailable do
  @moduledoc """
  The explicit "tool catalogue unavailable" state for pages that list OSINT tools.

  `PrismaticOsintCore.ToolRegistry` is dormant whenever `prismatic_osint_core` does
  not auto-start it (dev and test today). A page that reads it through
  `PrismaticOsintCore.ToolRegistry.Guard` gets `{:error, reason}` and renders this
  notice instead of an empty tool list, so "the catalogue could not be read" is
  never shown as "there are no tools" (GitLab #2114).

  ## Usage

      alias PrismaticWeb.Components.ToolCatalogueUnavailable

      <ToolCatalogueUnavailable.notice id="fusion-tool-catalogue-unavailable" reason={reason} />
  """

  use Phoenix.Component

  alias PrismaticOsintCore.ToolRegistry.Guard

  @doc """
  Renders the notice for `reason`, a `t:PrismaticOsintCore.ToolRegistry.Guard.reason/0`.
  """
  attr :id, :string, required: true
  attr :reason, :any, required: true
  attr :class, :string, default: ""

  @spec notice(map()) :: Phoenix.LiveView.Rendered.t()
  def notice(assigns) do
    assigns = assign(assigns, :explanation, Guard.describe(assigns.reason))

    ~H"""
    <div
      id={@id}
      role="status"
      data-tool-catalogue="unavailable"
      class={"rounded-lg border border-yellow-700/60 bg-yellow-950/30 p-4 text-sm #{@class}"}
    >
      <p class="font-medium text-yellow-200">OSINT tool catalogue unavailable</p>
      <p class="mt-1 text-yellow-300/80">
        {@explanation} No tools can be listed until it answers; this is not an empty catalogue.
      </p>
    </div>
    """
  end
end
