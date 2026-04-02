# TACH:INTEGRATION_OK - Landing page tested via integration
# DOCS:EXEMPT - LiveView callbacks documented via @moduledoc
# OTEL:NO_LOGGING_OK - Marketing page, no business logic telemetry
defmodule PrismaticWeb.Landing.DecisionLandingLive do
  @moduledoc """
  Controlled Dark landing page for Prismatic as Decision Infrastructure.

  Dual-layer brand: Myth (SIG NIHL) + System (PRISMATIC).
  Black/white/red palette. No gradients. No decorative noise.
  Every claim maps to a real system component.

  ## Sections

  - **Hero**: Value proposition with primary CTA
  - **System**: 4-stage pipeline explanation
  - **Modules**: 4 core system modules with outcomes
  - **Ecosystem**: Labs, Academy, Blog, Glossary, API links
  - **Architecture**: ASCII pipeline diagram with real function references
  - **Numbers**: Key platform metrics
  - **CTA**: Assessment request + system entry
  - **Footer**: Comprehensive link grid with all platform sections
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, page_title: "Prismatic — Decision Infrastructure", hide_navbar: true)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-black text-white">
      <%!-- Skip Navigation (WCAG 2.1 AA) --%>
      <a
        href="#main-content"
        class="sr-only focus:not-sr-only focus:absolute focus:top-2 focus:left-2 focus:z-50 focus:bg-white focus:text-black focus:px-4 focus:py-2 focus:text-sm"
      >
        Skip to main content
      </a>

      <%!-- Navigation --%>
      <nav class="border-b border-white/[0.08] px-6 py-4" aria-label="Main navigation">
        <div class="max-w-6xl mx-auto flex items-center justify-between">
          <.link navigate={~p"/"} class="text-lg font-medium tracking-wider" aria-label="Prismatic home">
            PRISMATIC
          </.link>
          <div class="hidden sm:flex items-center gap-8 text-sm text-gray-400">
            <a href="#system" class="hover:text-white transition-colors">System</a>
            <a href="#modules" class="hover:text-white transition-colors">Modules</a>
            <a href="#ecosystem" class="hover:text-white transition-colors">Ecosystem</a>
            <a href="#architecture" class="hover:text-white transition-colors">Architecture</a>
            <.link
              navigate={~p"/hub/dd/decisions"}
              class="border border-white px-4 py-1.5 text-white text-xs uppercase tracking-widest hover:bg-white hover:text-black transition-colors"
            >
              Enter System
            </.link>
          </div>
          <%!-- Mobile menu button --%>
          <button
            class="sm:hidden text-gray-400 hover:text-white"
            aria-label="Toggle navigation menu"
            phx-click={toggle_mobile_menu()}
          >
            <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 6h16M4 12h16M4 18h16" />
            </svg>
          </button>
        </div>
        <%!-- Mobile menu --%>
        <div id="mobile-menu" class="hidden sm:hidden mt-4 pb-4 border-t border-white/[0.08] pt-4 space-y-3">
          <a href="#system" class="block text-sm text-gray-400 hover:text-white transition-colors">System</a>
          <a href="#modules" class="block text-sm text-gray-400 hover:text-white transition-colors">Modules</a>
          <a href="#ecosystem" class="block text-sm text-gray-400 hover:text-white transition-colors">Ecosystem</a>
          <a href="#architecture" class="block text-sm text-gray-400 hover:text-white transition-colors">Architecture</a>
          <.link navigate={~p"/hub/dd/decisions"} class="block text-sm text-white font-medium">
            Enter System
          </.link>
          <.link navigate={~p"/blog"} class="block text-sm text-gray-400 hover:text-white transition-colors">
            Blog
          </.link>
          <.link navigate={~p"/glossary"} class="block text-sm text-gray-400 hover:text-white transition-colors">
            Glossary
          </.link>
        </div>
      </nav>

      <main id="main-content">
        <%!-- Hero --%>
        <section class="px-6 py-32 sm:py-40" aria-labelledby="hero-heading">
          <div class="max-w-6xl mx-auto">
            <div class="max-w-3xl">
              <h1 id="hero-heading" class="text-4xl sm:text-5xl lg:text-6xl font-bold leading-[1.1] tracking-tight">
                Decisions under uncertainty.<br />
                <span class="text-red-600">Without guessing.</span>
              </h1>
              <p class="mt-8 text-lg sm:text-xl text-gray-400 leading-relaxed max-w-2xl">
                Prismatic builds traceable, auditable decision systems
                for <.link
                  navigate={~p"/hub/dd/cases"}
                  class="text-white underline decoration-white/30 underline-offset-4 hover:decoration-white transition-colors"
                >
                  due diligence
                </.link>, <.link
                  navigate={~p"/hub/dd/decisions"}
                  class="text-white underline decoration-white/30 underline-offset-4 hover:decoration-white transition-colors"
                >
                  risk intelligence
                </.link>, and <.link
                  navigate={~p"/hub/osint/reports"}
                  class="text-white underline decoration-white/30 underline-offset-4 hover:decoration-white transition-colors"
                >
                  investigation workflows
                </.link>.
              </p>
              <p class="mt-4 text-sm text-gray-600 italic font-serif">
                Powered by epistemic pressure. 157+ OSINT sources. Deterministic scoring.
              </p>
              <div class="mt-12 flex flex-col sm:flex-row gap-4">
                <.link
                  navigate={~p"/hub/dd/decisions"}
                  class="inline-block bg-white text-black px-8 py-3 text-sm font-medium uppercase tracking-widest hover:bg-gray-200 transition-colors text-center"
                >
                  Enter the System
                </.link>
                <a
                  href="#system"
                  class="inline-block border border-white/30 px-8 py-3 text-sm font-medium uppercase tracking-widest text-gray-300 hover:border-white hover:text-white transition-colors text-center"
                >
                  See How It Works
                </a>
              </div>
            </div>
          </div>
        </section>

        <%!-- System Description --%>
        <section id="system" class="px-6 py-24 border-t border-white/[0.08]" aria-labelledby="system-heading">
          <div class="max-w-6xl mx-auto">
            <div class="max-w-xl mb-16">
              <span class="text-xs uppercase tracking-widest text-red-600">The System</span>
              <h2 id="system-heading" class="mt-4 text-3xl font-bold">
                Decision infrastructure,<br />not another AI tool.
              </h2>
              <p class="mt-4 text-gray-400">
                Evidence in. Hypotheses compete. Scores computed deterministically.
                Recommendations traceable to source. Outcomes tracked. System calibrates.
              </p>
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-px bg-white/[0.08]">
              <.link navigate={~p"/hub/dd/cases"} class="bg-black p-8 hover:bg-white/[0.03] transition-colors group">
                <span class="text-xs uppercase tracking-widest text-gray-500">Input</span>
                <h3 class="mt-3 text-lg font-medium group-hover:text-white transition-colors">Evidence Collection</h3>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  157+ OSINT sources. Manual input. Document ingestion.
                  Every item tracked with provenance and reliability score.
                </p>
              </.link>
              <.link navigate={~p"/hub/dd/decisions"} class="bg-black p-8 hover:bg-white/[0.03] transition-colors group">
                <span class="text-xs uppercase tracking-widest text-gray-500">Analysis</span>
                <h3 class="mt-3 text-lg font-medium group-hover:text-white transition-colors">Hypothesis Competition</h3>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  Explicit competing hypotheses. Bayesian posterior updating.
                  No hidden assumptions. Every hypothesis evaluated against evidence.
                </p>
              </.link>
              <.link navigate={~p"/hub/dd/decisions"} class="bg-black p-8 hover:bg-white/[0.03] transition-colors group">
                <span class="text-xs uppercase tracking-widest text-gray-500">Output</span>
                <h3 class="mt-3 text-lg font-medium group-hover:text-white transition-colors">Deterministic Scoring</h3>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  4-dimension scorecard. Weighted contributions.
                  Contradiction detection. Confidence derived from data, not vibes.
                </p>
              </.link>
              <.link navigate={~p"/hub/dd/decisions"} class="bg-black p-8 hover:bg-white/[0.03] transition-colors group">
                <span class="text-xs uppercase tracking-widest text-gray-500">Feedback</span>
                <h3 class="mt-3 text-lg font-medium group-hover:text-white transition-colors">Outcome Tracking</h3>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  Record actual outcomes. Compare against recommendations.
                  Measure accuracy. System improves through calibration.
                </p>
              </.link>
            </div>
          </div>
        </section>

        <%!-- Modules --%>
        <section id="modules" class="px-6 py-24 border-t border-white/[0.08]" aria-labelledby="modules-heading">
          <div class="max-w-6xl mx-auto">
            <div class="max-w-xl mb-16">
              <span class="text-xs uppercase tracking-widest text-red-600">Modules</span>
              <h2 id="modules-heading" class="mt-4 text-3xl font-bold">Four systems.<br />One decision authority.</h2>
            </div>

            <div class="space-y-px">
              <%!-- Module 1: Due Diligence --%>
              <.link
                navigate={~p"/hub/dd/cases"}
                class="block bg-gray-950 p-8 sm:p-12 border-l-2 border-red-600 hover:bg-white/[0.02] transition-colors group"
              >
                <div class="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-6">
                  <div class="flex-1">
                    <span class="text-xs uppercase tracking-widest text-gray-500">01</span>
                    <h3 class="mt-2 text-xl font-bold group-hover:text-white transition-colors">Due Diligence Engine</h3>
                    <p class="mt-3 text-gray-400 max-w-xl">
                      Investment and M&A due diligence with structured evidence,
                      competing hypotheses, and deterministic risk scoring.
                    </p>
                    <ul class="mt-4 space-y-2 text-sm text-gray-500" role="list">
                      <li class="flex items-start gap-2">
                        <span class="text-red-600 mt-0.5" aria-hidden="true">_</span>
                        Evidence collection from 157+ OSINT sources with provenance
                      </li>
                      <li class="flex items-start gap-2">
                        <span class="text-red-600 mt-0.5" aria-hidden="true">_</span>
                        Multi-dimension scoring: legal, financial, integrity, evidence completeness
                      </li>
                      <li class="flex items-start gap-2">
                        <span class="text-red-600 mt-0.5" aria-hidden="true">_</span>
                        Competing hypothesis evaluation with Bayesian posterior updating
                      </li>
                    </ul>
                  </div>
                  <div class="sm:text-right">
                    <span class="text-xs uppercase tracking-widest text-gray-600">Outcome</span>
                    <p class="mt-1 text-sm text-gray-300">
                      Proceed / Caution / Halt recommendation<br /> with confidence score and evidence trail.<br />
                      Under 48 hours.
                    </p>
                  </div>
                </div>
              </.link>

              <%!-- Module 2: Risk Intelligence --%>
              <.link
                navigate={~p"/hub/dd/decisions"}
                class="block bg-gray-950 p-8 sm:p-12 border-l-2 border-white/20 hover:border-white/40 hover:bg-white/[0.02] transition-colors group"
              >
                <div class="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-6">
                  <div class="flex-1">
                    <span class="text-xs uppercase tracking-widest text-gray-500">02</span>
                    <h3 class="mt-2 text-xl font-bold group-hover:text-white transition-colors">
                      Risk Intelligence System
                    </h3>
                    <p class="mt-3 text-gray-400 max-w-xl">
                      Continuous external risk monitoring with behavioral anomaly detection
                      and board-grade reporting.
                    </p>
                    <ul class="mt-4 space-y-2 text-sm text-gray-500" role="list">
                      <li class="flex items-start gap-2">
                        <span class="text-gray-600 mt-0.5" aria-hidden="true">_</span>
                        Structured scoring pipeline across 8 risk dimensions
                      </li>
                      <li class="flex items-start gap-2">
                        <span class="text-gray-600 mt-0.5" aria-hidden="true">_</span>
                        Statistical anomaly detection with drift monitoring
                      </li>
                      <li class="flex items-start gap-2">
                        <span class="text-gray-600 mt-0.5" aria-hidden="true">_</span>
                        NIS2, DORA, ZKB compliance mapping with evidence chains
                      </li>
                    </ul>
                  </div>
                  <div class="sm:text-right">
                    <span class="text-xs uppercase tracking-widest text-gray-600">Outcome</span>
                    <p class="mt-1 text-sm text-gray-300">
                      Quantified risk scores, continuously updated.<br /> Every score traceable to source evidence.
                    </p>
                  </div>
                </div>
              </.link>

              <%!-- Module 3: OSINT --%>
              <.link
                navigate={~p"/hub/osint/tools"}
                class="block bg-gray-950 p-8 sm:p-12 border-l-2 border-white/20 hover:border-white/40 hover:bg-white/[0.02] transition-colors group"
              >
                <div class="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-6">
                  <div class="flex-1">
                    <span class="text-xs uppercase tracking-widest text-gray-500">03</span>
                    <h3 class="mt-2 text-xl font-bold group-hover:text-white transition-colors">
                      OSINT Investigation Platform
                    </h3>
                    <p class="mt-3 text-gray-400 max-w-xl">
                      Multi-source intelligence gathering with entity resolution
                      and relationship graph analysis.
                    </p>
                    <ul class="mt-4 space-y-2 text-sm text-gray-500" role="list">
                      <li class="flex items-start gap-2">
                        <span class="text-gray-600 mt-0.5" aria-hidden="true">_</span>
                        157+ self-registering OSINT adapters (Czech, EU, global)
                      </li>
                      <li class="flex items-start gap-2">
                        <span class="text-gray-600 mt-0.5" aria-hidden="true">_</span>
                        Entity resolution with graph-based relationship mapping
                      </li>
                      <li class="flex items-start gap-2">
                        <span class="text-gray-600 mt-0.5" aria-hidden="true">_</span>
                        Real-time investigation session orchestration
                      </li>
                    </ul>
                  </div>
                  <div class="sm:text-right">
                    <span class="text-xs uppercase tracking-widest text-gray-600">Outcome</span>
                    <p class="mt-1 text-sm text-gray-300">
                      Comprehensive intelligence dossier.<br /> Cross-referenced. Source-attributed.<br />
                      Confidence-weighted.
                    </p>
                  </div>
                </div>
              </.link>

              <%!-- Module 4: Strategic Decision --%>
              <.link
                navigate={~p"/hub/dd/decisions"}
                class="block bg-gray-950 p-8 sm:p-12 border-l-2 border-white/20 hover:border-white/40 hover:bg-white/[0.02] transition-colors group"
              >
                <div class="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-6">
                  <div class="flex-1">
                    <span class="text-xs uppercase tracking-widest text-gray-500">04</span>
                    <h3 class="mt-2 text-xl font-bold group-hover:text-white transition-colors">
                      Strategic Decision Layer
                    </h3>
                    <p class="mt-3 text-gray-400 max-w-xl">
                      Epistemic decision infrastructure that separates evidence from opinion,
                      tracks outcomes, and calibrates over time.
                    </p>
                    <ul class="mt-4 space-y-2 text-sm text-gray-500" role="list">
                      <li class="flex items-start gap-2">
                        <span class="text-gray-600 mt-0.5" aria-hidden="true">_</span>
                        Explicit hypothesis competition with evidence linking
                      </li>
                      <li class="flex items-start gap-2">
                        <span class="text-gray-600 mt-0.5" aria-hidden="true">_</span>
                        Confidence derived from evidence quantity, quality, consistency
                      </li>
                      <li class="flex items-start gap-2">
                        <span class="text-gray-600 mt-0.5" aria-hidden="true">_</span>
                        Outcome tracking with recommendation-vs-reality calibration
                      </li>
                    </ul>
                  </div>
                  <div class="sm:text-right">
                    <span class="text-xs uppercase tracking-widest text-gray-600">Outcome</span>
                    <p class="mt-1 text-sm text-gray-300">
                      Every decision traceable to evidence.<br /> Every recommendation auditable.<br />
                      System accuracy measurable.
                    </p>
                  </div>
                </div>
              </.link>
            </div>
          </div>
        </section>

        <%!-- Ecosystem --%>
        <section id="ecosystem" class="px-6 py-24 border-t border-white/[0.08]" aria-labelledby="ecosystem-heading">
          <div class="max-w-6xl mx-auto">
            <div class="max-w-xl mb-16">
              <span class="text-xs uppercase tracking-widest text-red-600">Ecosystem</span>
              <h2 id="ecosystem-heading" class="mt-4 text-3xl font-bold">Experiment. Learn. Integrate.</h2>
              <p class="mt-4 text-gray-400">
                Five interconnected surfaces for every stage of adoption and depth of understanding.
              </p>
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-px bg-white/[0.08]">
              <.link navigate={~p"/blog"} class="bg-black p-8 hover:bg-white/[0.03] transition-colors group">
                <span class="text-xs uppercase tracking-widest text-gray-500">Read</span>
                <h3 class="mt-3 text-lg font-medium group-hover:text-white transition-colors">Blog</h3>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  101 articles on intelligence operations, decision theory,
                  OSINT methodology, and platform engineering. Updated weekly.
                </p>
                <span class="inline-flex items-center mt-4 text-xs text-gray-600 group-hover:text-gray-300 transition-colors">
                  Browse articles
                  <svg class="w-3 h-3 ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                  </svg>
                </span>
              </.link>

              <.link navigate={~p"/glossary"} class="bg-black p-8 hover:bg-white/[0.03] transition-colors group">
                <span class="text-xs uppercase tracking-widest text-gray-500">Reference</span>
                <h3 class="mt-3 text-lg font-medium group-hover:text-white transition-colors">Glossary</h3>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  Comprehensive terminology reference for OSINT, due diligence,
                  risk assessment, and intelligence concepts. Searchable and cross-linked.
                </p>
                <span class="inline-flex items-center mt-4 text-xs text-gray-600 group-hover:text-gray-300 transition-colors">
                  Explore terms
                  <svg class="w-3 h-3 ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                  </svg>
                </span>
              </.link>

              <.link navigate={~p"/hub/academy"} class="bg-black p-8 hover:bg-white/[0.03] transition-colors group">
                <span class="text-xs uppercase tracking-widest text-gray-500">Learn</span>
                <h3 class="mt-3 text-lg font-medium group-hover:text-white transition-colors">Academy</h3>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  Structured learning paths for mastering investigation workflows,
                  agent development, and epistemic decision frameworks.
                </p>
                <span class="inline-flex items-center mt-4 text-xs text-gray-600 group-hover:text-gray-300 transition-colors">
                  Start learning
                  <svg class="w-3 h-3 ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                  </svg>
                </span>
              </.link>

              <.link navigate={~p"/labs"} class="bg-black p-8 hover:bg-white/[0.03] transition-colors group">
                <span class="text-xs uppercase tracking-widest text-gray-500">Experiment</span>
                <h3 class="mt-3 text-lg font-medium group-hover:text-white transition-colors">Labs</h3>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  Sandbox for prototyping intelligence pipelines, testing OSINT adapters,
                  and validating hypotheses before production deployment.
                </p>
                <span class="inline-flex items-center mt-4 text-xs text-gray-600 group-hover:text-gray-300 transition-colors">
                  Enter labs
                  <svg class="w-3 h-3 ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                  </svg>
                </span>
              </.link>

              <.link navigate={~p"/hub/api"} class="bg-black p-8 hover:bg-white/[0.03] transition-colors group">
                <span class="text-xs uppercase tracking-widest text-gray-500">Integrate</span>
                <h3 class="mt-3 text-lg font-medium group-hover:text-white transition-colors">REST API</h3>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  Auto-introspecting OpenAPI 3.0 gateway. Every public function exposed
                  as documented endpoints. SwaggerUI included. Zero configuration.
                </p>
                <span class="inline-flex items-center mt-4 text-xs text-gray-600 group-hover:text-gray-300 transition-colors">
                  View API docs
                  <svg class="w-3 h-3 ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                  </svg>
                </span>
              </.link>

              <.link navigate={~p"/hub/osint/tools"} class="bg-black p-8 hover:bg-white/[0.03] transition-colors group">
                <span class="text-xs uppercase tracking-widest text-gray-500">Discover</span>
                <h3 class="mt-3 text-lg font-medium group-hover:text-white transition-colors">OSINT Toolbox</h3>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  Browse 157+ self-registering intelligence adapters. Czech business registers,
                  sanctions lists, EU/UK/US databases, global sources.
                </p>
                <span class="inline-flex items-center mt-4 text-xs text-gray-600 group-hover:text-gray-300 transition-colors">
                  Browse tools
                  <svg class="w-3 h-3 ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                  </svg>
                </span>
              </.link>
            </div>
          </div>
        </section>

        <%!-- Featured Content --%>
        <section class="px-6 py-24 border-t border-white/[0.08]" aria-labelledby="content-heading">
          <div class="max-w-6xl mx-auto">
            <div class="flex items-end justify-between mb-16">
              <div class="max-w-xl">
                <span class="text-xs uppercase tracking-widest text-red-600">From the Blog</span>
                <h2 id="content-heading" class="mt-4 text-3xl font-bold">Thinking in public.</h2>
                <p class="mt-4 text-gray-400">
                  101 articles on intelligence operations, decision theory, and platform engineering.
                </p>
              </div>
              <.link
                navigate={~p"/blog"}
                class="hidden sm:inline-flex items-center text-sm text-gray-500 hover:text-white transition-colors"
              >
                All articles
                <svg class="w-3 h-3 ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                </svg>
              </.link>
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-3 gap-px bg-white/[0.08]">
              <.link
                navigate={~p"/blog/understanding-epistemic-confidence"}
                class="bg-black p-8 hover:bg-white/[0.03] transition-colors group"
              >
                <span class="text-xs uppercase tracking-widest text-gray-600">Decision Theory</span>
                <h3 class="mt-3 text-lg font-medium group-hover:text-white transition-colors">
                  Understanding Epistemic Confidence
                </h3>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  How Prismatic separates what we know from what we think we know,
                  and why the distinction matters for due diligence.
                </p>
              </.link>
              <.link
                navigate={~p"/blog/osint-methodology-for-corporate-investigations"}
                class="bg-black p-8 hover:bg-white/[0.03] transition-colors group"
              >
                <span class="text-xs uppercase tracking-widest text-gray-600">OSINT</span>
                <h3 class="mt-3 text-lg font-medium group-hover:text-white transition-colors">
                  OSINT Methodology for Corporate Investigations
                </h3>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  A structured approach to open-source intelligence gathering
                  for M&A and corporate risk assessment.
                </p>
              </.link>
              <.link
                navigate={~p"/blog/building-decision-systems-with-elixir"}
                class="bg-black p-8 hover:bg-white/[0.03] transition-colors group"
              >
                <span class="text-xs uppercase tracking-widest text-gray-600">Engineering</span>
                <h3 class="mt-3 text-lg font-medium group-hover:text-white transition-colors">
                  Building Decision Systems with Elixir
                </h3>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  Why the BEAM is the right runtime for systems where
                  determinism, traceability, and fault tolerance matter.
                </p>
              </.link>
            </div>

            <div class="mt-6 text-center sm:hidden">
              <.link
                navigate={~p"/blog"}
                class="inline-flex items-center text-sm text-gray-500 hover:text-white transition-colors"
              >
                All articles
                <svg class="w-3 h-3 ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                </svg>
              </.link>
            </div>
          </div>
        </section>

        <%!-- Architecture --%>
        <section id="architecture" class="px-6 py-24 border-t border-white/[0.08]" aria-labelledby="architecture-heading">
          <div class="max-w-6xl mx-auto">
            <div class="max-w-xl mb-16">
              <span class="text-xs uppercase tracking-widest text-red-600">Architecture</span>
              <h2 id="architecture-heading" class="mt-4 text-3xl font-bold">Every node is a real component.</h2>
              <p class="mt-4 text-gray-400">
                Not a diagram of aspirations. A map of running infrastructure. <.link
                  navigate={~p"/hub/kernel/routes"}
                  class="text-white underline decoration-white/30 underline-offset-4 hover:decoration-white transition-colors"
                >
                  Explore the architecture
                </.link>.
              </p>
            </div>

            <div
              class="bg-gray-950 border border-white/[0.08] p-8 sm:p-12 font-mono text-sm overflow-x-auto"
              role="img"
              aria-label="System architecture pipeline showing Input, Context, Agents, Orchestration flowing to Validation, Decision, Audit, and Calibration"
            >
              <pre class="text-gray-400 leading-relaxed"><span class="text-white">INPUT</span>              <span class="text-white">CONTEXT</span>           <span class="text-white">AGENTS</span>            <span class="text-white">ORCHESTRATION</span>
    +-----------+     +------------+    +-------------+   +---------------+
    | Case      |---->| Entity     |--->| OSINT       |-->| Session       |
    | Evidence  |     | Resolution |    | Adapters    |   | Coordinator   |
    | Target    |     | Graph      |    | (157+)      |   | Pipeline      |
    +-----------+     +------------+    +-------------+   +---------------+
                                                        |
                                                        v
    <span class="text-white">VALIDATION</span>         <span class="text-white">DECISION</span>          <span class="text-white">AUDIT</span>            <span class="text-red-600">CALIBRATION</span>
    +-----------+     +------------+    +-------------+   +---------------+
    | Epistemic |---->| Scoring    |--->| Evidence    |-->| Outcome       |
    | Confidence|     | Engine     |    | Chain       |   | Tracking      |
    | Nabla     |     | Hypothesis |    | Provenance  |   | Recalibration |
    +-----------+     +------------+    +-------------+   +---------------+</pre>
            </div>

            <div class="mt-8 grid grid-cols-2 sm:grid-cols-4 gap-px bg-white/[0.08]">
              <.link navigate={~p"/hub/dd/cases"} class="bg-black p-6 hover:bg-white/[0.03] transition-colors group">
                <span class="font-mono text-xs text-red-600">INPUT</span>
                <p class="mt-2 text-xs text-gray-500 group-hover:text-gray-400 transition-colors">
                  DecisionEngine.create_case/1<br />DecisionEngine.add_evidence/2
                </p>
              </.link>
              <.link navigate={~p"/hub/osint/tools"} class="bg-black p-6 hover:bg-white/[0.03] transition-colors group">
                <span class="font-mono text-xs text-red-600">AGENTS</span>
                <p class="mt-2 text-xs text-gray-500 group-hover:text-gray-400 transition-colors">
                  PrismaticOsintSources<br />157+ self-registering adapters
                </p>
              </.link>
              <.link navigate={~p"/hub/dd/decisions"} class="bg-black p-6 hover:bg-white/[0.03] transition-colors group">
                <span class="font-mono text-xs text-red-600">DECISION</span>
                <p class="mt-2 text-xs text-gray-500 group-hover:text-gray-400 transition-colors">
                  ScoringEngine.compute/2<br />RecommendationEngine.generate/3
                </p>
              </.link>
              <.link navigate={~p"/hub/dd/decisions"} class="bg-black p-6 hover:bg-white/[0.03] transition-colors group">
                <span class="font-mono text-xs text-red-600">CALIBRATION</span>
                <p class="mt-2 text-xs text-gray-500 group-hover:text-gray-400 transition-colors">
                  OutcomeRecord<br />calibration_summary/0
                </p>
              </.link>
            </div>
          </div>
        </section>

        <%!-- Numbers --%>
        <section class="px-6 py-24 border-t border-white/[0.08]" aria-labelledby="numbers-heading">
          <div class="max-w-6xl mx-auto">
            <h2 id="numbers-heading" class="sr-only">Platform metrics</h2>
            <div class="grid grid-cols-2 sm:grid-cols-4 gap-px bg-white/[0.08]">
              <.link
                navigate={~p"/hub/osint/tools"}
                class="bg-black p-8 text-center hover:bg-white/[0.03] transition-colors group"
              >
                <span class="text-3xl font-bold group-hover:text-white transition-colors">157+</span>
                <p class="mt-2 text-xs text-gray-500 uppercase tracking-widest">Intelligence Sources</p>
              </.link>
              <.link
                navigate={~p"/hub/dd/decisions"}
                class="bg-black p-8 text-center hover:bg-white/[0.03] transition-colors group"
              >
                <span class="text-3xl font-bold group-hover:text-white transition-colors">4</span>
                <p class="mt-2 text-xs text-gray-500 uppercase tracking-widest">Scoring Dimensions</p>
              </.link>
              <div class="bg-black p-8 text-center">
                <span class="text-3xl font-bold">100%</span>
                <p class="mt-2 text-xs text-gray-500 uppercase tracking-widest">Audit Trail</p>
              </div>
              <div class="bg-black p-8 text-center">
                <span class="text-3xl font-bold">&lt;48h</span>
                <p class="mt-2 text-xs text-gray-500 uppercase tracking-widest">To Recommendation</p>
              </div>
            </div>
          </div>
        </section>

        <%!-- Technology --%>
        <section class="px-6 py-24 border-t border-white/[0.08]" aria-labelledby="technology-heading">
          <div class="max-w-6xl mx-auto">
            <div class="max-w-xl mb-16">
              <span class="text-xs uppercase tracking-widest text-red-600">Technology</span>
              <h2 id="technology-heading" class="mt-4 text-3xl font-bold">Built on battle-tested foundations.</h2>
              <p class="mt-4 text-gray-400">
                Erlang/OTP for fault tolerance. Elixir for productivity. Phoenix for real-time.
                No microservices churn. One system that works.
              </p>
            </div>

            <div class="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-px bg-white/[0.08]">
              <div class="bg-black p-6 text-center">
                <span class="text-lg font-bold text-white">Elixir</span>
                <p class="mt-1 text-xs text-gray-500">Functional. Concurrent.</p>
              </div>
              <div class="bg-black p-6 text-center">
                <span class="text-lg font-bold text-white">OTP</span>
                <p class="mt-1 text-xs text-gray-500">Fault tolerance.</p>
              </div>
              <div class="bg-black p-6 text-center">
                <span class="text-lg font-bold text-white">Phoenix</span>
                <p class="mt-1 text-xs text-gray-500">Real-time LiveView.</p>
              </div>
              <div class="bg-black p-6 text-center">
                <span class="text-lg font-bold text-white">PostgreSQL</span>
                <p class="mt-1 text-xs text-gray-500">ACID. Proven.</p>
              </div>
              <div class="bg-black p-6 text-center">
                <span class="text-lg font-bold text-white">Meilisearch</span>
                <p class="mt-1 text-xs text-gray-500">Full-text search.</p>
              </div>
              <div class="bg-black p-6 text-center">
                <span class="text-lg font-bold text-white">Tailwind</span>
                <p class="mt-1 text-xs text-gray-500">Utility-first CSS.</p>
              </div>
            </div>

            <div class="mt-8 grid grid-cols-1 sm:grid-cols-3 gap-px bg-white/[0.08]">
              <div class="bg-black p-8">
                <span class="font-mono text-xs text-red-600">RUNTIME</span>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  110 umbrella apps on the BEAM. Supervision trees for self-healing.
                  Hot code upgrades. Sub-millisecond GenServer latency.
                </p>
              </div>
              <div class="bg-black p-8">
                <span class="font-mono text-xs text-red-600">QUALITY</span>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  18-pillar doctrine enforcement. 9 blocking pre-commit hooks.
                  Zero bare rescues. Zero SQL injection. Automated testing.
                </p>
              </div>
              <div class="bg-black p-8">
                <span class="font-mono text-xs text-red-600">INTELLIGENCE</span>
                <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                  550+ AIAD agents. Self-registering OSINT adapters.
                  Epistemic confidence framework. Deterministic scoring.
                </p>
              </div>
            </div>
          </div>
        </section>

        <%!-- Use Cases --%>
        <section class="px-6 py-24 border-t border-white/[0.08]" aria-labelledby="usecases-heading">
          <div class="max-w-6xl mx-auto">
            <div class="max-w-xl mb-16">
              <span class="text-xs uppercase tracking-widest text-red-600">Use Cases</span>
              <h2 id="usecases-heading" class="mt-4 text-3xl font-bold">Built for high-stakes decisions.</h2>
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-3 gap-px bg-white/[0.08]">
              <.link navigate={~p"/corporate-dd"} class="bg-black p-8 hover:bg-white/[0.03] transition-colors group">
                <h3 class="text-lg font-medium group-hover:text-white transition-colors">M&A Due Diligence</h3>
                <p class="mt-3 text-sm text-gray-500 leading-relaxed">
                  Pre-acquisition target assessment. Entity ownership chains.
                  Beneficial owner identification. Legal proceeding discovery.
                  Cross-border compliance verification.
                </p>
              </.link>
              <.link navigate={~p"/hr-screening"} class="bg-black p-8 hover:bg-white/[0.03] transition-colors group">
                <h3 class="text-lg font-medium group-hover:text-white transition-colors">HR Screening</h3>
                <p class="mt-3 text-sm text-gray-500 leading-relaxed">
                  Executive vetting and background verification.
                  Sanctions and watchlist screening. Professional history validation.
                  Conflict of interest detection.
                </p>
              </.link>
              <.link navigate={~p"/osint-dossier"} class="bg-black p-8 hover:bg-white/[0.03] transition-colors group">
                <h3 class="text-lg font-medium group-hover:text-white transition-colors">OSINT Dossier</h3>
                <p class="mt-3 text-sm text-gray-500 leading-relaxed">
                  Comprehensive open-source intelligence compilation.
                  Multi-source correlation. Entity relationship mapping.
                  Evidence-weighted confidence scoring.
                </p>
              </.link>
            </div>
          </div>
        </section>

        <%!-- CTA --%>
        <section class="px-6 py-24 border-t border-white/[0.08]" aria-labelledby="cta-heading">
          <div class="max-w-6xl mx-auto text-center">
            <h2 id="cta-heading" class="text-3xl font-bold">Ready to stop guessing.</h2>
            <p class="mt-4 text-gray-400 max-w-lg mx-auto">
              Request an assessment or enter the system directly.
            </p>
            <div class="mt-8 flex flex-col sm:flex-row gap-4 justify-center">
              <a
                href="mailto:korczis@gmail.com?subject=Prismatic Assessment Request"
                class="inline-block bg-white text-black px-8 py-3 text-sm font-medium uppercase tracking-widest hover:bg-gray-200 transition-colors"
              >
                Request Assessment
              </a>
              <.link
                navigate={~p"/hub/dd/decisions"}
                class="inline-block border border-white/30 px-8 py-3 text-sm font-medium uppercase tracking-widest text-gray-300 hover:border-white hover:text-white transition-colors"
              >
                Enter the System
              </.link>
            </div>
            <p class="mt-6 text-xs text-gray-600">
              Or explore the <.link navigate={~p"/blog"} class="text-gray-400 hover:text-white transition-colors">blog</.link>, <.link
                navigate={~p"/glossary"}
                class="text-gray-400 hover:text-white transition-colors"
              >glossary</.link>,
              or <.link navigate={~p"/hub/academy"} class="text-gray-400 hover:text-white transition-colors">academy</.link>
              first.
            </p>
          </div>
        </section>
      </main>

      <%!-- Footer --%>
      <footer class="px-6 py-16 border-t border-white/[0.08]" aria-label="Site footer">
        <div class="max-w-6xl mx-auto">
          <div class="grid grid-cols-2 sm:grid-cols-4 gap-8 mb-12">
            <div>
              <h4 class="text-xs font-medium uppercase tracking-widest text-gray-500 mb-4">Platform</h4>
              <ul class="space-y-2 text-sm text-gray-600" role="list">
                <li>
                  <.link navigate={~p"/hub/dd/cases"} class="hover:text-white transition-colors">Due Diligence</.link>
                </li>
                <li>
                  <.link navigate={~p"/hub/dd/decisions"} class="hover:text-white transition-colors">Decisions</.link>
                </li>
                <li>
                  <.link navigate={~p"/hub/osint/reports"} class="hover:text-white transition-colors">OSINT Reports</.link>
                </li>
                <li>
                  <.link navigate={~p"/hub/osint/tools"} class="hover:text-white transition-colors">OSINT Toolbox</.link>
                </li>
                <li>
                  <.link navigate={~p"/hub/analytics/dashboard"} class="hover:text-white transition-colors">
                    Analytics
                  </.link>
                </li>
              </ul>
            </div>
            <div>
              <h4 class="text-xs font-medium uppercase tracking-widest text-gray-500 mb-4">Ecosystem</h4>
              <ul class="space-y-2 text-sm text-gray-600" role="list">
                <li><.link navigate={~p"/blog"} class="hover:text-white transition-colors">Blog</.link></li>
                <li><.link navigate={~p"/glossary"} class="hover:text-white transition-colors">Glossary</.link></li>
                <li><.link navigate={~p"/hub/academy"} class="hover:text-white transition-colors">Academy</.link></li>
                <li><.link navigate={~p"/labs"} class="hover:text-white transition-colors">Labs</.link></li>
                <li><.link navigate={~p"/hub/api"} class="hover:text-white transition-colors">API</.link></li>
              </ul>
            </div>
            <div>
              <h4 class="text-xs font-medium uppercase tracking-widest text-gray-500 mb-4">Use Cases</h4>
              <ul class="space-y-2 text-sm text-gray-600" role="list">
                <li>
                  <.link navigate={~p"/corporate-dd"} class="hover:text-white transition-colors">M&A Due Diligence</.link>
                </li>
                <li><.link navigate={~p"/hr-screening"} class="hover:text-white transition-colors">HR Screening</.link></li>
                <li>
                  <.link navigate={~p"/osint-dossier"} class="hover:text-white transition-colors">OSINT Dossier</.link>
                </li>
                <li>
                  <.link navigate={~p"/hub/perimeter"} class="hover:text-white transition-colors">Perimeter (EASM)</.link>
                </li>
              </ul>
            </div>
            <div>
              <h4 class="text-xs font-medium uppercase tracking-widest text-gray-500 mb-4">System</h4>
              <ul class="space-y-2 text-sm text-gray-600" role="list">
                <li><.link navigate={~p"/hub/kernel"} class="hover:text-white transition-colors">Kernel</.link></li>
                <li><.link navigate={~p"/hub/agents"} class="hover:text-white transition-colors">Agents</.link></li>
                <li>
                  <.link navigate={~p"/hub/health-dashboard"} class="hover:text-white transition-colors">Health</.link>
                </li>
                <li><.link navigate={~p"/developers"} class="hover:text-white transition-colors">Developers</.link></li>
              </ul>
            </div>
          </div>
          <div class="flex flex-col sm:flex-row items-center justify-between gap-4 pt-8 border-t border-white/[0.08]">
            <div class="flex items-center gap-6">
              <span class="text-sm font-medium tracking-wider">PRISMATIC</span>
              <span class="text-xs text-gray-600">Decision Infrastructure under Uncertainty</span>
            </div>
            <div class="flex items-center gap-6 text-xs text-gray-600">
              <a
                href="https://github.com/korczis/prismatic-platform"
                class="hover:text-gray-400 transition-colors"
                aria-label="GitHub repository"
              >
                GitHub
              </a>
              <a
                href="https://gitlab.com/korczis/prismatic-platform"
                class="hover:text-gray-400 transition-colors"
                aria-label="GitLab repository"
              >
                GitLab
              </a>
              <a href="mailto:korczis@gmail.com" class="hover:text-gray-400 transition-colors">Contact</a>
              <span class="font-serif italic text-gray-700">SIG NIHL</span>
            </div>
          </div>
        </div>
      </footer>
    </div>
    """
  end

  defp toggle_mobile_menu do
    %Phoenix.LiveView.JS{}
    |> Phoenix.LiveView.JS.toggle(to: "#mobile-menu")
  end
end
