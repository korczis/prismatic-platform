defmodule PrismaticWeb.InvestigationCaseDashboardLive do
  @moduledoc """
  Investigation Case Dashboard - Multi-tenant case management overview

  Status: SKELETON - Implementation in progress
  Router: /investigations/cases
  Priority: medium
  TODO: ARCHER-SUPREME-002
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Investigation Cases")
      |> assign(:loading, false)
      |> assign(:cases, [])
      |> assign(:total_cases, 0)
      |> assign(:active_cases, 0)
      |> assign(:closed_cases, 0)

    {:ok, socket}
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
          Multi-tenant investigation case management
        </p>
      </div>

      <div class="grid grid-cols-1 md:grid-cols-3 gap-6 mb-6">
        <div class="bg-blue-50 dark:bg-blue-900/20 rounded-lg p-6">
          <div class="text-sm font-medium text-blue-600 dark:text-blue-400">
            Total Cases
          </div>
          <div class="mt-2 text-3xl font-bold text-blue-900 dark:text-blue-100">
            {@total_cases}
          </div>
        </div>

        <div class="bg-green-50 dark:bg-green-900/20 rounded-lg p-6">
          <div class="text-sm font-medium text-green-600 dark:text-green-400">
            Active Cases
          </div>
          <div class="mt-2 text-3xl font-bold text-green-900 dark:text-green-100">
            {@active_cases}
          </div>
        </div>

        <div class="bg-gray-50 dark:bg-gray-800 rounded-lg p-6">
          <div class="text-sm font-medium text-gray-600 dark:text-gray-400">
            Closed Cases
          </div>
          <div class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
            {@closed_cases}
          </div>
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
            d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
          />
        </svg>
        <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">
          Case Management UI Coming Soon
        </h3>
        <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
          Full case management interface with workflow tracking will be available here.
        </p>
      </div>
    </div>
    """
  end
end
