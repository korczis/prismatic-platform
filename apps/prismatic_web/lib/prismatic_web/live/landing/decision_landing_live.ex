# TACH:INTEGRATION_OK - Landing page tested via integration
# DOCS:EXEMPT - LiveView callbacks documented via @moduledoc
# OTEL:NO_LOGGING_OK - Marketing page, no business logic telemetry
defmodule PrismaticWeb.Landing.DecisionLandingLive do
  @moduledoc """
  Controlled Dark landing page for Prismatic as Decision Infrastructure.

  Dual-layer brand: Myth (SIG NIHL) + System (PRISMATIC).
  Black/white/red palette. No gradients. No decorative noise.
  Every claim maps to a real system component.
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
      <%!-- Navigation --%>
      <nav class="border-b border-white/[0.08] px-6 py-4">
        <div class="max-w-6xl mx-auto flex items-center justify-between">
          <span class="text-lg font-medium tracking-wider">PRISMATIC</span>
          <div class="hidden sm:flex items-center gap-8 text-sm text-gray-400">
            <a href="#system" class="hover:text-white transition-colors">System</a>
            <a href="#modules" class="hover:text-white transition-colors">Modules</a>
            <a href="#architecture" class="hover:text-white transition-colors">Architecture</a>
            <a
              href="/hub/dd/decisions"
              class="border border-white px-4 py-1.5 text-white text-xs uppercase tracking-widest hover:bg-white hover:text-black transition-colors"
            >
              Enter System
            </a>
          </div>
        </div>
      </nav>

      <%!-- Hero --%>
      <section class="px-6 py-32 sm:py-40">
        <div class="max-w-6xl mx-auto">
          <div class="max-w-3xl">
            <h1 class="text-4xl sm:text-5xl lg:text-6xl font-bold leading-[1.1] tracking-tight">
              Decisions under uncertainty.<br />
              <span class="text-[#ff2d2d]">Without guessing.</span>
            </h1>
            <p class="mt-8 text-lg sm:text-xl text-gray-400 leading-relaxed max-w-2xl">
              Prismatic builds traceable, auditable decision systems
              for due diligence, risk intelligence, and investigation workflows.
            </p>
            <p class="mt-4 text-sm text-gray-600 italic font-serif">
              Powered by epistemic pressure.
            </p>
            <div class="mt-12 flex flex-col sm:flex-row gap-4">
              <a
                href="/hub/dd/decisions"
                class="inline-block bg-white text-black px-8 py-3 text-sm font-medium uppercase tracking-widest hover:bg-gray-200 transition-colors text-center"
              >
                Enter the System
              </a>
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
      <section id="system" class="px-6 py-24 border-t border-white/[0.08]">
        <div class="max-w-6xl mx-auto">
          <div class="max-w-xl mb-16">
            <span class="text-xs uppercase tracking-widest text-[#ff2d2d]">The System</span>
            <h2 class="mt-4 text-3xl font-bold">Decision infrastructure,<br />not another AI tool.</h2>
            <p class="mt-4 text-gray-400">
              Evidence in. Hypotheses compete. Scores computed deterministically.
              Recommendations traceable to source. Outcomes tracked. System calibrates.
            </p>
          </div>

          <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-px bg-white/[0.08]">
            <div class="bg-black p-8">
              <span class="text-xs uppercase tracking-widest text-gray-500">Input</span>
              <h3 class="mt-3 text-lg font-medium">Evidence Collection</h3>
              <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                127+ OSINT sources. Manual input. Document ingestion.
                Every item tracked with provenance and reliability score.
              </p>
            </div>
            <div class="bg-black p-8">
              <span class="text-xs uppercase tracking-widest text-gray-500">Analysis</span>
              <h3 class="mt-3 text-lg font-medium">Hypothesis Competition</h3>
              <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                Explicit competing hypotheses. Bayesian posterior updating.
                No hidden assumptions. Every hypothesis evaluated against evidence.
              </p>
            </div>
            <div class="bg-black p-8">
              <span class="text-xs uppercase tracking-widest text-gray-500">Output</span>
              <h3 class="mt-3 text-lg font-medium">Deterministic Scoring</h3>
              <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                4-dimension scorecard. Weighted contributions.
                Contradiction detection. Confidence derived from data, not vibes.
              </p>
            </div>
            <div class="bg-black p-8">
              <span class="text-xs uppercase tracking-widest text-gray-500">Feedback</span>
              <h3 class="mt-3 text-lg font-medium">Outcome Tracking</h3>
              <p class="mt-2 text-sm text-gray-500 leading-relaxed">
                Record actual outcomes. Compare against recommendations.
                Measure accuracy. System improves through calibration.
              </p>
            </div>
          </div>
        </div>
      </section>

      <%!-- Modules --%>
      <section id="modules" class="px-6 py-24 border-t border-white/[0.08]">
        <div class="max-w-6xl mx-auto">
          <div class="max-w-xl mb-16">
            <span class="text-xs uppercase tracking-widest text-[#ff2d2d]">Modules</span>
            <h2 class="mt-4 text-3xl font-bold">Four systems.<br />One decision authority.</h2>
          </div>

          <div class="space-y-px">
            <%!-- Module 1 --%>
            <div class="bg-[#111] p-8 sm:p-12 border-l-2 border-[#ff2d2d]">
              <div class="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-6">
                <div class="flex-1">
                  <span class="text-xs uppercase tracking-widest text-gray-500">01</span>
                  <h3 class="mt-2 text-xl font-bold">Due Diligence Engine</h3>
                  <p class="mt-3 text-gray-400 max-w-xl">
                    Investment and M&A due diligence with structured evidence,
                    competing hypotheses, and deterministic risk scoring.
                  </p>
                  <ul class="mt-4 space-y-2 text-sm text-gray-500">
                    <li class="flex items-start gap-2">
                      <span class="text-[#ff2d2d] mt-0.5">_</span>
                      Evidence collection from 127+ OSINT sources with provenance
                    </li>
                    <li class="flex items-start gap-2">
                      <span class="text-[#ff2d2d] mt-0.5">_</span>
                      Multi-dimension scoring: legal, financial, integrity, evidence completeness
                    </li>
                    <li class="flex items-start gap-2">
                      <span class="text-[#ff2d2d] mt-0.5">_</span>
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
            </div>

            <%!-- Module 2 --%>
            <div class="bg-[#111] p-8 sm:p-12 border-l-2 border-white/20">
              <div class="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-6">
                <div class="flex-1">
                  <span class="text-xs uppercase tracking-widest text-gray-500">02</span>
                  <h3 class="mt-2 text-xl font-bold">Risk Intelligence System</h3>
                  <p class="mt-3 text-gray-400 max-w-xl">
                    Continuous external risk monitoring with behavioral anomaly detection
                    and board-grade reporting.
                  </p>
                  <ul class="mt-4 space-y-2 text-sm text-gray-500">
                    <li class="flex items-start gap-2">
                      <span class="text-gray-600 mt-0.5">_</span> Structured scoring pipeline across 8 risk dimensions
                    </li>
                    <li class="flex items-start gap-2">
                      <span class="text-gray-600 mt-0.5">_</span> Statistical anomaly detection with drift monitoring
                    </li>
                    <li class="flex items-start gap-2">
                      <span class="text-gray-600 mt-0.5">_</span> NIS2, DORA, ZKB compliance mapping with evidence chains
                    </li>
                  </ul>
                </div>
                <div class="sm:text-right">
                  <span class="text-xs uppercase tracking-widest text-gray-600">Outcome</span>
                  <p class="mt-1 text-sm text-gray-300">
                    Quantified risk scores, continuously updated.<br /> Every score traceable to source evidence.<br />
                    60-80% faster than manual assessment.
                  </p>
                </div>
              </div>
            </div>

            <%!-- Module 3 --%>
            <div class="bg-[#111] p-8 sm:p-12 border-l-2 border-white/20">
              <div class="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-6">
                <div class="flex-1">
                  <span class="text-xs uppercase tracking-widest text-gray-500">03</span>
                  <h3 class="mt-2 text-xl font-bold">OSINT Investigation Platform</h3>
                  <p class="mt-3 text-gray-400 max-w-xl">
                    Multi-source intelligence gathering with entity resolution
                    and relationship graph analysis.
                  </p>
                  <ul class="mt-4 space-y-2 text-sm text-gray-500">
                    <li class="flex items-start gap-2">
                      <span class="text-gray-600 mt-0.5">_</span> 127+ self-registering OSINT adapters (Czech, EU, global)
                    </li>
                    <li class="flex items-start gap-2">
                      <span class="text-gray-600 mt-0.5">_</span> Entity resolution with graph-based relationship mapping
                    </li>
                    <li class="flex items-start gap-2">
                      <span class="text-gray-600 mt-0.5">_</span> Real-time investigation session orchestration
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
            </div>

            <%!-- Module 4 --%>
            <div class="bg-[#111] p-8 sm:p-12 border-l-2 border-white/20">
              <div class="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-6">
                <div class="flex-1">
                  <span class="text-xs uppercase tracking-widest text-gray-500">04</span>
                  <h3 class="mt-2 text-xl font-bold">Strategic Decision Layer</h3>
                  <p class="mt-3 text-gray-400 max-w-xl">
                    Epistemic decision infrastructure that separates evidence from opinion,
                    tracks outcomes, and calibrates over time.
                  </p>
                  <ul class="mt-4 space-y-2 text-sm text-gray-500">
                    <li class="flex items-start gap-2">
                      <span class="text-gray-600 mt-0.5">_</span> Explicit hypothesis competition with evidence linking
                    </li>
                    <li class="flex items-start gap-2">
                      <span class="text-gray-600 mt-0.5">_</span>
                      Confidence derived from evidence quantity, quality, consistency
                    </li>
                    <li class="flex items-start gap-2">
                      <span class="text-gray-600 mt-0.5">_</span>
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
            </div>
          </div>
        </div>
      </section>

      <%!-- Architecture --%>
      <section id="architecture" class="px-6 py-24 border-t border-white/[0.08]">
        <div class="max-w-6xl mx-auto">
          <div class="max-w-xl mb-16">
            <span class="text-xs uppercase tracking-widest text-[#ff2d2d]">Architecture</span>
            <h2 class="mt-4 text-3xl font-bold">Every node is a real component.</h2>
            <p class="mt-4 text-gray-400">
              Not a diagram of aspirations. A map of running infrastructure.
            </p>
          </div>

          <div class="bg-[#111] border border-white/[0.08] p-8 sm:p-12 font-mono text-sm overflow-x-auto">
            <pre class="text-gray-400 leading-relaxed">
    <span class="text-white">INPUT</span>              <span class="text-white">CONTEXT</span>           <span class="text-white">AGENTS</span>            <span class="text-white">ORCHESTRATION</span>
    +-----------+     +------------+    +-------------+   +---------------+
    | Case      |---->| Entity     |--->| OSINT       |-->| Session       |
    | Evidence  |     | Resolution |    | Adapters    |   | Coordinator   |
    | Target    |     | Graph      |    | (127+)      |   | Pipeline      |
    +-----------+     +------------+    +-------------+   +---------------+
                                                            |
                                                            v
    <span class="text-white">VALIDATION</span>         <span class="text-white">DECISION</span>          <span class="text-white">AUDIT</span>            <span class="text-[#ff2d2d]">CALIBRATION</span>
    +-----------+     +------------+    +-------------+   +---------------+
    | Epistemic |---->| Scoring    |--->| Evidence    |-->| Outcome       |
    | Confidence|     | Engine     |    | Chain       |   | Tracking      |
    | Nabla     |     | Hypothesis |    | Provenance  |   | Recalibration |
    +-----------+     +------------+    +-------------+   +---------------+</pre>
          </div>

          <div class="mt-8 grid grid-cols-2 sm:grid-cols-4 gap-px bg-white/[0.08]">
            <div class="bg-black p-6">
              <span class="font-mono text-xs text-[#ff2d2d]">INPUT</span>
              <p class="mt-2 text-xs text-gray-500">DecisionEngine.create_case/1<br />DecisionEngine.add_evidence/2</p>
            </div>
            <div class="bg-black p-6">
              <span class="font-mono text-xs text-[#ff2d2d]">AGENTS</span>
              <p class="mt-2 text-xs text-gray-500">PrismaticOsintSources<br />127+ self-registering adapters</p>
            </div>
            <div class="bg-black p-6">
              <span class="font-mono text-xs text-[#ff2d2d]">DECISION</span>
              <p class="mt-2 text-xs text-gray-500">ScoringEngine.compute/2<br />RecommendationEngine.generate/3</p>
            </div>
            <div class="bg-black p-6">
              <span class="font-mono text-xs text-[#ff2d2d]">CALIBRATION</span>
              <p class="mt-2 text-xs text-gray-500">OutcomeRecord<br />calibration_summary/0</p>
            </div>
          </div>
        </div>
      </section>

      <%!-- Numbers --%>
      <section class="px-6 py-24 border-t border-white/[0.08]">
        <div class="max-w-6xl mx-auto">
          <div class="grid grid-cols-2 sm:grid-cols-4 gap-px bg-white/[0.08]">
            <div class="bg-black p-8 text-center">
              <span class="text-3xl font-bold">127+</span>
              <p class="mt-2 text-xs text-gray-500 uppercase tracking-widest">Intelligence Sources</p>
            </div>
            <div class="bg-black p-8 text-center">
              <span class="text-3xl font-bold">4</span>
              <p class="mt-2 text-xs text-gray-500 uppercase tracking-widest">Scoring Dimensions</p>
            </div>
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

      <%!-- CTA --%>
      <section class="px-6 py-24 border-t border-white/[0.08]">
        <div class="max-w-6xl mx-auto text-center">
          <h2 class="text-3xl font-bold">Ready to stop guessing.</h2>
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
            <a
              href="/hub/dd/decisions"
              class="inline-block border border-white/30 px-8 py-3 text-sm font-medium uppercase tracking-widest text-gray-300 hover:border-white hover:text-white transition-colors"
            >
              Enter the System
            </a>
          </div>
        </div>
      </section>

      <%!-- Footer --%>
      <footer class="px-6 py-12 border-t border-white/[0.08]">
        <div class="max-w-6xl mx-auto flex flex-col sm:flex-row items-center justify-between gap-4">
          <div class="flex items-center gap-6">
            <span class="text-sm font-medium tracking-wider">PRISMATIC</span>
            <span class="text-xs text-gray-600">Decision Infrastructure under Uncertainty</span>
          </div>
          <div class="flex items-center gap-6 text-xs text-gray-600">
            <a href="https://github.com/korczis/prismatic-platform" class="hover:text-gray-400">GitHub</a>
            <a href="https://gitlab.com/korczis/prismatic-platform" class="hover:text-gray-400">GitLab</a>
            <a href="mailto:korczis@gmail.com" class="hover:text-gray-400">Contact</a>
            <span class="font-serif italic text-gray-700">SIG NIHL</span>
          </div>
        </div>
      </footer>
    </div>
    """
  end
end
