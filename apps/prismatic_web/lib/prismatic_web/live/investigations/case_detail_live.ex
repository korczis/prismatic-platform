defmodule PrismaticWeb.InvestigationCaseDetailLive do
  @moduledoc """
  Investigation Case Detail - Individual case view with workflow tracking

  Status: SKELETON - Implementation in progress
  Router: /investigations/cases/:case_id
  Priority: medium
  TODO: ARCHER-SUPREME-002
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Case Detail")
      |> assign(:loading, false)
      |> assign(:case, nil)
      |> assign(:workflow_status, "pending")
      |> assign(:sources, [])
      |> assign(:evidence, [])

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"case_id" => case_id}, _uri, socket) do
    {:noreply, assign(socket, :case_id, case_id)}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-white dark:bg-gray-900">
      <div class="mb-6">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
          {@page_title}
        </h1>
        <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
          Investigation case workflow and evidence tracking
        </p>
      </div>

      <div class="bg-gray-50 dark:bg-gray-800 rounded-lg p-6 mb-6">
        <div class="text-sm font-medium text-gray-600 dark:text-gray-400 mb-2">
          Case ID
        </div>
        <div class="text-lg font-mono text-gray-900 dark:text-white">
          {assigns[:case_id] || "N/A"}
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
            d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"
          />
        </svg>
        <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">
          Case Details Coming Soon
        </h3>
        <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
          Full case details, workflow tracking, and evidence management will be available here.
        </p>
      </div>
    </div>
    """
  end
end
