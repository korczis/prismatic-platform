# OTEL:NO_LOGGING_OK - UI display LiveView, no business logic telemetry needed
defmodule PrismaticWeb.HomeLive do
  @moduledoc """
  Landing page for Prismatic Platform.

  Sleek single-page design matching the promo site dark theme:
  - Hero section with main CTA
  - Features grid showcasing platform capabilities
  - Stats section with key metrics
  - Final CTA section

  Uses TailwindCSS dark-only palette: bg-gray-950, text-white, text-gray-400.
  """
  # OTEL:NO_LOGGING_OK - Static landing page, no business logic requiring telemetry
  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.GlossaryTermLink

  @impl true
  def mount(_params, _session, socket) do
    socket =
      assign(socket,
        page_title: "Prismatic - AI-Powered OSINT Intelligence Platform",
        stats: fetch_stats()
      )

    {:ok, socket}
  end

  defp fetch_stats do
    %{
      ai_agents: 434,
      slash_commands: 210,
      umbrella_apps: 90,
      elixir_files: 6652
    }
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <%!-- Hero Section --%>
      <section class="relative min-h-screen flex items-center justify-center overflow-hidden">
        <%!-- Background grid pattern --%>
        <div class="absolute inset-0 opacity-[0.03]">
          <svg class="w-full h-full" xmlns="http://www.w3.org/2000/svg">
            <defs>
              <pattern id="grid" width="40" height="40" patternUnits="userSpaceOnUse">
                <path d="M 40 0 L 0 0 0 40" fill="none" stroke="white" stroke-width="1" />
              </pattern>
            </defs>
            <rect width="100%" height="100%" fill="url(#grid)" />
          </svg>
        </div>

        <%!-- Gradient glow --%>
        <div class="absolute top-1/4 left-1/2 -translate-x-1/2 w-[600px] h-[600px] bg-indigo-500/10 rounded-full blur-[120px]">
        </div>

        <div class="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 text-center">
          <%!-- Logo --%>
          <div class="mb-8">
            <span class="inline-flex items-center justify-center w-20 h-20 rounded-2xl bg-gradient-to-br from-indigo-600 via-purple-600 to-blue-600 mb-6">
              <svg class="w-12 h-12 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9.663 17h4.673M12 3v1m6.364 1.636l-.707.707M21 12h-1M4 12H3m3.343-5.657l-.707-.707m2.828 9.9a5 5 0 117.072 0l-.548.547A3.374 3.374 0 0014 18.469V19a2 2 0 11-4 0v-.531c0-.895-.356-1.754-.988-2.386l-.548-.547z"
                />
              </svg>
            </span>
          </div>

          <%!-- Main headline --%>
          <h1 class="text-3xl sm:text-4xl md:text-5xl lg:text-7xl font-bold text-white mb-6 tracking-tight">
            PRISMATIC
          </h1>

          <%!-- Subtitle --%>
          <p class="text-xl md:text-2xl lg:text-3xl text-gray-400 mb-4 font-light">
            AI-Powered OSINT Intelligence Platform
          </p>

          <p class="text-lg text-gray-500 mb-12 max-w-2xl mx-auto">
            Due diligence za minuty, ne dny. 434 AI agentu,
            napojeni na ceske registry, real-time monitoring.
          </p>

          <%!-- CTA buttons --%>
          <div class="flex flex-col sm:flex-row gap-4 justify-center items-center">
            <.link
              navigate={~p"/hub/dashboard"}
              data-test="cta-start"
              class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-gray-950 bg-white/[0.03] rounded-lg hover:bg-white/5 transition-all duration-200 shadow-lg hover:shadow-xl"
            >
              <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                />
              </svg>
              Open Platform
            </.link>

            <.link
              navigate={~p"/hub/osint"}
              data-test="cta-osint"
              class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white border border-white/20 rounded-lg hover:bg-white/5 transition-all duration-200"
            >
              <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
                />
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"
                />
              </svg>
              OSINT Hub
            </.link>
          </div>

          <%!-- Scroll indicator --%>
          <div class="absolute bottom-8 left-1/2 transform -translate-x-1/2 animate-bounce">
            <svg class="w-6 h-6 text-gray-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M19 14l-7 7m0 0l-7-7m7 7V3"
              />
            </svg>
          </div>
        </div>
      </section>

      <%!-- Features Section --%>
      <section class="py-16 md:py-24 border-t border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="text-center mb-16">
            <h2 class="text-3xl md:text-4xl font-bold text-white mb-4">
              Kompletni Intelligence Platform
            </h2>
            <p class="text-lg text-gray-400 max-w-2xl mx-auto">
              Vsechno co potrebujete pro due diligence, compliance a investigace na jednom miste.
            </p>
          </div>

          <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
            <%!-- Feature 1: OSINT --%>
            <.link
              navigate={~p"/hub/osint"}
              data-test="feature-osint"
              class="group bg-white/[0.03] rounded-xl p-8 border border-white/5 hover:bg-white/[0.06] hover:border-indigo-500/30 transition-all duration-300"
            >
              <div class="w-14 h-14 bg-indigo-500/10 rounded-xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform">
                <svg class="w-7 h-7 text-indigo-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                  />
                </svg>
              </div>
              <h3 class="text-xl font-bold text-white mb-3">
                OSINT Intelligence
              </h3>
              <p class="text-gray-400 mb-4">
                434 AI agentu automatizuje proverovani z 50+ zdroju.
                Deep web, social media, public records.
              </p>
              <ul class="space-y-2 text-sm text-gray-500">
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-emerald-400" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Email Intelligence
                </li>
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-emerald-400" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Domain Analysis
                </li>
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-emerald-400" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Social Mapping
                </li>
              </ul>
            </.link>

            <%!-- Feature 2: Compliance --%>
            <.link
              navigate={~p"/hub/perimeter"}
              data-test="feature-compliance"
              class="group bg-white/[0.03] rounded-xl p-8 border border-white/5 hover:bg-white/[0.06] hover:border-purple-500/30 transition-all duration-300"
            >
              <div class="w-14 h-14 bg-purple-500/10 rounded-xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform">
                <svg
                  class="w-7 h-7 text-purple-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                  />
                </svg>
              </div>
              <h3 class="text-xl font-bold text-white mb-3">
                Compliance &amp; AML
              </h3>
              <p class="text-gray-400 mb-4">
                Real-time monitoring sankcnich seznamu, PEP databazi.
                Automaticke KYC/AML kontroly.
              </p>
              <ul class="space-y-2 text-sm text-gray-500">
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-emerald-400" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Sanctions Screening
                </li>
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-emerald-400" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  PEP Detection
                </li>
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-emerald-400" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Audit Trail
                </li>
              </ul>
            </.link>

            <%!-- Feature 3: Czech Registries --%>
            <.link
              navigate={~p"/hub/dd"}
              data-test="feature-diligence"
              class="group bg-white/[0.03] rounded-xl p-8 border border-white/5 hover:bg-white/[0.06] hover:border-emerald-500/30 transition-all duration-300"
            >
              <div class="w-14 h-14 bg-emerald-500/10 rounded-xl flex items-center justify-center mb-6 group-hover:scale-110 transition-transform">
                <svg
                  class="w-7 h-7 text-emerald-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
                  />
                </svg>
              </div>
              <h3 class="text-xl font-bold text-white mb-3">
                Ceske Registry
              </h3>
              <p class="text-gray-400 mb-4">
                Prime napojeni na ARES, Justice.cz, Insolventni rejstrik
                a dalsich 20+ ceskych zdroju.
              </p>
              <ul class="space-y-2 text-sm text-gray-500">
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-emerald-400" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  ARES Integration
                </li>
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-emerald-400" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Justice.cz
                </li>
                <li class="flex items-center">
                  <svg class="w-4 h-4 mr-2 text-emerald-400" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Insolventni Rejstrik
                </li>
              </ul>
            </.link>
          </div>
        </div>
      </section>

      <%!-- Stats Section --%>
      <section class="py-16 md:py-20 border-t border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="grid grid-cols-2 lg:grid-cols-4 gap-8 text-center">
            <div class="p-6">
              <div class="text-2xl sm:text-3xl md:text-4xl lg:text-5xl font-bold text-indigo-400 mb-2">
                {@stats.ai_agents}
              </div>
              <div class="text-gray-500 font-medium">
                AI Agentu
              </div>
            </div>

            <div class="p-6 border-l border-white/5">
              <div class="text-2xl sm:text-3xl md:text-4xl lg:text-5xl font-bold text-purple-400 mb-2">
                {@stats.slash_commands}+
              </div>
              <div class="text-gray-500 font-medium">
                Slash Commands
              </div>
            </div>

            <div class="p-6 border-l border-white/5">
              <div class="text-2xl sm:text-3xl md:text-4xl lg:text-5xl font-bold text-emerald-400 mb-2">
                {@stats.umbrella_apps}
              </div>
              <div class="text-gray-500 font-medium">
                Umbrella Apps
              </div>
            </div>

            <div class="p-6 border-l border-white/5">
              <div class="text-2xl sm:text-3xl md:text-4xl lg:text-5xl font-bold text-amber-400 mb-2">
                {@stats.elixir_files |> Integer.to_string() |> String.slice(0, 1)}K+
              </div>
              <div class="text-gray-500 font-medium">
                Elixir Files
              </div>
            </div>
          </div>
        </div>
      </section>

      <%!-- Use Cases Section --%>
      <section class="py-16 md:py-24 border-t border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="text-center mb-16">
            <h2 class="text-3xl md:text-4xl font-bold text-white mb-4">
              Pro Koho Je Prismatic
            </h2>
          </div>

          <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
            <div class="bg-white/[0.03] border border-white/5 rounded-lg p-6 text-center">
              <div class="w-12 h-12 bg-indigo-500/10 rounded-full flex items-center justify-center mx-auto mb-4">
                <svg class="w-6 h-6 text-indigo-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M3 6l3 1m0 0l-3 9a5.002 5.002 0 006.001 0M6 7l3 9M6 7l6-2m6 2l3-1m-3 1l-3 9a5.002 5.002 0 006.001 0M18 7l3 9m-3-9l-6-2m0-2v2m0 16V5m0 16H9m3 0h3"
                  />
                </svg>
              </div>
              <h3 class="font-bold text-white mb-2">Advokati</h3>
              <p class="text-sm text-gray-400">M&amp;A due diligence, KYC klientu</p>
            </div>

            <div class="bg-white/[0.03] border border-white/5 rounded-lg p-6 text-center">
              <div class="w-12 h-12 bg-purple-500/10 rounded-full flex items-center justify-center mx-auto mb-4">
                <svg
                  class="w-6 h-6 text-purple-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                  />
                </svg>
              </div>
              <h3 class="font-bold text-white mb-2">Compliance</h3>
              <p class="text-sm text-gray-400">AML audity, risk assessment</p>
            </div>

            <div class="bg-white/[0.03] border border-white/5 rounded-lg p-6 text-center">
              <div class="w-12 h-12 bg-emerald-500/10 rounded-full flex items-center justify-center mx-auto mb-4">
                <svg
                  class="w-6 h-6 text-emerald-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                  />
                </svg>
              </div>
              <h3 class="font-bold text-white mb-2">Investigatori</h3>
              <p class="text-sm text-gray-400">OSINT, background checks</p>
            </div>

            <div class="bg-white/[0.03] border border-white/5 rounded-lg p-6 text-center">
              <div class="w-12 h-12 bg-amber-500/10 rounded-full flex items-center justify-center mx-auto mb-4">
                <svg
                  class="w-6 h-6 text-amber-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
                  />
                </svg>
              </div>
              <h3 class="font-bold text-white mb-2">Korporaty</h3>
              <p class="text-sm text-gray-400">Vendor screening, fraud detection</p>
            </div>
          </div>
        </div>
      </section>

      <%!-- Final CTA Section --%>
      <section class="py-16 md:py-24 border-t border-white/5">
        <div class="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 text-center">
          <h2 class="text-3xl md:text-4xl font-bold text-white mb-6">
            Pripraveni transformovat vase investigace?
          </h2>
          <p class="text-lg text-gray-400 mb-10 max-w-2xl mx-auto">
            Zacnete s Prismatic jiz dnes. Prvni investigace zdarma.
          </p>

          <div class="flex flex-col sm:flex-row gap-4 justify-center">
            <.link
              navigate={~p"/hub/dashboard"}
              class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-gray-950 bg-white/[0.03] rounded-lg hover:bg-white/5 transition-all duration-200"
            >
              Open Platform
            </.link>

            <.link
              navigate={~p"/hub/dd"}
              class="inline-flex items-center justify-center px-8 py-4 text-lg font-semibold text-white border border-white/20 rounded-lg hover:bg-white/5 transition-all duration-200"
            >
              Due Diligence
            </.link>
          </div>
        </div>
      </section>

      <%!-- Related glossary terms --%>
      <section class="border-t border-white/5 py-12 bg-black/40" aria-label="Related glossary terms">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <h2 class="text-xs font-medium uppercase tracking-widest text-gray-500 mb-4">
            Related concepts
          </h2>
          <div class="flex flex-wrap gap-x-6 gap-y-3 text-sm">
            <.glossary_term_link slug="osint" />
            <.glossary_term_link slug="due-diligence" />
            <.glossary_term_link slug="compliance" />
            <.glossary_term_link slug="audit-trail" />
            <.glossary_term_link slug="kyc" />
            <.glossary_term_link slug="aml" />
          </div>
        </div>
      </section>

      <%!-- Footer --%>
      <footer class="border-t border-white/5 py-12">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex flex-col md:flex-row justify-between items-center">
            <div class="text-gray-600 text-sm mb-4 md:mb-0">
              &copy; 2026 Prismatic. Vsechna prava vyhrazena.
            </div>
            <div class="flex space-x-6 text-sm">
              <.link navigate={~p"/hub/dashboard"} class="text-gray-500 hover:text-white transition-colors">
                Dashboard
              </.link>
              <.link navigate={~p"/hub/osint"} class="text-gray-500 hover:text-white transition-colors">
                OSINT
              </.link>
              <.link navigate={~p"/hub/dd"} class="text-gray-500 hover:text-white transition-colors">
                DD Platform
              </.link>
            </div>
          </div>
        </div>
      </footer>
    </div>
    """
  end
end
