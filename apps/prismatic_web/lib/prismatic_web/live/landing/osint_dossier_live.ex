defmodule PrismaticWeb.Landing.OsintDossierLive do
  @moduledoc """
  Landing page for OSINT Deep Dossier product.

  Target audience: Private investigators, security firms, law firms
  Value proposition: Complete OSINT dossier in 3 minutes
  Pilot price: 49,000 CZK for 10 dossiers + training

  Features:
  - Hero section with value proposition
  - Problem/solution narrative
  - Feature showcase with screenshots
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
  @doc false
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(
       UnifiedTable.unified_seo(
         page_title: "OSINT Deep Dossier | Kompletní profil za 3 minuty",
         description:
           "OSINT Deep Dossier — kompletní prověřovací profil osoby nebo firmy za 3 minuty. 233 AI agentů, 50+ zdrojů, české registry. Pilot 49,000 Kč.",
         image: "/images/og/osint-dossier.png",
         type: "website",
         current_url: PrismaticWeb.Endpoint.url() <> "/osint-dossier"
       )
     )
     |> assign(:current_page, :osint_dossier)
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
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_faq", %{"index" => index}, socket) do
    index = String.to_integer(index)
    current = socket.assigns.faq_open
    new_open = if current != index, do: index
    {:noreply, assign(socket, :faq_open, new_open)}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("open_contact_modal", _params, socket) do
    {:noreply, assign(socket, :show_contact_modal, true)}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("close_contact_modal", _params, socket) do
    {:noreply, assign(socket, :show_contact_modal, false)}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_lead_form", %{"field" => field, "value" => value}, socket) do
    field_atom = safe_to_lead_field_atom(field)
    lead_form = Map.put(socket.assigns.lead_form, field_atom, value)
    {:noreply, assign(socket, :lead_form, lead_form)}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("submit_lead", _params, socket) do
    lead_form = socket.assigns.lead_form

    # Validate required fields
    if lead_form.name != "" and lead_form.email != "" and lead_form.company != "" do
      # Store lead in ETS/database
      lead_data = %{
        product: "osint_dossier",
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
          Logger.info("[OsintDossierLive] Lead captured: #{lead_id}")

        {:error, reason} ->
          Logger.error("[OsintDossierLive] Failed to capture lead: #{inspect(reason)}")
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
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_pilot_checkout", _params, socket) do
    # For MVP, redirect to contact - Stripe integration pending
    {:noreply,
     socket
     |> assign(:show_contact_modal, true)
     |> put_flash(:info, "Pro aktivaci pilotniho programu vas kontaktujeme.")}
  end

  @impl true
  @doc false
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-white">
      <.inner_container variant={:marketing_full}>
        <!-- Hero Section -->
        <section class="relative min-h-[90vh] flex items-center bg-gradient-to-br from-slate-900 via-blue-900 to-slate-800 overflow-hidden">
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
          <div class="absolute top-20 right-20 w-72 h-72 bg-blue-500/20 rounded-full blur-3xl animate-pulse"></div>
          <div class="absolute bottom-20 left-20 w-96 h-96 bg-cyan-500/10 rounded-full blur-3xl"></div>

          <div class="relative z-10 mx-auto max-w-screen-xl px-4 py-20">
            <div class="grid grid-cols-1 lg:grid-cols-2 gap-8 lg:gap-12 items-center">
              <!-- Left column - Copy -->
              <div>
                <div class="inline-flex items-center px-3 py-1 rounded-full bg-blue-500/20 border border-blue-400/30 text-blue-300 text-sm mb-6">
                  <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Pilot program - omezena kapacita
                </div>

                <h1 class="text-4xl md:text-5xl lg:text-6xl font-bold text-white mb-6 leading-tight">
                  OSINT Deep Dossier <span class="block text-blue-400">za 3 minuty</span>
                </h1>

                <p class="text-xl text-gray-400 mb-8 leading-relaxed">
                  Kompletni proverovaci profil osoby nebo firmy. 233 AI agentu automaticky prohledava
                  50+ zdroju vcetne ceskych registru, socialnich siti a deep webu.
                </p>

                <div class="flex flex-col sm:flex-row gap-4 mb-12">
                  <button
                    phx-click="start_pilot_checkout"
                    class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white bg-gradient-to-r from-blue-400 to-cyan-400 rounded-lg hover:from-blue-300 hover:to-cyan-300 focus:ring-4 focus:ring-blue-500/50 transition-all duration-200 shadow-lg shadow-blue-500/25"
                  >
                    <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
                    </svg>
                    Spustit Pilot - 49,000 Kc
                  </button>

                  <button
                    phx-click="open_contact_modal"
                    class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white border border-white/20 rounded-lg hover:bg-white/5 focus:ring-4 focus:ring-white/10 transition-all duration-200"
                  >
                    <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M8 12h.01M12 12h.01M16 12h.01M21 12c0 4.418-4.03 8-9 8a9.863 9.863 0 01-4.255-.949L3 20l1.395-3.72C3.512 15.042 3 13.574 3 12c0-4.418 4.03-8 9-8s9 3.582 9 8z"
                      />
                    </svg>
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
                    GDPR compliant
                  </div>
                  <div class="flex items-center">
                    <svg class="w-5 h-5 mr-2 text-green-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    Ceske registry
                  </div>
                  <div class="flex items-center">
                    <svg class="w-5 h-5 mr-2 text-green-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    Triple-verified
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
                      <span class="ml-4 text-gray-400 text-sm">OSINT Deep Dossier - Jan Novak</span>
                    </div>
                    
    <!-- Mock content -->
                    <div class="space-y-4">
                      <div class="flex items-center justify-between p-3 bg-gray-800/60 rounded-lg">
                        <div class="flex items-center">
                          <div class="w-10 h-10 rounded-full bg-blue-500/20 flex items-center justify-center mr-3">
                            <svg class="w-5 h-5 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                              <path
                                stroke-linecap="round"
                                stroke-linejoin="round"
                                stroke-width="2"
                                d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"
                              />
                            </svg>
                          </div>
                          <div>
                            <div class="text-white font-medium">Identita overena</div>
                            <div class="text-gray-400 text-sm">3 nezavisle zdroje</div>
                          </div>
                        </div>
                        <span class="px-2 py-1 bg-green-500/20 text-green-400 text-xs rounded-full">Verified</span>
                      </div>

                      <div class="flex items-center justify-between p-3 bg-gray-800/60 rounded-lg">
                        <div class="flex items-center">
                          <div class="w-10 h-10 rounded-full bg-purple-500/20 flex items-center justify-center mr-3">
                            <svg class="w-5 h-5 text-purple-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                              <path
                                stroke-linecap="round"
                                stroke-linejoin="round"
                                stroke-width="2"
                                d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
                              />
                            </svg>
                          </div>
                          <div>
                            <div class="text-white font-medium">Firemni vazby</div>
                            <div class="text-gray-400 text-sm">4 aktivni spolecnosti</div>
                          </div>
                        </div>
                        <span class="px-2 py-1 bg-blue-500/20 text-blue-400 text-xs rounded-full">Analyzed</span>
                      </div>

                      <div class="flex items-center justify-between p-3 bg-gray-800/60 rounded-lg">
                        <div class="flex items-center">
                          <div class="w-10 h-10 rounded-full bg-orange-500/20 flex items-center justify-center mr-3">
                            <svg class="w-5 h-5 text-orange-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                              <path
                                stroke-linecap="round"
                                stroke-linejoin="round"
                                stroke-width="2"
                                d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
                              />
                            </svg>
                          </div>
                          <div>
                            <div class="text-white font-medium">Risk Score</div>
                            <div class="text-gray-400 text-sm">Nizke riziko (23/100)</div>
                          </div>
                        </div>
                        <span class="px-2 py-1 bg-green-500/20 text-green-400 text-xs rounded-full">Low Risk</span>
                      </div>
                    </div>

                    <div class="mt-4 pt-4 border-t border-white/10 flex items-center justify-between text-sm">
                      <span class="text-gray-400">Zpracovano za 2m 47s</span>
                      <span class="text-blue-400">47 zdroju prohledano</span>
                    </div>
                  </div>
                  
    <!-- Floating badge -->
                  <div class="absolute -top-4 -right-4 bg-gradient-to-r from-blue-500 to-cyan-500 text-white px-4 py-2 rounded-full text-sm font-medium shadow-lg">
                    233 AI agentu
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
                  Manualni OSINT trva hodiny a je nakladny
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
                    <span class="text-gray-400">Proverovani jedne osoby trva 4-8 hodin manualni prace</span>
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
                    <span class="text-gray-400">Investigatori prehlizeji klicove zdroje informaci</span>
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
                    <span class="text-gray-400">Vysoké naklady za komercni OSINT nastroje (tisice EUR mesicne)</span>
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
                    <span class="text-gray-400">Ceske registry vyzaduji znalost specifickych zdroju</span>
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
                  AI automatizuje 95% vasi prace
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
                    <span class="text-gray-400">Kompletni dossier za 3 minuty misto hodin</span>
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
                    <span class="text-gray-400">233 AI agentu prohledava 50+ zdroju paralelne</span>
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
                    <span class="text-gray-400">Triple-verification - kazdy fakt overen ze 3 zdroju</span>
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
                    <span class="text-gray-400">Primo napojeno na ARES, Justice.cz, Insolventni rejstrik</span>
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
                Co vam Deep Dossier prinese
              </h2>
              <p class="text-lg text-gray-400 max-w-2xl mx-auto">
                Kompletni OSINT profil s automatickou validaci a risk scoringem
              </p>
            </div>

            <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 lg:gap-8">
              <!-- Feature 1 -->
              <div class="bg-gray-800/60 rounded-xl p-8 hover:shadow-lg transition-shadow">
                <div class="w-14 h-14 bg-blue-100 rounded-xl flex items-center justify-center mb-6">
                  <svg class="w-7 h-7 text-blue-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"
                    />
                  </svg>
                </div>
                <h3 class="text-xl font-bold text-white mb-3">Identita & Kontakty</h3>
                <p class="text-gray-400 mb-4">
                  Overeni identity, vsechny zname kontaktni udaje, historie adres a propojeni.
                </p>
                <ul class="space-y-2 text-sm text-gray-500">
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Rodne cislo / datum narozeni
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Email, telefon, adresy
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Socialni site
                  </li>
                </ul>
              </div>
              
    <!-- Feature 2 -->
              <div class="bg-gray-800/60 rounded-xl p-8 hover:shadow-lg transition-shadow">
                <div class="w-14 h-14 bg-purple-100 rounded-xl flex items-center justify-center mb-6">
                  <svg class="w-7 h-7 text-purple-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
                    />
                  </svg>
                </div>
                <h3 class="text-xl font-bold text-white mb-3">Firemni Vazby</h3>
                <p class="text-gray-400 mb-4">
                  Vsechny aktualni a historicke role ve firmach, vlastnicke struktury, propojene osoby.
                </p>
                <ul class="space-y-2 text-sm text-gray-500">
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>ARES, Obchodni rejstrik
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Jednatelstvi, vlastnictvi
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Graf vztahu
                  </li>
                </ul>
              </div>
              
    <!-- Feature 3 -->
              <div class="bg-gray-800/60 rounded-xl p-8 hover:shadow-lg transition-shadow">
                <div class="w-14 h-14 bg-orange-100 rounded-xl flex items-center justify-center mb-6">
                  <svg class="w-7 h-7 text-orange-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                    />
                  </svg>
                </div>
                <h3 class="text-xl font-bold text-white mb-3">Risk & Compliance</h3>
                <p class="text-gray-400 mb-4">
                  Automaticky risk scoring, sankce, PEP kontroly, insolvence a exekuce.
                </p>
                <ul class="space-y-2 text-sm text-gray-500">
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Sankcni seznamy
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Insolventni rejstrik
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>PEP detekce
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
                Pilot Program
              </h2>
              <p class="text-lg text-gray-400 max-w-2xl mx-auto">
                Vyzkousejte OSINT Deep Dossier s plnou podporou naseho tymu
              </p>
            </div>

            <div class="max-w-lg mx-auto">
              <div class="relative bg-gradient-to-br from-blue-600 to-cyan-600 rounded-2xl p-8 shadow-2xl">
                <!-- Popular badge -->
                <div class="absolute -top-4 left-1/2 transform -translate-x-1/2">
                  <span class="bg-yellow-400 text-yellow-900 px-4 py-1 rounded-full text-sm font-semibold">
                    Omezena kapacita - 5 mist
                  </span>
                </div>

                <div class="text-center mb-8 pt-4">
                  <h3 class="text-2xl font-bold text-white mb-2">Pilot Package</h3>
                  <div class="flex items-baseline justify-center">
                    <span class="text-5xl font-bold text-white">49,000</span>
                    <span class="text-xl text-blue-200 ml-2">Kc</span>
                  </div>
                  <p class="text-blue-200 mt-2">jednorazove</p>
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
                    10 kompletních dossiers
                  </li>
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    2h onboarding a skoleni
                  </li>
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    Priority email + chat podpora
                  </li>
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    Customizace reportu
                  </li>
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    30 dni platnost
                  </li>
                </ul>

                <button
                  phx-click="start_pilot_checkout"
                  class="w-full py-4 bg-white text-blue-600 font-semibold rounded-lg hover:bg-blue-50 transition-colors"
                >
                  Aktivovat Pilot Program
                </button>

                <p class="text-center text-blue-200 text-sm mt-4">
                  Moznost navazat na mesicni predplatne po pilotu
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
        <section class="py-20 bg-gradient-to-r from-blue-600 to-cyan-600">
          <div class="max-w-4xl mx-auto px-4 text-center">
            <h2 class="text-3xl md:text-4xl font-bold text-white mb-6">
              Pripraveni zrychlit vase investigace?
            </h2>
            <p class="text-xl text-blue-100 mb-10">
              Ziskejte kompletni OSINT dossier za 3 minuty. Omezeny pocet pilotu k dispozici.
            </p>
            <div class="flex flex-col sm:flex-row gap-4 justify-center">
              <button
                phx-click="start_pilot_checkout"
                class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-blue-600 bg-white/5 rounded-lg hover:bg-blue-50 transition-colors"
              >
                Spustit Pilot - 49,000 Kc
              </button>
              <button
                phx-click="open_contact_modal"
                class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white border border-white/50 rounded-lg hover:bg-white/10 transition-colors"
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
              <.glossary_term_link slug="osint" />
              <.glossary_term_link slug="entity-resolution" />
              <.glossary_term_link slug="registry" />
              <.glossary_term_link slug="provenance" />
              <.glossary_term_link slug="threat-intelligence" />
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
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-blue-500 focus:border-blue-500"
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
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-blue-500 focus:border-blue-500"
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
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-blue-500 focus:border-blue-500"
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
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-blue-500 focus:border-blue-500"
                        />
                      </div>
                      <div>
                        <label class="block text-sm font-medium text-slate-700 mb-1">Pouziti</label>
                        <select
                          phx-change="update_lead_form"
                          phx-value-field="use_case"
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-blue-500 focus:border-blue-500"
                        >
                          <option value="">Vyberte...</option>
                          <option value="private_investigation">Soukrome investigace</option>
                          <option value="corporate_security">Firemni bezpecnost</option>
                          <option value="law_firm">Pravni sluzby</option>
                          <option value="hr_screening">HR screening</option>
                          <option value="other">Jine</option>
                        </select>
                      </div>
                      <button
                        type="submit"
                        class="w-full py-3 bg-blue-600 text-white font-semibold rounded-lg hover:bg-blue-700 transition-colors"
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
        question: "Jake zdroje Deep Dossier prohledava?",
        answer:
          "Prohledavame 50+ zdroju vcetne ARES, Obchodniho rejstriku, Justice.cz, Insolventniho rejstriku, socialnich siti (LinkedIn, Facebook), verejnych databazi, medii a dalsich. Kazdy zdroj je pravidelne aktualizovan."
      },
      %{
        question: "Je to legalni?",
        answer:
          "Ano, vyuzivame pouze verejne dostupne zdroje (OSINT - Open Source Intelligence). Vsechny data zpracovavame v souladu s GDPR a ceskymi zakony. Nepristupujeme k zadunym neverejnym informacim."
      },
      %{
        question: "Jak rychle dostanu vysledky?",
        answer:
          "Typicky dossier je hotovy za 2-4 minuty v zavislosti na dostupnosti zdroju a mnozstvi nalezenych informaci. Slozitejsi pripady s vice firmami mohou trvat az 10 minut."
      },
      %{
        question: "Mohu exportovat reporty?",
        answer:
          "Ano, kazdy dossier lze exportovat do PDF, Word nebo JSON formatu. Reporty jsou brandovatelne - muzete pridat vlastni logo a firemni udaje."
      },
      %{
        question: "Co kdyz mam vice nez 10 dossiers mesicne?",
        answer:
          "Pilot program je navrzeny pro overeni hodnoty. Po jeho dokonceni vas prevedeme na mesicni predplatne s neomezenym poctem dossiers za 19,900 Kc/mesic."
      }
    ]
  end

  # Memory Safety: Known lead form field atoms - exhaustive whitelist
  @known_lead_fields MapSet.new([:name, :email, :company, :phone, :use_case, :submitted])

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
      Logger.warning("OsintDossierLive: Unknown lead form field rejected: #{inspect(field_str)}")
      :name
    end
  end

  defp safe_to_lead_field_atom(_), do: :name
end
