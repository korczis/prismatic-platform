defmodule PrismaticWeb.Landing.CorporateDdLive do
  @moduledoc """
  Landing page for Corporate Due Diligence Engine product.

  Target audience: PE firms, M&A advisory, investment analysts
  Value proposition: Due Diligence za 24 hodin misto 7 dni
  Pilot price: 89,000 CZK for 5 DD reports + support

  Features:
  - Hero section with M&A focus
  - Problem/solution for PE workflow
  - Feature showcase
  - Pricing (pilot vs production)
  - Lead capture form
  - Social proof section
  - FAQ accordion
  - Stripe checkout integration
  """

  use PrismaticWeb, :public_live_view

  import PrismaticWeb.Components.GlossaryTermLink
  import PrismaticWeb.Components.PrismaticLayout, only: [inner_container: 1]

  alias PrismaticWeb.Components.UnifiedTable

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(
       UnifiedTable.unified_seo(
         page_title: "Corporate Due Diligence Engine | DD za 24 hodin místo 7 dní",
         description:
           "Corporate Due Diligence Engine — kompletní M&A due diligence za 24 hodin místo týdne. AI-powered prověřování firem, 233 agentů, české registry. Pilot 89,000 Kč.",
         image: "/images/og/corporate-dd.png",
         type: "website",
         current_url: PrismaticWeb.Endpoint.url() <> "/corporate-dd"
       )
     )
     |> assign(:current_page, :corporate_dd)
     |> assign(:lead_form, %{
       name: "",
       email: "",
       company: "",
       phone: "",
       use_case: "",
       submitted: false
     })
     |> assign(:show_contact_modal, false)
     |> assign(:faq_open, nil)}
  end

  @impl true
  def handle_event("toggle_faq", %{"index" => index}, socket) do
    index = String.to_integer(index)
    current = socket.assigns.faq_open
    new_open = if current != index, do: index
    {:noreply, assign(socket, :faq_open, new_open)}
  end

  @impl true
  def handle_event("open_contact_modal", _params, socket) do
    {:noreply, assign(socket, :show_contact_modal, true)}
  end

  @impl true
  def handle_event("close_contact_modal", _params, socket) do
    {:noreply, assign(socket, :show_contact_modal, false)}
  end

  @impl true
  def handle_event("update_lead_form", %{"field" => field, "value" => value}, socket) do
    field_atom = safe_to_lead_field_atom(field)
    lead_form = Map.put(socket.assigns.lead_form, field_atom, value)
    {:noreply, assign(socket, :lead_form, lead_form)}
  end

  @impl true
  def handle_event("submit_lead", _params, socket) do
    lead_form = socket.assigns.lead_form

    if lead_form.name != "" and lead_form.email != "" and lead_form.company != "" do
      lead_data = %{
        product: "corporate_dd",
        name: lead_form.name,
        email: lead_form.email,
        company: lead_form.company,
        phone: lead_form.phone,
        use_case: lead_form.use_case,
        submitted_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Store in LeadStore
      case PrismaticWeb.Leads.LeadStore.capture_lead(lead_data) do
        {:ok, lead_id} ->
          Logger.info("[CorporateDdLive] Lead captured: #{lead_id}")

        {:error, reason} ->
          Logger.error("[CorporateDdLive] Failed to capture lead: #{inspect(reason)}")
      end

      {:noreply,
       socket
       |> assign(:lead_form, Map.put(lead_form, :submitted, true))
       |> assign(:show_contact_modal, false)
       |> put_flash(:info, "Dekujeme! Ozveme se vam do 24 hodin.")}
    else
      {:noreply, put_flash(socket, :error, "Prosim vyplnte vsechna povinne pole.")}
    end
  end

  @impl true
  def handle_event("start_pilot_checkout", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_contact_modal, true)
     |> put_flash(:info, "Pro aktivaci pilotniho programu vas kontaktujeme.")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-white">
      <.inner_container variant={:marketing_full}>
        <!-- Hero Section -->
        <section class="relative min-h-[90vh] flex items-center bg-gradient-to-br from-emerald-900 via-teal-800 to-slate-900 overflow-hidden">
          <!-- Background pattern -->
          <div class="absolute inset-0 opacity-10">
            <svg class="w-full h-full" xmlns="http://www.w3.org/2000/svg">
              <defs>
                <pattern id="grid" width="60" height="60" patternUnits="userSpaceOnUse">
                  <path d="M 60 0 L 0 0 0 60" fill="none" stroke="white" stroke-width="0.5" />
                </pattern>
              </defs>
              <rect width="100%" height="100%" fill="url(#grid)" />
            </svg>
          </div>
          
    <!-- Floating elements -->
          <div class="absolute top-20 right-20 w-72 h-72 bg-emerald-500/20 rounded-full blur-3xl animate-pulse"></div>
          <div class="absolute bottom-20 left-20 w-96 h-96 bg-teal-500/10 rounded-full blur-3xl"></div>

          <div class="relative z-10 mx-auto max-w-screen-xl px-4 py-20">
            <div class="grid grid-cols-1 lg:grid-cols-2 gap-8 lg:gap-12 items-center">
              <!-- Left column - Copy -->
              <div>
                <div class="inline-flex items-center px-3 py-1 rounded-full bg-emerald-500/20 border border-emerald-400/30 text-emerald-300 text-sm mb-6">
                  <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Pro PE firmy a M&A advisory
                </div>

                <h1 class="text-4xl md:text-5xl lg:text-6xl font-bold text-white mb-6 leading-tight">
                  Due Diligence <span class="block text-emerald-400">za 24 hodin misto 7 dni</span>
                </h1>

                <p class="text-xl text-gray-400 mb-8 leading-relaxed">
                  Kompletni korporatni due diligence pro M&A transakce. Automatizovany screening
                  targetu, vlastnickych struktur, red flags a rizik. Vse za zlomek casu a nakladu.
                </p>

                <div class="flex flex-col sm:flex-row gap-4 mb-12">
                  <button
                    phx-click="start_pilot_checkout"
                    class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white bg-gradient-to-r from-emerald-400 to-teal-400 rounded-lg hover:from-emerald-300 hover:to-teal-300 focus:ring-4 focus:ring-emerald-500/50 transition-all duration-200 shadow-lg shadow-emerald-500/25"
                  >
                    <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                      />
                    </svg>
                    Spustit Pilot - 89,000 Kc
                  </button>

                  <.link
                    navigate={~p"/cfo-demo/cyber-risk/new"}
                    class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white border border-emerald-500/50 rounded-lg hover:bg-emerald-900/50 focus:ring-4 focus:ring-emerald-500/50 transition-all duration-200"
                  >
                    <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                      />
                    </svg>
                    Vyzkouset Zdarma
                  </.link>

                  <button
                    phx-click="open_contact_modal"
                    class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-gray-400 hover:text-white transition-all duration-200"
                  >
                    Sjednat Demo
                  </button>
                </div>
                
    <!-- Trust indicators -->
                <div class="flex items-center gap-8 text-gray-400">
                  <div class="flex items-center">
                    <svg class="w-5 h-5 mr-2 text-green-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    M&A Ready
                  </div>
                  <div class="flex items-center">
                    <svg class="w-5 h-5 mr-2 text-green-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    Red Flag Detection
                  </div>
                  <div class="flex items-center">
                    <svg class="w-5 h-5 mr-2 text-green-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    UBO Analysis
                  </div>
                </div>
              </div>
              
    <!-- Right column - Visual -->
              <div class="hidden lg:block">
                <div class="relative">
                  <!-- Mock dashboard preview -->
                  <div class="rounded-2xl border border-white/10 bg-gray-900 shadow-2xl backdrop-blur-sm p-6">
                    <div class="flex items-center gap-2 mb-4">
                      <div class="w-3 h-3 rounded-full bg-red-500"></div>
                      <div class="w-3 h-3 rounded-full bg-yellow-500"></div>
                      <div class="w-3 h-3 rounded-full bg-green-500"></div>
                      <span class="ml-4 text-gray-400 text-sm">DD Report - ABC Holding s.r.o.</span>
                    </div>
                    
    <!-- Mock content -->
                    <div class="space-y-4">
                      <div class="p-4 bg-gray-800/60 rounded-lg">
                        <div class="flex items-center justify-between mb-3">
                          <span class="text-white font-medium">Ownership Structure</span>
                          <span class="text-emerald-400 text-sm">Analyzed</span>
                        </div>
                        <div class="flex items-center gap-2">
                          <div class="flex-1 bg-slate-600 rounded-full h-2">
                            <div class="bg-emerald-500 h-2 rounded-full w-full"></div>
                          </div>
                          <span class="text-gray-400 text-sm">5 layers</span>
                        </div>
                      </div>

                      <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
                        <div class="p-3 bg-gray-800/60 rounded-lg text-center">
                          <div class="text-2xl font-bold text-white">12</div>
                          <div class="text-gray-400 text-sm">Related Entities</div>
                        </div>
                        <div class="p-3 bg-gray-800/60 rounded-lg text-center">
                          <div class="text-2xl font-bold text-orange-400">2</div>
                          <div class="text-gray-400 text-sm">Red Flags</div>
                        </div>
                      </div>

                      <div class="p-3 bg-orange-500/10 border border-orange-500/30 rounded-lg">
                        <div class="flex items-center text-orange-400 text-sm">
                          <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
                            <path
                              fill-rule="evenodd"
                              d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                              clip-rule="evenodd"
                            />
                          </svg>
                          Attention: Offshore entity detected in ownership chain
                        </div>
                      </div>
                    </div>

                    <div class="mt-4 pt-4 border-t border-white/10 flex items-center justify-between text-sm">
                      <span class="text-gray-400">Generated in 4h 32m</span>
                      <span class="text-emerald-400">87 sources analyzed</span>
                    </div>
                  </div>
                  
    <!-- Floating badge -->
                  <div class="absolute -top-4 -right-4 bg-gradient-to-r from-emerald-500 to-teal-500 text-white px-4 py-2 rounded-full text-sm font-medium shadow-lg">
                    7x rychleji
                  </div>
                </div>
              </div>
            </div>
          </div>
        </section>
        
    <!-- Problem/Solution Section -->
        <section class="border-b border-white/5 py-16 sm:py-20 lg:py-24 bg-gray-950">
          <div class="mx-auto max-w-screen-xl px-4">
            <div class="grid grid-cols-1 lg:grid-cols-2 gap-8 lg:gap-16">
              <!-- Problem -->
              <div>
                <div class="inline-flex items-center px-3 py-1 rounded-full bg-red-500/10 text-red-300 text-sm mb-6">
                  <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                    />
                  </svg>
                  Problem
                </div>
                <h2 class="text-3xl font-bold text-white mb-6">
                  Tradicni DD je pomaly a drahy
                </h2>
                <ul class="space-y-4">
                  <li class="flex items-start">
                    <svg
                      class="w-6 h-6 text-red-500 mr-3 flex-shrink-0 mt-0.5"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                    </svg>
                    <span class="text-gray-400">Korporatni DD trva typicky 5-10 pracovnich dni</span>
                  </li>
                  <li class="flex items-start">
                    <svg
                      class="w-6 h-6 text-red-500 mr-3 flex-shrink-0 mt-0.5"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                    </svg>
                    <span class="text-gray-400">Externi DD poskytovatele si uctují 150-300k Kc za report</span>
                  </li>
                  <li class="flex items-start">
                    <svg
                      class="w-6 h-6 text-red-500 mr-3 flex-shrink-0 mt-0.5"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                    </svg>
                    <span class="text-gray-400">Manualni prochazeni registru je nakladne a chybove</span>
                  </li>
                  <li class="flex items-start">
                    <svg
                      class="w-6 h-6 text-red-500 mr-3 flex-shrink-0 mt-0.5"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                    </svg>
                    <span class="text-gray-400">Komplexni vlastnicke struktury se tezko rozpadaji</span>
                  </li>
                </ul>
              </div>
              
    <!-- Solution -->
              <div>
                <div class="inline-flex items-center px-3 py-1 rounded-full bg-green-500/10 text-green-300 text-sm mb-6">
                  <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7" />
                  </svg>
                  Reseni
                </div>
                <h2 class="text-3xl font-bold text-white mb-6">
                  AI automatizuje 80% DD procesu
                </h2>
                <ul class="space-y-4">
                  <li class="flex items-start">
                    <svg
                      class="w-6 h-6 text-green-500 mr-3 flex-shrink-0 mt-0.5"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7" />
                    </svg>
                    <span class="text-gray-400">Kompletni DD za 24 hodin - 7x rychlejsi</span>
                  </li>
                  <li class="flex items-start">
                    <svg
                      class="w-6 h-6 text-green-500 mr-3 flex-shrink-0 mt-0.5"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7" />
                    </svg>
                    <span class="text-gray-400">Automaticky screening vicevrstvych vlastnickych struktur</span>
                  </li>
                  <li class="flex items-start">
                    <svg
                      class="w-6 h-6 text-green-500 mr-3 flex-shrink-0 mt-0.5"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7" />
                    </svg>
                    <span class="text-gray-400">Red flag detection a UBO identifikace</span>
                  </li>
                  <li class="flex items-start">
                    <svg
                      class="w-6 h-6 text-green-500 mr-3 flex-shrink-0 mt-0.5"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7" />
                    </svg>
                    <span class="text-gray-400">M&A ready reporty s grafem vztahu</span>
                  </li>
                </ul>
              </div>
            </div>
          </div>
        </section>
        
    <!-- Features Section -->
        <section class="border-b border-white/5 py-16 sm:py-20 lg:py-24 bg-gray-950">
          <div class="mx-auto max-w-screen-xl px-4">
            <div class="text-center mb-16">
              <h2 class="text-3xl md:text-4xl font-bold text-white mb-4">
                Vse co potrebujete pro M&A due diligence
              </h2>
              <p class="text-lg text-gray-400 max-w-2xl mx-auto">
                Kompletni proverovani firmy vcetne vlastnickych struktur, financni historie a rizikovych faktoru
              </p>
            </div>

            <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 lg:gap-8">
              <!-- Feature 1 -->
              <div class="bg-gray-800/60 rounded-xl p-8 hover:shadow-lg transition-shadow">
                <div class="w-14 h-14 bg-emerald-100 rounded-xl flex items-center justify-center mb-6">
                  <svg class="w-7 h-7 text-emerald-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
                    />
                  </svg>
                </div>
                <h3 class="text-xl font-bold text-white mb-3">Ownership Analysis</h3>
                <p class="text-gray-400 mb-4">
                  Kompletni mapa vlastnickych struktur vcetne UBO, offshore entit a propojeni.
                </p>
                <ul class="space-y-2 text-sm text-gray-500">
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Multi-layer tracing
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>UBO identifikace
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Offshore detection
                  </li>
                </ul>
              </div>
              
    <!-- Feature 2 -->
              <div class="bg-gray-800/60 rounded-xl p-8 hover:shadow-lg transition-shadow">
                <div class="w-14 h-14 bg-orange-100 rounded-xl flex items-center justify-center mb-6">
                  <svg class="w-7 h-7 text-orange-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
                    />
                  </svg>
                </div>
                <h3 class="text-xl font-bold text-white mb-3">Red Flag Detection</h3>
                <p class="text-gray-400 mb-4">
                  Automaticke odhaleni rizikovych faktoru, sankcnich zasahu a negativnich medii.
                </p>
                <ul class="space-y-2 text-sm text-gray-500">
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Sankce screening
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Insolvence, exekuce
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Negative news
                  </li>
                </ul>
              </div>
              
    <!-- Feature 3 -->
              <div class="bg-gray-800/60 rounded-xl p-8 hover:shadow-lg transition-shadow">
                <div class="w-14 h-14 bg-blue-100 rounded-xl flex items-center justify-center mb-6">
                  <svg class="w-7 h-7 text-blue-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                    />
                  </svg>
                </div>
                <h3 class="text-xl font-bold text-white mb-3">Financial Overview</h3>
                <p class="text-gray-400 mb-4">
                  Financni zdravi firmy, trend ukazatelu, srovnani s odvetvim.
                </p>
                <ul class="space-y-2 text-sm text-gray-500">
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Revenue trends
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Debt analysis
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Industry benchmark
                  </li>
                </ul>
              </div>
            </div>
          </div>
        </section>
        
    <!-- Pricing Section -->
        <section class="border-b border-white/5 py-16 sm:py-20 lg:py-24 bg-gray-950">
          <div class="mx-auto max-w-screen-xl px-4">
            <div class="text-center mb-16">
              <h2 class="text-3xl md:text-4xl font-bold text-white mb-4">
                Pilot Program pro M&A tymy
              </h2>
              <p class="text-lg text-gray-400 max-w-2xl mx-auto">
                Otestujte Corporate DD Engine na realnych transakcich s plnou podporou
              </p>
            </div>

            <div class="max-w-lg mx-auto">
              <div class="relative bg-gradient-to-br from-emerald-600 to-teal-600 rounded-2xl p-8 shadow-2xl">
                <!-- Popular badge -->
                <div class="absolute -top-4 left-1/2 transform -translate-x-1/2">
                  <span class="bg-yellow-400 text-yellow-900 px-4 py-1 rounded-full text-sm font-semibold">
                    Pro PE a M&A tymy
                  </span>
                </div>

                <div class="text-center mb-8 pt-4">
                  <h3 class="text-2xl font-bold text-white mb-2">M&A Pilot Package</h3>
                  <div class="flex items-baseline justify-center">
                    <span class="text-5xl font-bold text-white">89,000</span>
                    <span class="text-xl text-emerald-200 ml-2">Kc</span>
                  </div>
                  <p class="text-emerald-200 mt-2">jednorazove</p>
                </div>

                <ul class="space-y-4 mb-8">
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    5 kompletních DD reportu
                  </li>
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    Full ownership structure analysis
                  </li>
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    UBO + Red flag detection
                  </li>
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    3h onboarding + dedicated support
                  </li>
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    M&A ready export formaty
                  </li>
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    60 dni platnost
                  </li>
                </ul>

                <button
                  phx-click="start_pilot_checkout"
                  class="w-full py-4 bg-white text-emerald-600 font-semibold rounded-lg hover:bg-emerald-50 transition-colors"
                >
                  Aktivovat M&A Pilot
                </button>

                <p class="text-center text-emerald-200 text-sm mt-4">
                  Neomezeny pocet reportu od 49,900 Kc/mesic po pilotu
                </p>
              </div>
            </div>
          </div>
        </section>
        
    <!-- FAQ Section -->
        <section class="border-b border-white/5 py-16 sm:py-20 lg:py-24 bg-gray-950">
          <div class="max-w-3xl mx-auto px-4">
            <div class="text-center mb-16">
              <h2 class="text-3xl font-bold text-white mb-4">Caste dotazy</h2>
            </div>

            <div class="space-y-4">
              <%= for {faq, index} <- Enum.with_index(faqs()) do %>
                <div class="border border-white/10 rounded-lg overflow-hidden">
                  <button
                    phx-click="toggle_faq"
                    phx-value-index={index}
                    class="w-full flex items-center justify-between p-6 text-left bg-white hover:bg-gray-800/60"
                  >
                    <span class="font-medium text-white">{faq.question}</span>
                    <svg
                      class={"w-5 h-5 text-gray-500 transition-transform #{if @faq_open == index, do: "rotate-180"}"}
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
                    </svg>
                  </button>
                  <%= if @faq_open == index do %>
                    <div class="px-6 pb-6 text-gray-400">
                      {faq.answer}
                    </div>
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
        </section>
        
    <!-- Final CTA -->
        <section class="py-20 bg-gradient-to-r from-emerald-600 to-teal-600">
          <div class="max-w-4xl mx-auto px-4 text-center">
            <h2 class="text-3xl md:text-4xl font-bold text-white mb-6">
              Zrychlte vase M&A due diligence
            </h2>
            <p class="text-xl text-emerald-100 mb-10">
              Kompletni korporatni DD za 24 hodin misto tydne. Kontaktujte nas pro pilotni program.
            </p>
            <div class="flex flex-col sm:flex-row gap-4 justify-center">
              <.link
                navigate={~p"/cfo-demo/cyber-risk/new"}
                class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-emerald-700 bg-white rounded-lg hover:bg-emerald-50 transition-colors shadow-lg"
              >
                Vyzkouset Investigaci Zdarma
              </.link>
              <button
                phx-click="start_pilot_checkout"
                class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white border border-white/50 rounded-lg hover:bg-white/10 transition-colors"
              >
                Spustit Pilot - 89,000 Kc
              </button>
              <button
                phx-click="open_contact_modal"
                class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white/70 hover:text-white transition-colors"
              >
                Mam dotaz
              </button>
            </div>
          </div>
        </section>
        
    <!-- Related glossary terms -->
        <section class="border-b border-white/5 bg-gray-900/40 py-12" aria-label="Related glossary terms">
          <div class="mx-auto max-w-screen-xl px-4">
            <h2 class="text-xs font-medium uppercase tracking-widest text-gray-500 mb-4">
              Related concepts
            </h2>
            <div class="flex flex-wrap gap-x-6 gap-y-3 text-sm">
              <.glossary_term_link slug="due-diligence" />
              <.glossary_term_link slug="beneficial-ownership" />
              <.glossary_term_link slug="entity-resolution" />
              <.glossary_term_link slug="compliance" />
              <.glossary_term_link slug="audit-trail" />
              <.glossary_term_link slug="evidence" />
            </div>
          </div>
        </section>
        
    <!-- Footer -->
        <footer class="bg-gray-950 py-12">
          <div class="mx-auto max-w-screen-xl px-4">
            <div class="flex flex-col md:flex-row justify-between items-center">
              <div class="text-gray-500 text-sm mb-4 md:mb-0">
                2025 Prismatic. Vsechna prava vyhrazena.
              </div>
              <div class="flex space-x-6 text-sm">
                <.link navigate={~p"/"} class="text-gray-500 hover:text-white transition-colors">Domu</.link>
                <.link navigate={~p"/contact"} class="text-gray-500 hover:text-white transition-colors">Kontakt</.link>
                <.link navigate={~p"/contact"} class="text-gray-500 hover:text-white transition-colors">Privacy</.link>
                <.link navigate={~p"/contact"} class="text-gray-500 hover:text-white transition-colors">Terms</.link>
              </div>
            </div>
          </div>
        </footer>
        
    <!-- Contact Modal -->
        <%= if @show_contact_modal do %>
          <div class="fixed inset-0 z-50 overflow-y-auto" aria-labelledby="modal-title" role="dialog" aria-modal="true">
            <div class="flex items-center justify-center min-h-screen px-4 pt-4 pb-20 text-center sm:p-0">
              <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" phx-click="close_contact_modal"></div>

              <div class="relative bg-white/5 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:max-w-lg sm:w-full">
                <div class="bg-white px-4 pt-5 pb-4 sm:p-6 sm:pb-4">
                  <div class="flex items-center justify-between mb-4">
                    <h3 class="text-lg font-semibold text-white">Kontaktujte nas</h3>
                    <button phx-click="close_contact_modal" class="text-gray-400 hover:text-gray-500">
                      <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                      </svg>
                    </button>
                  </div>

                  <%= if @lead_form.submitted do %>
                    <div class="text-center py-8">
                      <svg
                        class="w-16 h-16 text-green-500 mx-auto mb-4"
                        fill="none"
                        stroke="currentColor"
                        viewBox="0 0 24 24"
                      >
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7" />
                      </svg>
                      <h4 class="text-lg font-semibold text-white mb-2">Dekujeme!</h4>
                      <p class="text-gray-400">Ozveme se vam do 24 hodin.</p>
                    </div>
                  <% else %>
                    <form phx-submit="submit_lead" class="space-y-4">
                      <div>
                        <label class="block text-sm font-medium text-slate-700 mb-1">Jmeno *</label>
                        <input
                          type="text"
                          phx-change="update_lead_form"
                          phx-value-field="name"
                          value={@lead_form.name}
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-emerald-500 focus:border-emerald-500"
                          required
                        />
                      </div>
                      <div>
                        <label class="block text-sm font-medium text-slate-700 mb-1">Email *</label>
                        <input
                          type="email"
                          phx-change="update_lead_form"
                          phx-value-field="email"
                          value={@lead_form.email}
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-emerald-500 focus:border-emerald-500"
                          required
                        />
                      </div>
                      <div>
                        <label class="block text-sm font-medium text-slate-700 mb-1">Firma *</label>
                        <input
                          type="text"
                          phx-change="update_lead_form"
                          phx-value-field="company"
                          value={@lead_form.company}
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-emerald-500 focus:border-emerald-500"
                          required
                        />
                      </div>
                      <div>
                        <label class="block text-sm font-medium text-slate-700 mb-1">Telefon</label>
                        <input
                          type="tel"
                          phx-change="update_lead_form"
                          phx-value-field="phone"
                          value={@lead_form.phone}
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-emerald-500 focus:border-emerald-500"
                        />
                      </div>
                      <div>
                        <label class="block text-sm font-medium text-slate-700 mb-1">Typ transakce</label>
                        <select
                          phx-change="update_lead_form"
                          phx-value-field="use_case"
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-emerald-500 focus:border-emerald-500"
                        >
                          <option value="">Vyberte...</option>
                          <option value="ma_acquisition">M&A - Akvizice</option>
                          <option value="ma_merger">M&A - Fúze</option>
                          <option value="pe_investment">PE investice</option>
                          <option value="vc_funding">VC funding</option>
                          <option value="vendor_dd">Vendor DD</option>
                          <option value="other">Jine</option>
                        </select>
                      </div>
                      <button
                        type="submit"
                        class="w-full py-3 bg-emerald-600 text-white font-semibold rounded-lg hover:bg-emerald-700 transition-colors"
                      >
                        Odeslat
                      </button>
                    </form>
                  <% end %>
                </div>
              </div>
            </div>
          </div>
        <% end %>
      </.inner_container>
    </div>
    """
  end

  defp faqs do
    [
      %{
        question: "Jak se lisi od tradicniho DD poskytovatele?",
        answer:
          "Zatimco tradicni DD trva 5-10 dni a stoji 150-300k Kc, nase AI platforma dodava srovnatelne vysledky za 24 hodin za zlomek ceny. AI zpracovava registry a databaze automaticky, coz eliminuje lidske chyby a dramaticky zkracuje cas."
      },
      %{
        question: "Jake registry a databaze prohledavate?",
        answer:
          "Kompletni ceske registry (ARES, OR, Insolventni rejstrik, Katastr, Evidence skutecnych majitelu), mezinarodni sankce (OFAC, EU, UN), media monitoring, a dalsi. Celkem 87+ zdroju automaticky."
      },
      %{
        question: "Muzete proverit zahranicni firmy?",
        answer:
          "Ano, podporujeme firmy z EU a dalsich 30+ jurisdikci. Pro CR a SK je pokryti nejkomplexnejsi, ale provereni v zahranici je mozne - kontaktujte nas pro specifika."
      },
      %{
        question: "Jak funguje UBO identifikace?",
        answer:
          "AI automaticky sleduje vlastnicke retezce az k fyzickym osobam (Ultimate Beneficial Owners). Identifikuje offshore entity, nominee struktury a potencialne rizikove propojeni."
      },
      %{
        question: "Je mozne integrovat do naseho workflow?",
        answer:
          "Ano, nabizime API integraci a white-label reporty. V ramci pilotu vam ukazeme, jak lze DD vysledky integrovat do vasich existujicich M&A procesu."
      }
    ]
  end

  # Memory Safety: Known lead form field atoms - exhaustive whitelist
  @known_lead_fields MapSet.new([
                       :name,
                       :email,
                       :company,
                       :position,
                       :phone,
                       :message,
                       :requirements,
                       :timeline,
                       :use_case
                     ])

  defp safe_to_lead_field_atom(field_str) when is_binary(field_str) do
    field_atom =
      try do
        String.to_existing_atom(field_str)
      rescue
        ArgumentError -> nil
      end

    if field_atom && MapSet.member?(@known_lead_fields, field_atom) do
      field_atom
    else
      require Logger

      Logger.error("Corporate DD Live: Unknown lead form field rejected",
        lead_field: field_str,
        error_id: "DD_UNKNOWN_LEAD_FIELD",
        fallback: :name,
        action: "Add field to @known_lead_fields whitelist if legitimate"
      )

      # Safe fallback
      :name
    end
  end

  defp safe_to_lead_field_atom(_), do: :name
end
