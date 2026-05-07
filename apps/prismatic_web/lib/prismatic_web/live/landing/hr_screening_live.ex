defmodule PrismaticWeb.Landing.HrScreeningLive do
  @moduledoc """
  Landing page for CER-lite HR Screening product.

  Target audience: HR departments, compliance officers
  Value proposition: HR Screening s CER compliance za 15 minut
  Pilot price: 29,000 CZK for 30 screenings + training

  Features:
  - Hero section with HR/compliance focus
  - Problem/solution for HR workflow
  - CER compliance badge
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
  @doc false
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(
       UnifiedTable.unified_seo(
         page_title: "HR Screening s CER Compliance | Prověřování kandidátů za 15 minut",
         description:
           "HR Screening s CER compliance (Zákon 266/2025) — prověřování kandidátů za 15 minut. Automatická kontrola registrů, sankčních seznamů, background check. Pilot 29,000 Kč.",
         image: "/images/og/hr-screening.png",
         type: "website",
         current_url: PrismaticWeb.Endpoint.url() <> "/hr-screening"
       )
     )
     |> assign(:current_page, :hr_screening)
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

    if lead_form.name != "" and lead_form.email != "" and lead_form.company != "" do
      lead_data = %{
        product: "hr_screening",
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
          Logger.info("[HrScreeningLive] Lead captured: #{lead_id}")

        {:error, reason} ->
          Logger.error("[HrScreeningLive] Failed to capture lead: #{inspect(reason)}")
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
        <section class="relative min-h-[90vh] flex items-center bg-gradient-to-br from-violet-900 via-purple-800 to-slate-900 overflow-hidden">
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
          <div class="absolute top-20 right-20 w-72 h-72 bg-violet-500/20 rounded-full blur-3xl animate-pulse"></div>
          <div class="absolute bottom-20 left-20 w-96 h-96 bg-purple-500/10 rounded-full blur-3xl"></div>

          <div class="relative z-10 mx-auto max-w-screen-xl px-4 py-20">
            <div class="grid grid-cols-1 lg:grid-cols-2 gap-8 lg:gap-12 items-center">
              <!-- Left column - Copy -->
              <div>
                <div class="flex items-center gap-3 mb-6">
                  <div class="inline-flex items-center px-3 py-1 rounded-full bg-violet-500/20 border border-violet-400/30 text-violet-300 text-sm">
                    <svg class="w-4 h-4 mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M2.166 4.999A11.954 11.954 0 0010 1.944 11.954 11.954 0 0017.834 5c.11.65.166 1.32.166 2.001 0 5.225-3.34 9.67-8 11.317C5.34 16.67 2 12.225 2 7c0-.682.057-1.35.166-2.001zm11.541 3.708a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    CER Compliance Ready
                  </div>
                  <div class="inline-flex items-center px-3 py-1 rounded-full bg-green-500/20 border border-green-400/30 text-green-300 text-sm">
                    Zakon 266/2025
                  </div>
                </div>

                <h1 class="text-4xl md:text-5xl lg:text-6xl font-bold text-white mb-6 leading-tight">
                  HR Screening <span class="block text-violet-400">za 15 minut</span>
                </h1>

                <p class="text-xl text-gray-400 mb-8 leading-relaxed">
                  Provereni kandidatu v souladu se zakonem o kriticke infrastrukture (CER).
                  Automatizovany background check pro HR a compliance oddeleni.
                </p>

                <div class="flex flex-col sm:flex-row gap-4 mb-12">
                  <button
                    phx-click="start_pilot_checkout"
                    class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white bg-gradient-to-r from-violet-400 to-purple-400 rounded-lg hover:from-violet-300 hover:to-purple-300 focus:ring-4 focus:ring-violet-500/50 transition-all duration-200 shadow-lg shadow-violet-500/25"
                  >
                    <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z"
                      />
                    </svg>
                    Spustit Pilot - 29,000 Kc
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
                    GDPR OK
                  </div>
                  <div class="flex items-center">
                    <svg class="w-5 h-5 mr-2 text-green-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    CER Ready
                  </div>
                  <div class="flex items-center">
                    <svg class="w-5 h-5 mr-2 text-green-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    Audit Trail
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
                      <span class="ml-4 text-gray-400 text-sm">HR Screening - Marie Svobodova</span>
                    </div>
                    
    <!-- Mock content -->
                    <div class="space-y-4">
                      <div class="flex items-center justify-between p-4 bg-green-500/10 border border-green-500/30 rounded-lg">
                        <div class="flex items-center">
                          <div class="w-10 h-10 rounded-full bg-green-500/20 flex items-center justify-center mr-3">
                            <svg class="w-5 h-5 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7" />
                            </svg>
                          </div>
                          <div>
                            <div class="text-white font-medium">CER Screening PASSED</div>
                            <div class="text-green-400 text-sm">Zadne rizkove faktory</div>
                          </div>
                        </div>
                        <span class="px-3 py-1 bg-green-500 text-white text-sm rounded-full font-medium">Schvaleno</span>
                      </div>

                      <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
                        <div class="p-3 bg-gray-800/60 rounded-lg">
                          <div class="text-gray-400 text-xs mb-1">Sankce</div>
                          <div class="flex items-center">
                            <svg class="w-4 h-4 text-green-400 mr-1" fill="currentColor" viewBox="0 0 20 20">
                              <path
                                fill-rule="evenodd"
                                d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                                clip-rule="evenodd"
                              />
                            </svg>
                            <span class="text-white text-sm">Clear</span>
                          </div>
                        </div>
                        <div class="p-3 bg-gray-800/60 rounded-lg">
                          <div class="text-gray-400 text-xs mb-1">Insolvence</div>
                          <div class="flex items-center">
                            <svg class="w-4 h-4 text-green-400 mr-1" fill="currentColor" viewBox="0 0 20 20">
                              <path
                                fill-rule="evenodd"
                                d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                                clip-rule="evenodd"
                              />
                            </svg>
                            <span class="text-white text-sm">Clear</span>
                          </div>
                        </div>
                        <div class="p-3 bg-gray-800/60 rounded-lg">
                          <div class="text-gray-400 text-xs mb-1">Trestni rejstrik</div>
                          <div class="flex items-center">
                            <svg class="w-4 h-4 text-green-400 mr-1" fill="currentColor" viewBox="0 0 20 20">
                              <path
                                fill-rule="evenodd"
                                d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                                clip-rule="evenodd"
                              />
                            </svg>
                            <span class="text-white text-sm">Clear</span>
                          </div>
                        </div>
                        <div class="p-3 bg-gray-800/60 rounded-lg">
                          <div class="text-gray-400 text-xs mb-1">PEP Status</div>
                          <div class="flex items-center">
                            <svg class="w-4 h-4 text-green-400 mr-1" fill="currentColor" viewBox="0 0 20 20">
                              <path
                                fill-rule="evenodd"
                                d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                                clip-rule="evenodd"
                              />
                            </svg>
                            <span class="text-white text-sm">Not PEP</span>
                          </div>
                        </div>
                      </div>

                      <div class="p-3 bg-violet-500/10 border border-violet-500/30 rounded-lg">
                        <div class="flex items-center text-violet-400 text-sm">
                          <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                            />
                          </svg>
                          Kandidat splnuje CER pozadavky pro kritickou infrastrukturu
                        </div>
                      </div>
                    </div>

                    <div class="mt-4 pt-4 border-t border-white/10 flex items-center justify-between text-sm">
                      <span class="text-gray-400">Provereno za 12m 18s</span>
                      <span class="text-violet-400">23 zdroju skenovano</span>
                    </div>
                  </div>
                  
    <!-- Floating badge -->
                  <div class="absolute -top-4 -right-4 bg-gradient-to-r from-violet-500 to-purple-500 text-white px-4 py-2 rounded-full text-sm font-medium shadow-lg">
                    CER Compliant
                  </div>
                </div>
              </div>
            </div>
          </div>
        </section>
        
    <!-- CER Compliance Info -->
        <section class="py-12 bg-violet-50 border-b border-violet-100">
          <div class="mx-auto max-w-screen-xl px-4">
            <div class="flex flex-col md:flex-row items-center justify-center gap-8 text-center md:text-left">
              <div class="flex items-center gap-4">
                <div class="w-16 h-16 bg-violet-100 rounded-xl flex items-center justify-center">
                  <svg class="w-8 h-8 text-violet-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                    />
                  </svg>
                </div>
                <div>
                  <h3 class="font-bold text-white">Zakon 266/2025 Sb.</h3>
                  <p class="text-gray-400 text-sm">O kriticke infrastrukture</p>
                </div>
              </div>
              <div class="h-12 w-px bg-violet-200 hidden md:block"></div>
              <div>
                <p class="text-gray-400 max-w-xl">
                  Od ledna 2025 musi provozovatele kriticke infrastruktury proverovat zamestnance
                  dle zakona CER. Nase platforma automatizuje cely proces a poskytuje audit trail.
                </p>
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
                  Manualni HR screening nesplnuje CER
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
                    <span class="text-gray-400">Background check jednoho kandidata trva az 2 hodiny</span>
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
                    <span class="text-gray-400">CER vyzaduje provereni v 15+ registrech - manualne nezvladnutelne</span>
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
                    <span class="text-gray-400">Chybejici audit trail = riziko pokuty az 5M Kc</span>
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
                    <span class="text-gray-400">HR nema kapacitu zpracovat vsechny kandidaty</span>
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
                  Automatizovany CER-ready screening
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
                    <span class="text-gray-400">Kompletni screening za 15 minut misto hodin</span>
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
                    <span class="text-gray-400">Automaticka kontrola vsech CER pozadovanych registru</span>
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
                    <span class="text-gray-400">Kompletni audit trail pro regulatora</span>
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
                    <span class="text-gray-400">Batch processing - desitky kandidatu najednou</span>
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
                Vse co HR potrebuje pro CER compliance
              </h2>
              <p class="text-lg text-gray-400 max-w-2xl mx-auto">
                Kompletni proverovani kandidatu s automatickou validaci a audit trailem
              </p>
            </div>

            <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 lg:gap-8">
              <!-- Feature 1 -->
              <div class="rounded-xl border border-white/10 bg-gray-800/60 p-8 transition-all duration-200 hover:-translate-y-0.5 hover:border-white/20 hover:bg-gray-800">
                <div class="w-14 h-14 bg-violet-100 rounded-xl flex items-center justify-center mb-6">
                  <svg class="w-7 h-7 text-violet-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                    />
                  </svg>
                </div>
                <h3 class="text-xl font-bold text-white mb-3">CER Checklist</h3>
                <p class="text-gray-400 mb-4">
                  Automaticka kontrola vsech bodu pozadovanych zakonem o kriticke infrastrukture.
                </p>
                <ul class="space-y-2 text-sm text-gray-500">
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Trestni bezuhonnost
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Sankce a PEP
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Insolvence, exekuce
                  </li>
                </ul>
              </div>
              
    <!-- Feature 2 -->
              <div class="rounded-xl border border-white/10 bg-gray-800/60 p-8 transition-all duration-200 hover:-translate-y-0.5 hover:border-white/20 hover:bg-gray-800">
                <div class="w-14 h-14 bg-blue-100 rounded-xl flex items-center justify-center mb-6">
                  <svg class="w-7 h-7 text-blue-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-6 9l2 2 4-4"
                    />
                  </svg>
                </div>
                <h3 class="text-xl font-bold text-white mb-3">Audit Trail</h3>
                <p class="text-gray-400 mb-4">
                  Kompletni zaznam vsech kontrol pro regulatora a interni audit.
                </p>
                <ul class="space-y-2 text-sm text-gray-500">
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Casove razitka
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>PDF export
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Archivace 7 let
                  </li>
                </ul>
              </div>
              
    <!-- Feature 3 -->
              <div class="rounded-xl border border-white/10 bg-gray-800/60 p-8 transition-all duration-200 hover:-translate-y-0.5 hover:border-white/20 hover:bg-gray-800">
                <div class="w-14 h-14 bg-green-100 rounded-xl flex items-center justify-center mb-6">
                  <svg class="w-7 h-7 text-green-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z"
                    />
                  </svg>
                </div>
                <h3 class="text-xl font-bold text-white mb-3">Batch Processing</h3>
                <p class="text-gray-400 mb-4">
                  Provereni desitky kandidatu najednou. Idealni pro hromadny nabor.
                </p>
                <ul class="space-y-2 text-sm text-gray-500">
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>CSV/Excel import
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Paralelni zpracovani
                  </li>
                  <li class="flex items-center">
                    <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20"><path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      /></svg>Summary report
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
                Pilot Program pro HR tymy
              </h2>
              <p class="text-lg text-gray-400 max-w-2xl mx-auto">
                Otestujte HR Screening na realnych kandidatech s plnou podporou
              </p>
            </div>

            <div class="max-w-lg mx-auto">
              <div class="relative bg-gradient-to-br from-violet-600 to-purple-600 rounded-2xl p-8 shadow-2xl">
                <!-- Popular badge -->
                <div class="absolute -top-4 left-1/2 transform -translate-x-1/2">
                  <span class="bg-yellow-400 text-yellow-900 px-4 py-1 rounded-full text-sm font-semibold">
                    Nejlepsi hodnota
                  </span>
                </div>

                <div class="text-center mb-8 pt-4">
                  <h3 class="text-2xl font-bold text-white mb-2">HR Pilot Package</h3>
                  <div class="flex items-baseline justify-center">
                    <span class="text-5xl font-bold text-white">29,000</span>
                    <span class="text-xl text-violet-200 ml-2">Kc</span>
                  </div>
                  <p class="text-violet-200 mt-2">jednorazove (967 Kc/screening)</p>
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
                    30 kompletních screeningu
                  </li>
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    CER compliance checklist
                  </li>
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    1h training pro HR tym
                  </li>
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    Audit trail + export
                  </li>
                  <li class="flex items-center text-white">
                    <svg class="w-5 h-5 mr-3 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    Email support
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
                  class="w-full py-4 bg-white text-violet-600 font-semibold rounded-lg hover:bg-violet-50 transition-colors"
                >
                  Aktivovat HR Pilot
                </button>

                <p class="text-center text-violet-200 text-sm mt-4">
                  Neomezene screeningy od 9,900 Kc/mesic po pilotu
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
        <section class="py-20 bg-gradient-to-r from-violet-600 to-purple-600">
          <div class="max-w-4xl mx-auto px-4 text-center">
            <h2 class="text-3xl md:text-4xl font-bold text-white mb-6">
              Splnte CER pozadavky bez stresu
            </h2>
            <p class="text-xl text-violet-100 mb-10">
              Automatizovany HR screening s kompletnim audit trailem. Zacnete s pilotnim programem.
            </p>
            <div class="flex flex-col sm:flex-row gap-4 justify-center">
              <button
                phx-click="start_pilot_checkout"
                class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-violet-600 bg-white/5 rounded-lg hover:bg-violet-50 transition-colors"
              >
                Spustit HR Pilot - 29,000 Kc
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
              <.glossary_term_link slug="kyc" />
              <.glossary_term_link slug="aml" />
              <.glossary_term_link slug="compliance" />
              <.glossary_term_link slug="registry" />
              <.glossary_term_link slug="audit-trail" />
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
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-violet-500 focus:border-violet-500"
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
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-violet-500 focus:border-violet-500"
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
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-violet-500 focus:border-violet-500"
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
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-violet-500 focus:border-violet-500"
                        />
                      </div>
                      <div>
                        <label class="block text-sm font-medium text-slate-700 mb-1">Pocet zamestnancu</label>
                        <select
                          phx-change="update_lead_form"
                          phx-value-field="use_case"
                          class="w-full px-3 py-2 border border-white/10 rounded-lg focus:ring-4 focus:ring-violet-500 focus:border-violet-500"
                        >
                          <option value="">Vyberte...</option>
                          <option value="1-50">1-50 zamestnancu</option>
                          <option value="51-200">51-200 zamestnancu</option>
                          <option value="201-500">201-500 zamestnancu</option>
                          <option value="501-1000">501-1000 zamestnancu</option>
                          <option value="1000+">1000+ zamestnancu</option>
                        </select>
                      </div>
                      <button
                        type="submit"
                        class="w-full py-3 bg-violet-600 text-white font-semibold rounded-lg hover:bg-violet-700 transition-colors"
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
        question: "Jsme pod zakonem o kriticke infrastrukture (CER)?",
        answer:
          "Zakon 266/2025 Sb. se vztahuje na provozovatele kriticke infrastruktury v energetice, vodohospodarstvi, zdravotnictvi, doprave, financich, digitalni infrastrukture a dalsich sektorech. Pokud si nejste jisti, kontaktujte nas - pomuzeme vam urcit, zda se vas zakon tyka."
      },
      %{
        question: "Jak rychle dostanu vysledky screeningu?",
        answer:
          "Typicky screening trva 10-20 minut v zavislosti na komplexnosti kandidata. Batch processing vice kandidatu najednou funguje paralelne, takze cas se neznasobiuje."
      },
      %{
        question: "Jake registry proverujete?",
        answer:
          "Proverujeme vsechny CER pozadovane registry: Rejstrik trestu, Insolventni rejstrik, Exekutorske rejstriky, Sankcni seznamy (EU, US, UN), PEP databaze, a dalsi. Celkem 23 zdroju automaticky."
      },
      %{
        question: "Mame existujici HRIS - jde integrovat?",
        answer:
          "Ano, nabizime API pro integraci s vasim HR systemem. V pilotu vam ukazeme, jak lze screening spustit primo z vaseho HRIS nebo ATS."
      },
      %{
        question: "Jak dlouho uchovavate data?",
        answer:
          "Data uchovavame po dobu 7 let v souladu s CER pozadavky. Vsechny zaznamy jsou sifrovane a pristup je logovany pro audit trail."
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
      Logger.warning("HrScreeningLive: Unknown lead form field rejected: #{inspect(field_str)}")
      :name
    end
  end

  defp safe_to_lead_field_atom(_), do: :name
end
