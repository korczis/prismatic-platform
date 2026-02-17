defmodule PrismaticWeb.DD.CapitalLive do
  @moduledoc """
  Capital Due Diligence landing page with scope gate and qualification.

  This LiveView provides the entry point for high-stakes M&A and capital
  transaction due diligence. It includes clear scope definition and
  qualification criteria to filter appropriate use cases.
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Capital Due Diligence")
      |> assign(:meta_description, "High-stakes M&A and capital transaction due diligence with decision clarity")

    {:ok, socket}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50">
      <!-- Header -->
      <div class="bg-white border-b border-gray-200">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="py-6">
            <nav class="flex" aria-label="Breadcrumb">
              <ol class="flex items-center space-x-4">
                <li>
                  <div>
                    <.link navigate={~p"/dd"} class="text-gray-400 hover:text-gray-500">
                      <svg class="flex-shrink-0 h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
                        <path
                          fill-rule="evenodd"
                          d="M9.707 16.707a1 1 0 01-1.414 0l-6-6a1 1 0 010-1.414l6-6a1 1 0 011.414 1.414L5.414 9H17a1 1 0 110 2H5.414l4.293 4.293a1 1 0 010 1.414z"
                          clip-rule="evenodd"
                        />
                      </svg>
                      <span class="sr-only">Back</span>
                    </.link>
                  </div>
                </li>
                <li>
                  <div class="flex items-center">
                    <svg class="flex-shrink-0 h-5 w-5 text-gray-300" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    <span class="ml-4 text-sm font-medium text-gray-500">Capital Due Diligence</span>
                  </div>
                </li>
              </ol>
            </nav>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          <!-- Main Content -->
          <div class="lg:col-span-2">
            <!-- Hero Section -->
            <div class="bg-white rounded-lg shadow-sm border border-gray-200 p-8 mb-8">
              <div class="text-center">
                <div class="mx-auto h-16 w-16 bg-blue-100 rounded-full flex items-center justify-center mb-4">
                  <svg class="h-8 w-8 text-blue-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                    />
                  </svg>
                </div>
                <h1 class="text-3xl font-bold text-gray-900 mb-4">
                  Capital Due Diligence
                </h1>
                <p class="text-xl text-gray-600 mb-6">
                  Decision Clarity for High-Stakes Transactions
                </p>
                <p class="text-gray-500 max-w-2xl mx-auto">
                  Structured risk assessment and decision frameworks for M&A, investments,
                  and strategic partnerships. Evidence-based analysis with deterministic
                  executive summaries.
                </p>
              </div>
            </div>
            
    <!-- What This Is -->
            <div class="bg-white rounded-lg shadow-sm border border-gray-200 p-6 mb-8">
              <h2 class="text-lg font-semibold text-gray-900 mb-4 flex items-center">
                <svg class="h-5 w-5 text-green-500 mr-2" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                    clip-rule="evenodd"
                  />
                </svg>
                What This Platform Provides
              </h2>
              <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
                <div class="flex items-start">
                  <div class="flex-shrink-0">
                    <div class="h-2 w-2 bg-green-400 rounded-full mt-2"></div>
                  </div>
                  <div class="ml-3">
                    <p class="text-sm text-gray-600">
                      <span class="font-medium">Structural Risk Assessment</span> —
                      Dependency analysis, governance evaluation, operational fragility
                    </p>
                  </div>
                </div>
                <div class="flex items-start">
                  <div class="flex-shrink-0">
                    <div class="h-2 w-2 bg-green-400 rounded-full mt-2"></div>
                  </div>
                  <div class="ml-3">
                    <p class="text-sm text-gray-600">
                      <span class="font-medium">Reputational Risk Analysis</span> —
                      Stakeholder perception, media exposure, regulatory compliance
                    </p>
                  </div>
                </div>
                <div class="flex items-start">
                  <div class="flex-shrink-0">
                    <div class="h-2 w-2 bg-green-400 rounded-full mt-2"></div>
                  </div>
                  <div class="ml-3">
                    <p class="text-sm text-gray-600">
                      <span class="font-medium">Executive Decision Frames</span> —
                      Three-scenario analysis with clear recommendations
                    </p>
                  </div>
                </div>
                <div class="flex items-start">
                  <div class="flex-shrink-0">
                    <div class="h-2 w-2 bg-green-400 rounded-full mt-2"></div>
                  </div>
                  <div class="ml-3">
                    <p class="text-sm text-gray-600">
                      <span class="font-medium">Audit-Ready Documentation</span> —
                      Evidence-based findings with source traceability
                    </p>
                  </div>
                </div>
              </div>
            </div>
            
    <!-- CTA Section -->
            <div class="bg-blue-50 border border-blue-200 rounded-lg p-6 text-center">
              <h3 class="text-lg font-semibold text-blue-900 mb-2">
                Ready to Begin Due Diligence?
              </h3>
              <p class="text-blue-700 mb-4">
                Start with our structured intake process to ensure proper scope and methodology.
              </p>
              <.link
                navigate={~p"/dd/capital/intake"}
                class="inline-flex items-center px-6 py-3 border border-transparent text-base font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 transition-colors"
              >
                <svg class="mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
                </svg>
                Start DD Intake
              </.link>
            </div>
          </div>
          
    <!-- Sidebar - Scope Gate -->
          <div class="lg:col-span-1">
            <!-- What This Is NOT -->
            <div class="bg-red-50 border border-red-200 rounded-lg p-6 mb-6">
              <h3 class="text-lg font-semibold text-red-900 mb-4 flex items-center">
                <svg class="h-5 w-5 text-red-500 mr-2" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M13.477 14.89A6 6 0 015.11 6.524l8.367 8.368zm1.414-1.414L6.524 5.11a6 6 0 018.367 8.367zM18 10a8 8 0 11-16 0 8 8 0 0116 0z"
                    clip-rule="evenodd"
                  />
                </svg>
                This Platform Does NOT Provide
              </h3>
              <ul class="space-y-3 text-sm text-red-800">
                <li class="flex items-start">
                  <svg class="h-4 w-4 text-red-500 mt-0.5 mr-2 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Legal due diligence or contract review
                </li>
                <li class="flex items-start">
                  <svg class="h-4 w-4 text-red-500 mt-0.5 mr-2 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Financial audit or accounting verification
                </li>
                <li class="flex items-start">
                  <svg class="h-4 w-4 text-red-500 mt-0.5 mr-2 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Small transactions under €1M
                </li>
                <li class="flex items-start">
                  <svg class="h-4 w-4 text-red-500 mt-0.5 mr-2 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Public OSINT crawling or data collection
                </li>
                <li class="flex items-start">
                  <svg class="h-4 w-4 text-red-500 mt-0.5 mr-2 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  General business intelligence research
                </li>
              </ul>
            </div>
            
    <!-- Qualification Checklist -->
            <div class="bg-blue-50 border border-blue-200 rounded-lg p-6">
              <h3 class="text-lg font-semibold text-blue-900 mb-4 flex items-center">
                <svg class="h-5 w-5 text-blue-600 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                  />
                </svg>
                Qualification Checklist
              </h3>
              <p class="text-blue-800 text-sm mb-4">
                Your transaction should meet these criteria for optimal value:
              </p>
              <ul class="space-y-3 text-sm">
                <li class="flex items-start">
                  <div class="flex-shrink-0 h-5 w-5 rounded border-2 border-blue-300 bg-white mt-0.5 mr-3 flex items-center justify-center">
                    <div class="h-2 w-2 bg-blue-500 rounded"></div>
                  </div>
                  <span class="text-blue-800">Transaction value €1M or higher</span>
                </li>
                <li class="flex items-start">
                  <div class="flex-shrink-0 h-5 w-5 rounded border-2 border-blue-300 bg-white mt-0.5 mr-3 flex items-center justify-center">
                    <div class="h-2 w-2 bg-blue-500 rounded"></div>
                  </div>
                  <span class="text-blue-800">Clear acquisition, investment, or partnership intent</span>
                </li>
                <li class="flex items-start">
                  <div class="flex-shrink-0 h-5 w-5 rounded border-2 border-blue-300 bg-white mt-0.5 mr-3 flex items-center justify-center">
                    <div class="h-2 w-2 bg-blue-500 rounded"></div>
                  </div>
                  <span class="text-blue-800">Authority to share transaction information</span>
                </li>
                <li class="flex items-start">
                  <div class="flex-shrink-0 h-5 w-5 rounded border-2 border-blue-300 bg-white mt-0.5 mr-3 flex items-center justify-center">
                    <div class="h-2 w-2 bg-blue-500 rounded"></div>
                  </div>
                  <span class="text-blue-800">Specific concerns about structural or reputational risk</span>
                </li>
                <li class="flex items-start">
                  <div class="flex-shrink-0 h-5 w-5 rounded border-2 border-blue-300 bg-white mt-0.5 mr-3 flex items-center justify-center">
                    <div class="h-2 w-2 bg-blue-500 rounded"></div>
                  </div>
                  <span class="text-blue-800">Need for executive decision framework</span>
                </li>
              </ul>

              <div class="mt-6 pt-4 border-t border-blue-200">
                <p class="text-xs text-blue-700">
                  <strong>Note:</strong>
                  If your requirements don't match this scope,
                  consider our
                  <.link navigate={~p"/dd/investigate"} class="underline hover:no-underline">
                    general investigation platform
                  </.link>
                  for broader OSINT and research capabilities.
                </p>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
