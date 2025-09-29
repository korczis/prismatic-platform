defmodule PrismaticWeb.Components.PageHeader do
  @moduledoc """
  Standardized Flowbite page header component.

  This component follows Flowbite design system principles and provides
  consistent styling across all LiveViews.
  """
  use Phoenix.Component

  import PrismaticWeb.Components.TypographyComponents

  @doc """
  Renders a standardized Flowbite page header.

  ## Examples

      <.page_header
        title="🔍 Email Investigation Hub"
        subtitle="Comprehensive email intelligence gathering and analysis platform" />

      <.page_header
        title="🛡️ System Health"
        subtitle="Real-time monitoring and performance metrics"
        class="mb-6" />
  """
  attr :title, :string, required: true, doc: "the page title with optional emoji/icon"
  attr :subtitle, :string, default: nil, doc: "the page subtitle/description"
  attr :class, :string, default: "mb-8", doc: "additional CSS classes for the container"
  attr :rest, :global, doc: "additional HTML attributes"

  def page_header(assigns) do
    ~H"""
    <div
      class={[
        "bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-6",
        @class
      ]}
      {@rest}
    >
      <.heading level={1} class="mb-2">
        {@title}
      </.heading>
      <.body_text :if={@subtitle} color={:secondary} class="mt-0">
        {@subtitle}
      </.body_text>
    </div>
    """
  end
end
