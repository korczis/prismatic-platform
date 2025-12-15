defmodule PrismaticWeb.SourceTemplateDetailLive do
  @moduledoc """
  Source Template Detail - Individual template configuration and usage

  Status: SKELETON - Implementation in progress
  Router: /investigations/sources/templates/:template_id
  Priority: medium
  TODO: ARCHER-SUPREME-003
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Template Detail")
      |> assign(:loading, false)
      |> assign(:template, nil)
      |> assign(:usage_count, 0)

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"template_id" => template_id}, _uri, socket) do
    {:noreply, assign(socket, :template_id, template_id)}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-white dark:bg-gray-900">
      <div class="mb-6">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
          {@page_title}
        </h1>
        <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
          Template configuration and usage statistics
        </p>
      </div>

      <div class="bg-gray-50 dark:bg-gray-800 rounded-lg p-6 mb-6">
        <div class="text-sm font-medium text-gray-600 dark:text-gray-400 mb-2">
          Template ID
        </div>
        <div class="text-lg font-mono text-gray-900 dark:text-white">
          {Map.get(assigns, :template_id, "N/A")}
        </div>
      </div>

      <div class="rounded-lg border-2 border-dashed border-gray-300 dark:border-gray-700 p-12 text-center">
        <svg
          class="mx-auto h-12 w-12 text-gray-400"
          fill="none"
          stroke="currentColor"
          viewBox="0 0 24 24"
        >
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M7 21h10a2 2 0 002-2V9.414a1 1 0 00-.293-.707l-5.414-5.414A1 1 0 0012.586 3H7a2 2 0 00-2 2v14a2 2 0 002 2z"
          />
        </svg>
        <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">
          Template Details Coming Soon
        </h3>
        <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
          Full template configuration and usage tracking will be available here.
        </p>
      </div>
    </div>
    """
  end
end
