defmodule PrismaticWeb.KernelLayout do
  @moduledoc """
  Shared layout component for Kernel management pages.

  Provides consistent navigation tabs and styling across all kernel sections:
  - Overview: System health and telemetry
  - Blackboard: Knowledge management and message bus
  - Agents: Agent registry and health monitoring
  - LLM: Language model backends health
  - System: Low-level system metrics

  ## Usage

      defmodule PrismaticWeb.KernelOverviewLive do
        use PrismaticWeb, :live_view
        import PrismaticWeb.KernelLayout

        @spec render(term()) :: term()
        def render(assigns) do
          ~H\"""
          <.kernel_layout current_tab="overview" page_title="Kernel Overview">
            <div class="space-y-6">
              <!-- Your content here -->
            </div>
          </.kernel_layout>
          \"""
        end
      end

  ## Features

  - SEO-friendly navigation with proper URLs
  - Active tab highlighting
  - Consistent Flowbite styling
  - Responsive design
  - Breadcrumb navigation
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  @doc """
  Renders the kernel layout with navigation tabs.

  ## Assigns

  - `current_tab` (required) - The currently active tab
  - `page_title` (optional) - Page title for the header
  - `inner_block` (required) - Content to render inside the layout

  ## Examples

      <.kernel_layout current_tab="overview" page_title="System Overview">
        <p>Your content here</p>
      </.kernel_layout>
  """
  attr :current_tab, :string, required: true
  attr :page_title, :string, default: "Kernel Management"
  slot :inner_block, required: true

  @spec kernel_layout(term()) :: term()
  def kernel_layout(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <!-- Breadcrumb -->
          <nav class="flex py-4" aria-label="Breadcrumb">
            <ol class="flex items-center space-x-4">
              <li>
                <.link
                  navigate="/dashboard"
                  class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"
                >
                  Dashboard
                </.link>
              </li>
              <li>
                <svg
                  class="w-4 h-4 text-gray-400"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <path
                    fill-rule="evenodd"
                    d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                    clip-rule="evenodd"
                  />
                </svg>
              </li>
              <li>
                <span class="text-gray-700 dark:text-gray-300 font-medium">
                  Kernel
                </span>
              </li>
              <li>
                <svg
                  class="w-4 h-4 text-gray-400"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <path
                    fill-rule="evenodd"
                    d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                    clip-rule="evenodd"
                  />
                </svg>
              </li>
              <li>
                <span class="text-gray-500 dark:text-gray-400 capitalize">
                  {@current_tab}
                </span>
              </li>
            </ol>
          </nav>
          
    <!-- Page Header -->
          <div class="pb-4">
            <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
              {@page_title}
            </h1>
            <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
              Real-time kernel monitoring and management
            </p>
          </div>
          
    <!-- Tab Navigation -->
          <div class="border-b border-gray-200 dark:border-gray-700">
            <nav class="-mb-px flex space-x-8" aria-label="Tabs">
              <.kernel_tab
                name="overview"
                path="/kernel/overview"
                current_tab={@current_tab}
                icon="chart-bar"
              >
                Overview
              </.kernel_tab>

              <.kernel_tab
                name="blackboard"
                path="/kernel/blackboard"
                current_tab={@current_tab}
                icon="clipboard-document-list"
              >
                Blackboard
              </.kernel_tab>

              <.kernel_tab
                name="agents"
                path="/kernel/agents"
                current_tab={@current_tab}
                icon="users"
              >
                Agents
              </.kernel_tab>

              <.kernel_tab
                name="llm"
                path="/kernel/llm"
                current_tab={@current_tab}
                icon="cpu-chip"
              >
                LLM
              </.kernel_tab>

              <.kernel_tab
                name="system"
                path="/kernel/system"
                current_tab={@current_tab}
                icon="server"
              >
                System
              </.kernel_tab>
            </nav>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <main class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {render_slot(@inner_block)}
      </main>
    </div>
    """
  end

  # Renders a navigation tab.
  #
  # ## Assigns
  #
  # - `name` (required) - Tab identifier
  # - `path` (required) - Navigation path
  # - `current_tab` (required) - Currently active tab
  # - `icon` (required) - Heroicon name
  # - `inner_block` (required) - Tab label text
  attr :name, :string, required: true
  attr :path, :string, required: true
  attr :current_tab, :string, required: true
  attr :icon, :string, required: true
  slot :inner_block, required: true

  defp kernel_tab(assigns) do
    assigns = assign(assigns, :is_active, assigns.name == assigns.current_tab)

    ~H"""
    <.link
      navigate={@path}
      class={[
        "group inline-flex items-center px-1 py-4 border-b-2 font-medium text-sm whitespace-nowrap transition-colors duration-200",
        if(@is_active,
          do: "border-blue-500 text-blue-600 dark:text-blue-400 dark:border-blue-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300 dark:hover:border-gray-600"
        )
      ]}
      aria-current={if @is_active, do: "page", else: "false"}
    >
      <.icon
        name={@icon}
        class={
          Enum.join(
            [
              "w-5 h-5 mr-2 transition-colors duration-200",
              if(@is_active,
                do: "text-blue-500 dark:text-blue-400",
                else: "text-gray-400 group-hover:text-gray-500 dark:text-gray-500 dark:group-hover:text-gray-400"
              )
            ],
            " "
          )
        }
      />
      {render_slot(@inner_block)}
    </.link>
    """
  end
end
