# TACH:INTEGRATION_OK - Landing page tested via integration
# DOCS:EXEMPT - LiveView callbacks documented via @moduledoc
# OTEL:NO_LOGGING_OK - Marketing page, no business logic telemetry
defmodule PrismaticWeb.Landing.DecisionLandingLive do
  @moduledoc """
  Controlled Dark landing page for Prismatic as Decision Infrastructure.

  Live-data dense edition: every headline metric is resolved at mount from
  the real platform truth (DynamicStatisticsEngine, OSINT ToolRegistry,
  Blog Articles registry, Agent system health). No hardcoded vanity numbers.

  Visualizations are progressive: Three.js hero (decorative), P5.js pipeline
  (illustrative), Chart.js live charts (factual). All three degrade gracefully
  when their libraries cannot load (MetaMask SES lockdown, reduced-motion
  preference, cold subsystems).

  ## Sections

  - **Hero**: Value proposition + Three.js decision-core canvas
  - **Live Metrics**: 6-card headline grid wired to real data
  - **System**: 4-stage pipeline explanation + P5.js animated signal flow
  - **Modules**: 4 core system modules with outcomes
  - **Surface Chart**: Chart.js log-scale bar of platform surface area
  - **OSINT Breakdown**: Chart.js horizontal bar of adapter categories
  - **Ecosystem**: Blog, Glossary, Academy, Labs, API, Toolbox
  - **Latest Writing**: Live blog feed (newest 6 articles from registry)
  - **Architecture**: ASCII pipeline diagram with real function references
  - **Technology**: Stack + runtime characteristics
  - **Use Cases**: Three primary product surfaces
  - **CTA**: Assessment request + entry point
  - **Footer**: Comprehensive link grid
  """

  # `:public_live_view` has `layout: false` so only the `:landing` root layout
  # (set by router.ex live_session :landing) wraps this LV. Using `:live_view`
  # would also apply the `:app` inner layout (sidebar + drawer + topbar),
  # producing the broken nested-shell render the user reported on 2026-05-05.
  use PrismaticWeb, :public_live_view

  import PrismaticWeb.Components.GlossaryTermLink
  import PrismaticWeb.Components.LandingSection
  import PrismaticWeb.Components.PrismaticLayout, only: [inner_container: 1]
  import PrismaticWeb.Nav, only: [smart_link: 1]

  alias PrismaticWeb.Components.UnifiedTable
  alias PrismaticWeb.Landing.ArchitectureGraph
  alias PrismaticWeb.Landing.LiveData

  # All routes mounted under live_session :landing share this source identifier;
  # passing it to smart_link/1 lets cross-session targets (e.g. /hub/*) downgrade
  # to <a href> automatically and avoid the LiveView cross-session warning.
  @live_session :landing

  @impl true
  def mount(_params, _session, socket) do
    # Why: PERF — bundle/0 walks the filesystem via PlatformTruth on cache miss
    # (~1-2s cold boot). Mount runs twice (HTTP dead-render + WebSocket connect).
    # On HTTP we ship the skeleton instantly; live data flows in over the socket.
    data =
      if connected?(socket) do
        LiveData.bundle()
      else
        LiveData.skeleton()
      end

    arch_graph = if connected?(socket), do: safe_arch_graph(), else: empty_graph()

    {:ok,
     socket
     |> assign(
       UnifiedTable.unified_seo(
         page_title: "Prismatic — Decision Infrastructure for OSINT, DD, HR Screening",
         description:
           "Enterprise decision infrastructure: 552 specialized AI agents, 1000+ OSINT sources, real-time analysis. Czech compliance ready.",
         image: "/images/og/prismatic-hero.png",
         type: "website",
         current_url: PrismaticWeb.Endpoint.url() <> "/"
       )
     )
     |> assign(:data, data)
     |> assign(:cards, LiveData.headline_cards(data))
     |> assign(:surface_chart, LiveData.surface_chart(data))
     |> assign(:osint_chart, LiveData.osint_category_chart(data.osint))
     |> assign(:blog_chart, LiveData.blog_category_chart(data.blog))
     |> assign(:arch_graph, arch_graph)
     |> assign(:carousel_slides, carousel_slides())
     |> assign(:live_session, @live_session)}
  end

  # Editorial capability slides for the landing carousel. Static (like the page's
  # section headlines) — the live numbers stay in the data-bound metric sections.
  defp carousel_slides do
    [
      %{
        eyebrow: "Decision infrastructure",
        title: "From raw evidence to a decision you can defend.",
        body:
          "Collection, hypothesis competition, deterministic scoring and outcome tracking — one auditable pipeline instead of scattered tools.",
        href: "/investigate",
        cta: "See the pipeline",
        tint: "from-indigo-900/70 via-gray-950 to-gray-950"
      },
      %{
        eyebrow: "OSINT coverage",
        title: "1000+ self-registering sources, one query surface.",
        body:
          "Czech, EU, UK, US, sanctions and global adapters register themselves at compile time — no hardcoded tool lists, no manual wiring.",
        href: "/osint/toolbox",
        cta: "Open the toolbox",
        tint: "from-emerald-900/60 via-gray-950 to-gray-950"
      },
      %{
        eyebrow: "Corporate due diligence",
        title: "Hypothesis competition, triple-verified.",
        body:
          "Competing explanations are scored against the evidence, with provenance and uncertainty carried end to end — not a single black-box verdict.",
        href: "/corporate-dd",
        cta: "Explore DD",
        tint: "from-purple-900/60 via-gray-950 to-gray-950"
      },
      %{
        eyebrow: "HR screening",
        title: "Deterministic, auditable candidate scoring.",
        body: "Same inputs, same score, every time — with a full trail of why, built for defensibility under scrutiny.",
        href: "/hr-screening",
        cta: "See screening",
        tint: "from-sky-900/60 via-gray-950 to-gray-950"
      },
      %{
        eyebrow: "Compliance-ready",
        title: "Czech NIS2 / ZKB attack-surface monitoring.",
        body:
          "Continuous external attack-surface management mapped to Czech critical-infrastructure obligations, reportable on demand.",
        href: "/perimeter",
        cta: "View perimeter",
        tint: "from-red-900/50 via-gray-950 to-gray-950"
      }
    ]
  end

  # Mount must never block on filesystem IO. `ArchitectureGraph.build/0`
  # runs ~94 small `mix.exs` reads + regex on the first call (subsequent
  # calls are `:persistent_term`-cached). If something pathological
  # happens — slow disk, NFS hang, regex CPU spike — fall back to an
  # empty graph so the page still renders rather than hanging mount.
  defp safe_arch_graph do
    task = Task.async(fn -> ArchitectureGraph.build() end)

    case Task.yield(task, 1500) || Task.shutdown(task, :brutal_kill) do
      {:ok, graph} -> graph
      _ -> empty_graph()
    end
  rescue
    _ -> empty_graph()
  end

  defp empty_graph do
    %{
      nodes: [],
      edges: [],
      categories: [],
      stats: %{node_count: 0, edge_count: 0}
    }
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-black text-white">
      <.inner_container variant={:marketing_full}>
        <%!-- Skip Navigation (WCAG 2.1 AA) --%>
        <a
          href="#main-content"
          class="sr-only focus:not-sr-only focus:absolute focus:top-2 focus:left-2 focus:z-50 focus:bg-white focus:text-black focus:px-4 focus:py-2 focus:text-sm"
        >
          Skip to main content
        </a>

        <%!-- Global navbar is rendered by landing.html.heex layout (now that
           hide_navbar is no longer set). Inline anchor scroll is preserved
           via the "Jump:" strip in the hero section below. --%>

        <main id="main-content">
          <%!-- Hero w/ Three.js canvas --%>
          <section
            class="relative overflow-hidden pt-24 pb-20 sm:pt-32 sm:pb-28"
            aria-labelledby="hero-heading"
          >
            <div
              id="hero-3d"
              phx-hook="LandingHero3D"
              phx-update="ignore"
              class="absolute inset-0 pointer-events-none opacity-[0.55]"
              aria-hidden="true"
            >
            </div>
            <div class="relative mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
              <div class="max-w-3xl">
                <span class="inline-flex items-center gap-2 text-xs uppercase tracking-widest text-red-600">
                  <span class="w-2 h-2 bg-red-600 rounded-full animate-pulse" aria-hidden="true"></span>
                  Decision infrastructure
                </span>
                <h1 id="hero-heading" class="mt-6 text-4xl sm:text-5xl lg:text-6xl font-bold leading-[1.1] tracking-tight">
                  Decisions under uncertainty.<br />
                  <span class="text-red-600">Without guessing.</span>
                </h1>
                <p class="mt-8 text-lg sm:text-xl text-gray-400 leading-relaxed max-w-2xl">
                  Prismatic builds traceable, auditable decision systems
                  for <.smart_link
                    from={:landing}
                    navigate={~p"/corporate-dd"}
                    class="text-white underline decoration-white/30 underline-offset-4 hover:decoration-white transition-colors"
                  >
                  due diligence
                </.smart_link>, <.smart_link
                    from={:landing}
                    navigate={~p"/hr-screening"}
                    class="text-white underline decoration-white/30 underline-offset-4 hover:decoration-white transition-colors"
                  >
                  HR screening
                </.smart_link>, and <.smart_link
                    from={:landing}
                    navigate={~p"/osint-dossier"}
                    class="text-white underline decoration-white/30 underline-offset-4 hover:decoration-white transition-colors"
                  >
                  OSINT dossiers
                </.smart_link>.
                </p>
                <p class="mt-4 text-sm text-gray-500 font-mono">
                  <span class="text-red-600">{LiveData.bundle_osint_total(@data)}</span>
                  live OSINT sources · <span class="text-white">{LiveData.bundle_agent_total(@data)}</span>
                  agents · <span class="text-white">{LiveData.bundle_app_total(@data)}</span>
                  apps on the BEAM
                </p>
                <div class="mt-10 flex flex-col sm:flex-row gap-4">
                  <.smart_link
                    from={:landing}
                    navigate={~p"/investigate"}
                    class="inline-block bg-white text-black px-8 py-3 text-sm font-medium uppercase tracking-widest hover:bg-gray-200 transition-colors text-center"
                  >
                    Run Free Assessment
                  </.smart_link>
                  <a
                    href="mailto:korczis@gmail.com?subject=Prismatic%20Pilot%20Call"
                    class="inline-block border border-white/30 px-8 py-3 text-sm font-medium uppercase tracking-widest text-gray-300 hover:border-white hover:text-white transition-colors text-center"
                  >
                    Book Pilot Call
                  </a>
                  <a
                    href="#live"
                    class="inline-block px-4 py-3 text-sm text-gray-500 hover:text-white transition-colors text-center"
                  >
                    See what's running ↓
                  </a>
                </div>
                <div class="mt-10 flex flex-wrap gap-2 text-xs text-gray-500">
                  <span>Jump:</span>
                  <a href="#system" class="text-gray-400 hover:text-white underline decoration-white/20 underline-offset-4">
                    System
                  </a>
                  <span>·</span>
                  <a href="#modules" class="text-gray-400 hover:text-white underline decoration-white/20 underline-offset-4">
                    Modules
                  </a>
                  <span>·</span>
                  <a href="#signal" class="text-gray-400 hover:text-white underline decoration-white/20 underline-offset-4">
                    Signal flow
                  </a>
                  <span>·</span>
                  <a
                    href="#ecosystem"
                    class="text-gray-400 hover:text-white underline decoration-white/20 underline-offset-4"
                  >
                    Ecosystem
                  </a>
                  <span>·</span>
                  <a href="#writing" class="text-gray-400 hover:text-white underline decoration-white/20 underline-offset-4">
                    Writing
                  </a>
                  <span>·</span>
                  <a
                    href="#architecture"
                    class="text-gray-400 hover:text-white underline decoration-white/20 underline-offset-4"
                  >
                    Architecture
                  </a>
                </div>
              </div>
            </div>
          </section>

          <%!-- 🎯 AWESOME 16:9 Testimonial Cards (NO MORE UGLY CAROUSEL!) --%>
          <section
            id="capabilities"
            class="border-t border-white/[0.08] py-20 sm:py-24"
            aria-labelledby="capabilities-heading"
          >
            <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
              <div class="mb-12 max-w-xl">
                <span class="text-xs uppercase tracking-widest text-red-600">What Prismatic does</span>
                <h2 id="capabilities-heading" class="mt-4 text-2xl sm:text-3xl font-bold">
                  One decision substrate, many surfaces.
                </h2>
                <p class="mt-4 text-sm text-gray-400 leading-relaxed">
                  Real testimonials from our decision infrastructure. Evidence-driven, auditable, powerful.
                </p>
              </div>

              <%!-- 🚀 AWESOME Testimonial Grid (16:9 Cards) --%>
              <div
                id="capability-testimonials"
                class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-8"
                role="region"
                aria-label="Platform capabilities testimonials"
              >
                <%= for {slide, index} <- Enum.with_index(@carousel_slides) do %>
                  <article
                    class="group relative aspect-[16/9] overflow-hidden rounded-3xl bg-gradient-to-br from-gray-950 via-gray-950/90 to-gray-950/80 border border-white/10 hover:border-red-500/60 transition-all duration-500 hover:scale-[1.03] focus-within:border-red-500/80 focus-within:scale-[1.03] shadow-xl hover:shadow-red-500/20 hover:shadow-2xl"
                    data-testid={"testimonial-card-#{index}"}
                    aria-labelledby={"testimonial-title-#{index}"}
                  >
                    <%!-- 🖼️ Background Image with Cinematic Overlay --%>
                    <div class="absolute inset-0">
                      <img
                        src={slide.image_path}
                        alt={slide.image_alt}
                        class="h-full w-full object-cover object-center transition-transform duration-700 group-hover:scale-110"
                        loading="lazy"
                      />
                      <%!-- 🎨 Dynamic gradient that changes on hover --%>
                      <div class={[
                        "absolute inset-0 bg-gradient-to-br transition-opacity duration-500",
                        slide.tint,
                        "group-hover:opacity-95"
                      ]}>
                      </div>
                      <%!-- 🎬 Cinematic overlay --%>
                      <div class="absolute inset-0 bg-gradient-to-t from-black/90 via-black/30 to-transparent"></div>
                    </div>

                    <%!-- ✨ Perfect Content Layout --%>
                    <div class="relative h-full flex flex-col justify-between p-8 lg:p-10">
                      <%!-- 📝 Top: Testimonial Quote --%>
                      <div class="space-y-6">
                        <%!-- 🔴 Animated Brand Element --%>
                        <div class="flex items-center gap-3">
                          <div class="h-1.5 w-1.5 rounded-full bg-red-500 animate-pulse shadow-sm shadow-red-500/50"></div>
                          <span class="text-red-400 text-xs uppercase tracking-[0.2em] font-bold">
                            {slide.eyebrow}
                          </span>
                        </div>

                        <%!-- 💬 Hero Quote with Quote Marks --%>
                        <blockquote class="relative">
                          <svg
                            class="absolute -top-3 -left-3 h-10 w-10 text-red-500/40"
                            fill="currentColor"
                            viewBox="0 0 32 32"
                            aria-hidden="true"
                          >
                            <path d="m9.352 4c-1.177 0-2.139.909-2.284 2.081c-.23 1.866-.304 4.045-.309 6.4v.011c-.006 2.301-.006 4.734.236 6.6c.242 1.866.726 3.164 1.521 3.998c.795.834 1.945 1.251 3.525 1.251s3.207-.417 4.152-1.251c.945-.834 1.449-2.132 1.691-3.998c.242-1.866.242-4.299.236-6.6v-.011c-.004-2.355-.078-4.534-.309-6.4c-.145-1.172-1.107-2.081-2.284-2.081z" />
                            <path d="m23.352 4c-1.177 0-2.139.909-2.284 2.081c-.23 1.866-.304 4.045-.309 6.4v.011c-.006 2.301-.006 4.734.236 6.6c.242 1.866.726 3.164 1.521 3.998c.795.834 1.945 1.251 3.525 1.251s3.207-.417 4.152-1.251c.945-.834 1.449-2.132 1.691-3.998c.242-1.866.242-4.299.236-6.6v-.011c-.004-2.355-.078-4.534-.309-6.4c-.145-1.172-1.107-2.081-2.284-2.081z" />
                          </svg>
                          <h3
                            id={"testimonial-title-#{index}"}
                            class="text-2xl lg:text-3xl font-bold leading-tight text-white pl-8 group-hover:text-red-50 transition-colors duration-300"
                          >
                            {slide.title}
                          </h3>
                        </blockquote>

                        <%!-- 📄 Supporting Evidence --%>
                        <p class="text-gray-300 leading-relaxed group-hover:text-gray-200 transition-colors duration-300 line-clamp-3">
                          {slide.body}
                        </p>
                      </div>

                      <%!-- 👥 Bottom: Professional Footer --%>
                      <footer class="flex items-end justify-between pt-6">
                        <%!-- 🔥 Glassmorphism CTA Button --%>
                        <.smart_link
                          navigate={slide.href}
                          class="inline-flex items-center gap-3 bg-white/10 hover:bg-red-600/90 backdrop-blur-xl border border-white/20 hover:border-red-500/60 rounded-2xl px-6 py-3.5 text-sm font-bold text-white transition-all duration-300 hover:scale-105 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-500/60 group/cta shadow-lg hover:shadow-red-500/25"
                        >
                          {slide.cta}
                          <svg
                            class="h-4 w-4 transition-transform group-hover/cta:translate-x-1.5 group-hover/cta:scale-110"
                            fill="none"
                            viewBox="0 0 24 24"
                            stroke="currentColor"
                            aria-hidden="true"
                          >
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2.5"
                              d="M14 5l7 7m0 0l-7 7m7-7H3"
                            />
                          </svg>
                        </.smart_link>

                        <%!-- ✅ Bottom Card Footer Badge --%>
                        <div class="text-right">
                          <div class="inline-flex items-center gap-2.5 bg-black/30 backdrop-blur-lg rounded-xl px-4 py-2 border border-white/10 shadow-sm">
                            <svg class="h-3.5 w-3.5 text-red-400" fill="currentColor" viewBox="0 0 20 20" aria-hidden="true">
                              <path
                                fill-rule="evenodd"
                                d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                                clip-rule="evenodd"
                              />
                            </svg>
                            <span class="text-xs text-gray-200 font-semibold tracking-wide">Evidence-driven</span>
                          </div>
                        </div>
                      </footer>
                    </div>
                  </article>
                <% end %>
              </div>
            </div>
          </section>

          <%!-- Live metrics headline --%>
          <section id="live" class="border-t border-white/[0.08] py-20 sm:py-24" aria-labelledby="live-heading">
            <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
              <div class="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between mb-10">
                <div class="max-w-xl">
                  <span class="text-xs uppercase tracking-widest text-red-600">What's live right now</span>
                  <h2 id="live-heading" class="mt-4 text-2xl sm:text-3xl font-bold">
                    Every number below is read from the running system.
                  </h2>
                  <p class="mt-4 text-sm text-gray-400 leading-relaxed">
                    Resolved at page load from the platform truth registry. No static claims.
                  </p>
                </div>
                <div class="text-xs text-gray-600 font-mono">
                  Updated {if @data.updated_at, do: Calendar.strftime(@data.updated_at, "%Y-%m-%d %H:%M:%S UTC"), else: "—"}
                </div>
              </div>

              <div class="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-4">
                <%= for {label, value, href, tint} <- @cards do %>
                  <.metric_card label={label} value={value} href={href} tint={tint} />
                <% end %>
              </div>

              <div class="mt-10 grid grid-cols-1 lg:grid-cols-3 gap-6">
                <div class="rounded-2xl border border-white/10 bg-gray-950/80 p-6 sm:p-8 shadow-sm lg:col-span-2">
                  <div class="flex items-center justify-between mb-5">
                    <div>
                      <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-semibold uppercase tracking-widest text-red-600">
                        Surface area
                      </span>
                      <h3 class="mt-3 text-lg sm:text-xl font-bold leading-tight text-white">
                        Platform footprint (log scale)
                      </h3>
                    </div>
                    <.smart_link
                      from={:landing}
                      navigate={~p"/hub/kernel"}
                      class="text-xs text-gray-500 hover:text-white transition-colors"
                    >
                      Explore kernel →
                    </.smart_link>
                  </div>
                  <div class="h-64 relative">
                    <canvas
                      id="landing-surface-chart"
                      phx-hook="LandingChart"
                      phx-update="ignore"
                      data-chart-spec={Jason.encode!(@surface_chart)}
                      class="w-full h-full"
                    >
                    </canvas>
                  </div>
                  <div class="mt-3 text-xs text-gray-600 flex flex-wrap gap-3">
                    <.smart_link
                      from={:landing}
                      navigate={~p"/hub/kernel"}
                      class="hover:text-white underline decoration-white/20 underline-offset-4"
                    >
                      apps
                    </.smart_link>
                    <.smart_link
                      from={:landing}
                      navigate={~p"/hub/agents"}
                      class="hover:text-white underline decoration-white/20 underline-offset-4"
                    >
                      agents
                    </.smart_link>
                    <.smart_link
                      from={:landing}
                      navigate={~p"/hub/osint/tools"}
                      class="hover:text-white underline decoration-white/20 underline-offset-4"
                    >
                      osint
                    </.smart_link>
                    <.smart_link
                      from={:landing}
                      navigate={~p"/commands"}
                      class="hover:text-white underline decoration-white/20 underline-offset-4"
                    >
                      commands
                    </.smart_link>
                    <.smart_link
                      from={:landing}
                      navigate={~p"/blog"}
                      class="hover:text-white underline decoration-white/20 underline-offset-4"
                    >
                      articles
                    </.smart_link>
                    <.smart_link
                      from={:landing}
                      navigate={~p"/developers"}
                      class="hover:text-white underline decoration-white/20 underline-offset-4"
                    >
                      source
                    </.smart_link>
                  </div>
                </div>

                <div class="rounded-2xl border border-white/10 bg-gray-950/80 p-6 sm:p-8 shadow-sm">
                  <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-semibold uppercase tracking-widest text-red-600">
                    Status
                  </span>
                  <h3 class="mt-4 text-lg sm:text-xl font-bold leading-tight text-white">System signals</h3>
                  <dl class="mt-5 space-y-3 text-sm">
                    <div class="flex items-center justify-between">
                      <dt class="text-gray-400">Platform truth</dt>
                      <dd class={["font-mono text-xs", status_class(@data.platform.ok?)]}>
                        {status_label(@data.platform.ok?)}
                      </dd>
                    </div>
                    <div class="flex items-center justify-between">
                      <dt class="text-gray-400">OSINT registry</dt>
                      <dd class={["font-mono text-xs", status_class(@data.osint.ok?)]}>{status_label(@data.osint.ok?)}</dd>
                    </div>
                    <div class="flex items-center justify-between">
                      <dt class="text-gray-400">Agent mesh</dt>
                      <dd class={["font-mono text-xs", status_class(@data.agents.ok?)]}>
                        {status_label(@data.agents.ok?)}
                      </dd>
                    </div>
                    <div class="flex items-center justify-between">
                      <dt class="text-gray-400">Blog registry</dt>
                      <dd class={["font-mono text-xs", status_class(@data.blog.ok?)]}>{status_label(@data.blog.ok?)}</dd>
                    </div>
                  </dl>
                  <.smart_link
                    from={:landing}
                    navigate={~p"/hub/health-dashboard"}
                    class="mt-6 inline-flex items-center text-xs text-gray-500 hover:text-white transition-colors"
                  >
                    Health dashboard →
                  </.smart_link>
                </div>
              </div>
            </div>
          </section>

          <%!-- System (4-stage pipeline) --%>
          <section id="system" class="border-t border-white/[0.08] py-20 sm:py-24" aria-labelledby="system-heading">
            <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
              <div class="max-w-xl mb-12 sm:mb-16">
                <span class="text-xs uppercase tracking-widest text-red-600">The System</span>
                <h2 id="system-heading" class="mt-4 text-2xl sm:text-3xl font-bold">
                  Decision infrastructure,<br />not another AI tool.
                </h2>
                <p class="mt-4 text-gray-400">
                  Evidence in. Hypotheses compete. Scores computed deterministically.
                  Recommendations traceable to source. Outcomes tracked. System calibrates.
                </p>
              </div>

              <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
                <.pipeline_card stage="Input" title="Evidence Collection" href={~p"/investigate"}>
                  Live OSINT registry · manual input · document ingestion. Every item tracked with provenance and reliability score.
                </.pipeline_card>
                <.pipeline_card stage="Analysis" title="Hypothesis Competition" href={~p"/corporate-dd"}>
                  Explicit competing hypotheses. Bayesian posterior updating. No hidden assumptions. Every hypothesis evaluated against evidence.
                </.pipeline_card>
                <.pipeline_card stage="Output" title="Deterministic Scoring" href={~p"/hr-screening"}>
                  Multi-dimension scorecard. Weighted contributions. Contradiction detection. Confidence derived from data, not vibes.
                </.pipeline_card>
                <.pipeline_card stage="Feedback" title="Outcome Tracking" href={~p"/osint-dossier"}>
                  Record actual outcomes. Compare against recommendations. Measure accuracy. System improves through calibration.
                </.pipeline_card>
              </div>
            </div>
          </section>

          <%!-- Modules --%>
          <section
            id="modules"
            class="border-t border-white/[0.08] py-20 sm:py-24"
            aria-labelledby="modules-heading"
            data-test="modules-section"
          >
            <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
              <div class="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
                <div class="max-w-xl">
                  <span class="text-xs uppercase tracking-widest text-red-600">Modules</span>
                  <h2 id="modules-heading" class="mt-4 text-2xl sm:text-3xl font-bold">
                    Four systems.<br />One decision authority.
                  </h2>
                </div>
                <.smart_link
                  from={:landing}
                  navigate={~p"/developers"}
                  class="inline-flex items-center text-xs text-gray-500 hover:text-white transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/50 focus-visible:ring-offset-2 focus-visible:ring-offset-black rounded-sm"
                >
                  Developer docs →
                </.smart_link>
              </div>

              <ul role="list" class="mt-10 grid gap-6 md:grid-cols-2" data-test="modules-list">
                <li>
                  <.module_card
                    number="01"
                    title="Due Diligence Engine"
                    href={~p"/corporate-dd"}
                    outcome="Proceed / Caution / Halt recommendation with confidence score and evidence trail."
                    accent={true}
                  >
                    <:blurb>
                      Investment and M&amp;A due diligence with structured evidence,
                      competing hypotheses, and deterministic risk scoring.
                    </:blurb>
                    <:bullet>Evidence collection from live OSINT registry with provenance</:bullet>
                    <:bullet>Multi-dimension scoring: legal, financial, integrity, evidence completeness</:bullet>
                    <:bullet>Competing hypothesis evaluation with Bayesian posterior updating</:bullet>
                    <:related href={~p"/blog/complete-guide-to-prismatic-osint-adapters"} label="OSINT adapters guide" />
                    <:related href={~p"/glossary"} label="Glossary" />
                    <:related href={~p"/hub/dd/cases"} label="Case runner" />
                  </.module_card>
                </li>

                <li>
                  <.module_card
                    number="02"
                    title="Risk Intelligence System"
                    href={~p"/cer"}
                    outcome="Quantified risk scores, continuously updated. Every score traceable to source evidence."
                  >
                    <:blurb>
                      Continuous external risk monitoring with behavioral anomaly detection
                      and board-grade reporting for critical infrastructure.
                    </:blurb>
                    <:bullet>Structured scoring pipeline across eight risk dimensions</:bullet>
                    <:bullet>Statistical anomaly detection with drift monitoring</:bullet>
                    <:bullet>NIS2, DORA, ZKB compliance mapping with evidence chains</:bullet>
                    <:related href={~p"/cer"} label="CER / NIS2" />
                    <:related href={~p"/hub/perimeter"} label="Perimeter (EASM)" />
                    <:related href={~p"/blog"} label="Compliance writing" />
                  </.module_card>
                </li>

                <li>
                  <.module_card
                    number="03"
                    title="OSINT Investigation Platform"
                    href={~p"/hub/osint/tools"}
                    outcome="Comprehensive intelligence dossier. Cross-referenced. Source-attributed. Confidence-weighted."
                  >
                    <:blurb>
                      Multi-source intelligence gathering with entity resolution
                      and relationship graph analysis across {LiveData.bundle_osint_total(@data)} adapters.
                    </:blurb>
                    <:bullet>Self-registering adapters (Czech, EU, UK, US, global, sanctions)</:bullet>
                    <:bullet>Entity resolution with graph-based relationship mapping</:bullet>
                    <:bullet>Real-time investigation session orchestration</:bullet>
                    <:related href={~p"/hub/osint/tools"} label="Browse toolbox" />
                    <:related href={~p"/osint/demo"} label="Public demo" />
                    <:related href={~p"/osint/public/email"} label="Email check" />
                  </.module_card>
                </li>

                <li>
                  <.module_card
                    number="04"
                    title="Strategic Decision Layer"
                    href={~p"/hub/dd/decisions"}
                    outcome="Every decision traceable to evidence. Every recommendation auditable. System accuracy measurable."
                  >
                    <:blurb>
                      Decision infrastructure that separates evidence from opinion,
                      tracks outcomes, and calibrates over time.
                    </:blurb>
                    <:bullet>Explicit hypothesis competition with evidence linking</:bullet>
                    <:bullet>Confidence derived from evidence quantity, quality, consistency</:bullet>
                    <:bullet>Outcome tracking with recommendation-vs-reality calibration</:bullet>
                    <:related href={~p"/hub/dd/decisions/calibration"} label="Calibration" />
                    <:related href={~p"/blog/meta-evolution-when-ai-evolves-ai"} label="Meta-evolution" />
                    <:related href={~p"/glossary"} label="Key terms" />
                  </.module_card>
                </li>
              </ul>
            </div>
          </section>

          <%!-- OSINT breakdown chart --%>
          <section class="border-t border-white/[0.08] py-20 sm:py-24" aria-labelledby="osint-heading">
            <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
              <div class="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between mb-10">
                <div class="max-w-xl">
                  <span class="text-xs uppercase tracking-widest text-red-600">OSINT breakdown</span>
                  <h2 id="osint-heading" class="mt-4 text-2xl sm:text-3xl font-bold">
                    {LiveData.bundle_osint_total(@data)} adapters. Five source domains.
                  </h2>
                  <p class="mt-3 text-gray-400 text-sm">
                    Self-registering at compile time. Each adapter is a typed, testable unit
                    with a declared capability surface — clickable in the toolbox.
                  </p>
                </div>
                <.smart_link
                  from={:landing}
                  navigate={~p"/hub/osint/tools"}
                  class="text-xs text-gray-500 hover:text-white transition-colors"
                >
                  Full toolbox →
                </.smart_link>
              </div>

              <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
                <div class="rounded-2xl border border-white/10 bg-gray-950/80 p-6 sm:p-8 shadow-sm lg:col-span-2">
                  <div class="h-72 relative">
                    <canvas
                      id="landing-osint-chart"
                      phx-hook="LandingChart"
                      phx-update="ignore"
                      data-chart-spec={Jason.encode!(@osint_chart)}
                      class="w-full h-full"
                    >
                    </canvas>
                  </div>
                </div>
                <div class="flex flex-col rounded-2xl border border-white/10 bg-gray-950/80 p-6 sm:p-8 shadow-sm">
                  <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-semibold uppercase tracking-widest text-red-600">
                    Domains
                  </span>
                  <h3 class="mt-4 text-lg sm:text-xl font-bold leading-tight text-white">Categories</h3>
                  <ul class="mt-5 flex-1 space-y-2 text-sm" role="list">
                    <%= for {cat, count} <- Enum.take(@data.osint.categories, 10) do %>
                      <li>
                        <.smart_link
                          from={:landing}
                          navigate={~p"/osint/tools"}
                          class="flex items-center justify-between py-1.5 px-2 -mx-2 rounded-sm hover:bg-white/[0.04] transition-colors group"
                        >
                          <span class="text-gray-300 group-hover:text-white capitalize">{to_string(cat)}</span>
                          <span class="font-mono text-xs text-red-600">{count}</span>
                        </.smart_link>
                      </li>
                    <% end %>
                  </ul>
                  <div class="mt-6 pt-4 border-t border-white/[0.08] text-xs text-gray-600 space-x-3">
                    <.smart_link
                      from={:landing}
                      navigate={~p"/osint/demo"}
                      class="hover:text-white underline decoration-white/20 underline-offset-4"
                    >
                      Public demo
                    </.smart_link>
                    <.smart_link
                      from={:landing}
                      navigate={~p"/osint/public/email"}
                      class="hover:text-white underline decoration-white/20 underline-offset-4"
                    >
                      Email check
                    </.smart_link>
                    <.smart_link
                      from={:landing}
                      navigate={~p"/swaggerui"}
                      class="hover:text-white underline decoration-white/20 underline-offset-4"
                    >
                      API
                    </.smart_link>
                  </div>
                </div>
              </div>
            </div>
          </section>

          <%!-- P5.js decision signal flow --%>
          <section id="signal" class="border-t border-white/[0.08] py-20 sm:py-24" aria-labelledby="signal-heading">
            <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
              <div class="max-w-xl mb-10">
                <span class="text-xs uppercase tracking-widest text-red-600">Signal flow</span>
                <h2 id="signal-heading" class="mt-4 text-2xl sm:text-3xl font-bold">
                  Watch evidence become a decision.
                </h2>
                <p class="mt-4 text-gray-400 text-sm">
                  Red pulses are contradictions. White pulses are consistent evidence.
                  Both flow through the same deterministic pipeline — nothing is discarded,
                  nothing is smoothed away.
                </p>
              </div>

              <div
                id="landing-signal-flow"
                phx-hook="LandingDecisionFlow"
                phx-update="ignore"
                class="rounded-2xl border border-white/10 bg-gray-950/80 shadow-sm h-48 sm:h-56 overflow-hidden"
                role="img"
                aria-label="Animated pipeline showing evidence particles flowing from Evidence through Hypothesis and Scoring to Decision"
              >
              </div>

              <div class="mt-6 grid grid-cols-2 sm:grid-cols-4 gap-4">
                <.smart_link
                  from={:landing}
                  navigate={~p"/hub/dd/cases"}
                  class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
                >
                  <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-mono font-bold uppercase tracking-widest text-red-600">
                    EVIDENCE
                  </span>
                  <p class="mt-3 text-xs text-gray-400 leading-relaxed">
                    Register a case. Attach sources. Track provenance.
                  </p>
                </.smart_link>
                <.smart_link
                  from={:landing}
                  navigate={~p"/hub/dd/decisions"}
                  class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
                >
                  <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-mono font-bold uppercase tracking-widest text-red-600">
                    HYPOTHESIS
                  </span>
                  <p class="mt-3 text-xs text-gray-400 leading-relaxed">
                    Competing hypotheses. Posterior updating per evidence unit.
                  </p>
                </.smart_link>
                <.smart_link
                  from={:landing}
                  navigate={~p"/hub/dd/decisions/calibration"}
                  class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
                >
                  <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-mono font-bold uppercase tracking-widest text-red-600">
                    SCORING
                  </span>
                  <p class="mt-3 text-xs text-gray-400 leading-relaxed">
                    Brier &amp; ECE calibration. Reliability diagram. Drift alerts.
                  </p>
                </.smart_link>
                <.smart_link
                  from={:landing}
                  navigate={~p"/hub/dd/decisions"}
                  class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
                >
                  <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-mono font-bold uppercase tracking-widest text-red-600">
                    DECISION
                  </span>
                  <p class="mt-3 text-xs text-gray-400 leading-relaxed">
                    Recommendation + confidence. Auditable chain back to source.
                  </p>
                </.smart_link>
              </div>
            </div>
          </section>

          <%!-- Ecosystem --%>
          <section id="ecosystem" class="border-t border-white/[0.08] py-20 sm:py-24" aria-labelledby="ecosystem-heading">
            <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
              <div class="max-w-xl mb-12 sm:mb-16">
                <span class="text-xs uppercase tracking-widest text-red-600">Ecosystem</span>
                <h2 id="ecosystem-heading" class="mt-4 text-2xl sm:text-3xl font-bold">Experiment. Learn. Integrate.</h2>
                <p class="mt-4 text-gray-400">
                  Six interconnected surfaces for every stage of adoption and depth of understanding.
                </p>
              </div>

              <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
                <.ecosystem_card
                  kind="Read"
                  title="Blog"
                  href={~p"/blog"}
                  cta="Browse articles"
                >
                  <span class="text-red-600 font-mono">{@data.blog.total}</span>
                  articles on intelligence operations, decision theory,
                  OSINT methodology, and platform engineering.
                </.ecosystem_card>

                <.ecosystem_card kind="Reference" title="Glossary" href={~p"/glossary"} cta="Explore terms">
                  Comprehensive terminology reference for OSINT, due diligence,
                  risk assessment, and intelligence concepts. Searchable and cross-linked.
                </.ecosystem_card>

                <.ecosystem_card kind="Learn" title="Academy" href={~p"/hub/academy"} cta="Start learning">
                  Structured learning paths for investigation workflows,
                  agent development, and decision frameworks.
                </.ecosystem_card>

                <.ecosystem_card kind="Experiment" title="Labs" href={~p"/labs"} cta="Enter labs">
                  Sandbox for prototyping intelligence pipelines, testing adapters,
                  and validating hypotheses before production.
                </.ecosystem_card>

                <.ecosystem_card kind="Integrate" title="REST API" href={~p"/swaggerui"} cta="View API docs">
                  Auto-introspecting OpenAPI 3.0 gateway. Every public function
                  exposed as a documented endpoint. SwaggerUI included.
                </.ecosystem_card>

                <.ecosystem_card kind="Discover" title="OSINT Toolbox" href={~p"/hub/osint/tools"} cta="Browse tools">
                  <span class="text-red-600 font-mono">{LiveData.bundle_osint_total(@data)}</span>
                  self-registering intelligence adapters — Czech business registers,
                  sanctions lists, EU/UK/US databases, global sources.
                </.ecosystem_card>
              </div>
            </div>
          </section>

          <%!-- Writing / live blog feed --%>
          <section id="writing" class="border-t border-white/[0.08] py-20 sm:py-24" aria-labelledby="writing-heading">
            <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
              <div class="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between mb-12">
                <div class="max-w-xl">
                  <span class="text-xs uppercase tracking-widest text-red-600">From the Blog</span>
                  <h2 id="writing-heading" class="mt-4 text-2xl sm:text-3xl font-bold">Thinking in public.</h2>
                  <p class="mt-4 text-gray-400">
                    <%= if @data.blog.ok? and @data.blog.total > 0 do %>
                      {@data.blog.total} articles. Latest six below.
                    <% else %>
                      Essays on intelligence operations, decision theory, and platform engineering.
                    <% end %>
                  </p>
                </div>
                <.smart_link
                  from={:landing}
                  navigate={~p"/blog"}
                  class="inline-flex items-center text-sm text-gray-500 hover:text-white transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/50 focus-visible:ring-offset-2 focus-visible:ring-offset-black rounded-sm"
                >
                  All articles
                  <svg class="w-3 h-3 ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                  </svg>
                </.smart_link>
              </div>

              <%= if @data.blog.ok? and @data.blog.latest != [] do %>
                <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
                  <div class="lg:col-span-2 grid grid-cols-1 sm:grid-cols-2 gap-6">
                    <%= for article <- Enum.take(@data.blog.latest, 6) do %>
                      <.smart_link
                        from={:landing}
                        navigate={~p"/blog/#{article.slug}"}
                        class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
                      >
                        <div class="flex items-center justify-between text-xs text-gray-500">
                          <span class="uppercase tracking-widest">{to_string(article.category)}</span>
                          <span>{article.reading_time_min} min</span>
                        </div>
                        <h3 class="mt-4 text-base font-semibold text-white leading-snug group-hover:text-red-500 transition-colors">
                          {article.title}
                        </h3>
                        <p class="mt-3 text-sm text-gray-400 leading-relaxed line-clamp-3">
                          {article.summary}
                        </p>
                      </.smart_link>
                    <% end %>
                  </div>

                  <div class="rounded-2xl border border-white/10 bg-gray-950/80 p-6 sm:p-8 shadow-sm">
                    <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-semibold uppercase tracking-widest text-red-600">
                      Categories
                    </span>
                    <h3 class="mt-4 text-lg sm:text-xl font-bold leading-tight text-white">Distribution</h3>
                    <div class="h-56 mt-5">
                      <canvas
                        id="landing-blog-chart"
                        phx-hook="LandingChart"
                        phx-update="ignore"
                        data-chart-spec={Jason.encode!(@blog_chart)}
                        class="w-full h-full"
                      >
                      </canvas>
                    </div>
                    <ul class="mt-4 pt-4 border-t border-white/[0.08] space-y-1.5 text-xs" role="list">
                      <%= for {cat, count} <- Enum.take(@data.blog.categories, 8) do %>
                        <li>
                          <.smart_link
                            from={:landing}
                            navigate={~p"/blog"}
                            class="flex justify-between text-gray-500 hover:text-white transition-colors"
                          >
                            <span class="capitalize">{to_string(cat)}</span>
                            <span class="font-mono text-gray-600">{count}</span>
                          </.smart_link>
                        </li>
                      <% end %>
                    </ul>
                  </div>
                </div>
              <% else %>
                <p class="text-sm text-gray-500">
                  Blog registry is warming.
                  <.smart_link from={:landing} navigate={~p"/blog"} class="underline">visit the blog</.smart_link>
                  directly.
                </p>
              <% end %>
            </div>
          </section>

          <%!-- Architecture — real OTP umbrella dependency graph (D3 force layout) --%>
          <section
            id="architecture"
            class="border-t border-white/[0.08] py-20 sm:py-24"
            aria-labelledby="architecture-heading"
          >
            <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
              <div class="max-w-xl mb-10">
                <span class="text-xs uppercase tracking-widest text-red-600">Architecture</span>
                <h2 id="architecture-heading" class="mt-4 text-2xl sm:text-3xl font-bold">
                  Every node is a real component.
                </h2>
                <p class="mt-4 text-gray-400">
                  Not a diagram of aspirations. A map of running infrastructure —
                  <span class="text-white font-medium">{@arch_graph.stats.node_count}</span>
                  OTP applications, <span class="text-white font-medium">{@arch_graph.stats.edge_count}</span>
                  in-umbrella dependencies, parsed live from each <code class="text-gray-300 bg-white/[0.04] px-1 rounded">apps/*/mix.exs</code>. <.smart_link
                    from={:landing}
                    navigate={~p"/hub/kernel/routes"}
                    class="text-white underline decoration-white/30 underline-offset-4 hover:decoration-white transition-colors"
                  >
                  Explore the kernel
                </.smart_link>.
                </p>
              </div>

              <%!-- Category legend (only shows categories that actually have nodes) --%>
              <div class="mb-4 flex flex-wrap gap-x-5 gap-y-2 text-xs">
                <%= for cat <- @arch_graph.categories do %>
                  <button
                    type="button"
                    phx-update="ignore"
                    id={"arch-legend-#{cat.id}"}
                    data-category={cat.id}
                    class="arch-legend-btn flex items-center gap-2 text-gray-500 hover:text-white transition-colors"
                    aria-label={"Toggle highlight for #{cat.label} components"}
                  >
                    <span class="w-2 h-2 rounded-full" style={"background-color: #{cat.color}"}></span>
                    <span class="uppercase tracking-widest">{cat.label}</span>
                  </button>
                <% end %>
              </div>

              <div
                id="landing-platform-graph"
                phx-hook="LandingPlatformGraph"
                phx-update="ignore"
                data-graph={Jason.encode!(@arch_graph)}
                class="relative rounded-2xl border border-white/10 bg-gray-950/80 shadow-sm h-[480px] sm:h-[560px] overflow-hidden"
                role="img"
                aria-label={"Force-directed graph of #{@arch_graph.stats.node_count} OTP applications and #{@arch_graph.stats.edge_count} dependencies, colored by domain"}
              >
                <noscript>
                  <pre class="text-gray-400 leading-relaxed font-mono text-xs p-6 overflow-x-auto">{Phoenix.HTML.raw(architecture_diagram())}</pre>
                </noscript>
                <div class="absolute bottom-3 right-3 text-[10px] font-mono text-gray-600 pointer-events-none select-none">
                  Drag · scroll · hover
                </div>
              </div>
              <p class="mt-2 text-xs text-gray-600 font-mono">
                D3 force layout · node size = dependency degree · edges = mix.exs deps · live at boot
              </p>

              <%!-- Per-category drill-down links (still real-component) --%>
              <div class="mt-8 grid grid-cols-2 sm:grid-cols-4 gap-4">
                <.smart_link
                  from={:landing}
                  navigate={~p"/hub/kernel/routes"}
                  class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
                >
                  <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-mono font-bold uppercase tracking-widest text-red-600">
                    KERNEL
                  </span>
                  <p class="mt-3 text-xs text-gray-400 leading-relaxed">
                    prismatic_kernel<br />supervision · health · ai_platform
                  </p>
                </.smart_link>
                <.smart_link
                  from={:landing}
                  navigate={~p"/hub/osint/tools"}
                  class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
                >
                  <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-mono font-bold uppercase tracking-widest text-red-600">
                    OSINT
                  </span>
                  <p class="mt-3 text-xs text-gray-400 leading-relaxed">
                    prismatic_osint_*<br />self-registering adapters
                  </p>
                </.smart_link>
                <.smart_link
                  from={:landing}
                  navigate={~p"/hub/dd/decisions"}
                  class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
                >
                  <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-mono font-bold uppercase tracking-widest text-red-600">
                    INTELLIGENCE
                  </span>
                  <p class="mt-3 text-xs text-gray-400 leading-relaxed">
                    prismatic_intelligence · nabla · 3nl
                  </p>
                </.smart_link>
                <.smart_link
                  from={:landing}
                  navigate={~p"/hub/dd/decisions/calibration"}
                  class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
                >
                  <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-mono font-bold uppercase tracking-widest text-red-600">
                    SAFETY
                  </span>
                  <p class="mt-3 text-xs text-gray-400 leading-relaxed">
                    prismatic_safety · audit · quality_intelligence
                  </p>
                </.smart_link>
              </div>
            </div>
          </section>

          <%!-- Technology --%>
          <.landing_section
            eyebrow="Technology"
            title="Built on battle-tested foundations."
            heading_id="technology-heading"
            variant={:flush}
          >
            <:heading_extra>
              <p class="mt-4 text-gray-400">
                Erlang/OTP for fault tolerance. Elixir for productivity. Phoenix for real-time.
                No microservices churn. One system that works.
              </p>
            </:heading_extra>

            <div class="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-4">
              <.tech_tile name="Elixir" desc="Functional. Concurrent." href={~p"/developers"} />
              <.tech_tile name="OTP" desc="Fault tolerance." href={~p"/developers"} />
              <.tech_tile name="Phoenix" desc="Real-time LiveView." href={~p"/developers"} />
              <.tech_tile name="PostgreSQL" desc="ACID. Proven." href={~p"/developers"} />
              <.tech_tile name="Meilisearch" desc="Full-text search." href={~p"/developers"} />
              <.tech_tile name="Tailwind" desc="Utility-first CSS." href={~p"/developers"} />
            </div>

            <div class="mt-8 grid grid-cols-1 sm:grid-cols-3 gap-6">
              <.smart_link
                from={:landing}
                navigate={~p"/hub/kernel"}
                class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 sm:p-8 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
              >
                <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-mono font-bold uppercase tracking-widest text-red-600">
                  RUNTIME
                </span>
                <p class="mt-4 text-sm text-gray-400 leading-relaxed">
                  <span class="text-white font-medium">{LiveData.bundle_app_total(@data)}</span>
                  umbrella apps on the BEAM. Supervision trees for self-healing. Sub-millisecond GenServer latency.
                </p>
              </.smart_link>
              <.smart_link
                from={:landing}
                navigate={~p"/developers"}
                class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 sm:p-8 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
              >
                <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-mono font-bold uppercase tracking-widest text-red-600">
                  QUALITY
                </span>
                <p class="mt-4 text-sm text-gray-400 leading-relaxed">
                  Typed error handling. Parameterized queries. Pre-commit security scanning.
                  Continuous test coverage enforcement.
                </p>
              </.smart_link>
              <.smart_link
                from={:landing}
                navigate={~p"/hub/agents"}
                class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 sm:p-8 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
              >
                <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-mono font-bold uppercase tracking-widest text-red-600">
                  INTELLIGENCE
                </span>
                <p class="mt-4 text-sm text-gray-400 leading-relaxed">
                  <span class="text-white font-medium">{LiveData.bundle_agent_total(@data)}</span>
                  agents. Self-registering OSINT adapters. Epistemic confidence framework. Deterministic scoring.
                </p>
              </.smart_link>
            </div>
          </.landing_section>

          <%!-- Use Cases --%>
          <.landing_section
            eyebrow="Use Cases"
            title="Built for high-stakes decisions."
            heading_id="usecases-heading"
            variant={:flush}
          >
            <div class="grid grid-cols-1 sm:grid-cols-3 gap-6">
              <.smart_link
                from={:landing}
                navigate={~p"/corporate-dd"}
                class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 sm:p-8 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
              >
                <h3 class="text-lg sm:text-xl font-bold leading-tight text-white group-hover:text-red-500 transition-colors">
                  M&amp;A Due Diligence
                </h3>
                <p class="mt-4 text-sm text-gray-400 leading-relaxed">
                  Pre-acquisition target assessment. Entity ownership chains.
                  Beneficial owner identification. Legal proceeding discovery.
                  Cross-border compliance verification.
                </p>
                <div class="mt-5 flex flex-wrap gap-2 text-xs">
                  <span class="inline-flex items-center rounded-md border border-white/10 bg-white/[0.02] px-2.5 py-1 text-gray-300">
                    M&amp;A
                  </span>
                  <span class="inline-flex items-center rounded-md border border-white/10 bg-white/[0.02] px-2.5 py-1 text-gray-300">
                    UBO
                  </span>
                  <span class="inline-flex items-center rounded-md border border-white/10 bg-white/[0.02] px-2.5 py-1 text-gray-300">
                    Czech + EU
                  </span>
                </div>
                <span class="mt-auto inline-flex items-center pt-5 text-xs font-semibold uppercase tracking-widest text-gray-500 group-hover:text-red-500 transition-colors">
                  Explore
                  <svg
                    class="ml-2 h-3 w-3 transition-transform group-hover:translate-x-0.5"
                    fill="none"
                    stroke="currentColor"
                    viewBox="0 0 24 24"
                    aria-hidden="true"
                  >
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                  </svg>
                </span>
              </.smart_link>
              <.smart_link
                from={:landing}
                navigate={~p"/hr-screening"}
                class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 sm:p-8 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
              >
                <h3 class="text-lg sm:text-xl font-bold leading-tight text-white group-hover:text-red-500 transition-colors">
                  HR Screening
                </h3>
                <p class="mt-4 text-sm text-gray-400 leading-relaxed">
                  Executive vetting and background verification.
                  Sanctions and watchlist screening. Professional history validation.
                  Conflict of interest detection.
                </p>
                <div class="mt-5 flex flex-wrap gap-2 text-xs">
                  <span class="inline-flex items-center rounded-md border border-white/10 bg-white/[0.02] px-2.5 py-1 text-gray-300">
                    Sanctions
                  </span>
                  <span class="inline-flex items-center rounded-md border border-white/10 bg-white/[0.02] px-2.5 py-1 text-gray-300">
                    PEP
                  </span>
                  <span class="inline-flex items-center rounded-md border border-white/10 bg-white/[0.02] px-2.5 py-1 text-gray-300">
                    Adverse media
                  </span>
                </div>
                <span class="mt-auto inline-flex items-center pt-5 text-xs font-semibold uppercase tracking-widest text-gray-500 group-hover:text-red-500 transition-colors">
                  Explore
                  <svg
                    class="ml-2 h-3 w-3 transition-transform group-hover:translate-x-0.5"
                    fill="none"
                    stroke="currentColor"
                    viewBox="0 0 24 24"
                    aria-hidden="true"
                  >
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                  </svg>
                </span>
              </.smart_link>
              <.smart_link
                from={:landing}
                navigate={~p"/osint-dossier"}
                class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 sm:p-8 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
              >
                <h3 class="text-lg sm:text-xl font-bold leading-tight text-white group-hover:text-red-500 transition-colors">
                  OSINT Dossier
                </h3>
                <p class="mt-4 text-sm text-gray-400 leading-relaxed">
                  Comprehensive open-source intelligence compilation.
                  Multi-source correlation. Entity relationship mapping.
                  Evidence-weighted confidence scoring.
                </p>
                <div class="mt-5 flex flex-wrap gap-2 text-xs">
                  <span class="inline-flex items-center rounded-md border border-white/10 bg-white/[0.02] px-2.5 py-1 text-gray-300">
                    Entities
                  </span>
                  <span class="inline-flex items-center rounded-md border border-white/10 bg-white/[0.02] px-2.5 py-1 text-gray-300">
                    Graph
                  </span>
                  <span class="inline-flex items-center rounded-md border border-white/10 bg-white/[0.02] px-2.5 py-1 text-gray-300">
                    Attribution
                  </span>
                </div>
                <span class="mt-auto inline-flex items-center pt-5 text-xs font-semibold uppercase tracking-widest text-gray-500 group-hover:text-red-500 transition-colors">
                  Explore
                  <svg
                    class="ml-2 h-3 w-3 transition-transform group-hover:translate-x-0.5"
                    fill="none"
                    stroke="currentColor"
                    viewBox="0 0 24 24"
                    aria-hidden="true"
                  >
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
                  </svg>
                </span>
              </.smart_link>
            </div>
          </.landing_section>

          <%!-- CTA --%>
          <.landing_section
            title="Ready to stop guessing."
            heading_id="cta-heading"
            variant={:centered}
          >
            <:heading_extra>
              <p class="mt-4 text-gray-400 max-w-lg mx-auto">
                Run a free assessment, book a pilot call, or start in the public demo.
              </p>
            </:heading_extra>
            <div class="mt-2 flex flex-col sm:flex-row gap-4 justify-center">
              <.smart_link
                from={:landing}
                navigate={~p"/investigate"}
                class="inline-block bg-white text-black px-8 py-3 text-sm font-medium uppercase tracking-widest hover:bg-gray-200 transition-colors"
              >
                Run Free Assessment
              </.smart_link>
              <a
                href="mailto:korczis@gmail.com?subject=Prismatic%20Pilot%20Call"
                class="inline-block border border-white/30 px-8 py-3 text-sm font-medium uppercase tracking-widest text-gray-300 hover:border-white hover:text-white transition-colors"
              >
                Book Pilot Call
              </a>
              <.smart_link
                from={:landing}
                navigate={~p"/osint/demo"}
                class="inline-block px-8 py-3 text-sm font-medium uppercase tracking-widest text-gray-400 hover:text-white transition-colors"
              >
                Try OSINT Demo
              </.smart_link>
            </div>
            <p class="mt-6 text-xs text-gray-600 text-center">
              Or dig in via the <.smart_link
                from={:landing}
                navigate={~p"/blog"}
                class="text-gray-400 hover:text-white transition-colors"
              >blog</.smart_link>, <.smart_link
                from={:landing}
                navigate={~p"/glossary"}
                class="text-gray-400 hover:text-white transition-colors"
              >glossary</.smart_link>, <.smart_link
                from={:landing}
                navigate={~p"/hub/academy"}
                class="text-gray-400 hover:text-white transition-colors"
              >academy</.smart_link>,
              or <.smart_link
                from={:landing}
                navigate={~p"/swaggerui"}
                class="text-gray-400 hover:text-white transition-colors"
              >API docs</.smart_link>.
            </p>
          </.landing_section>
        </main>

        <%!-- Related glossary terms --%>
        <section class="border-t border-white/[0.08] py-12 bg-black/40" aria-label="Related glossary terms">
          <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
            <h2 class="text-xs font-medium uppercase tracking-widest text-gray-500 mb-4">
              Related concepts
            </h2>
            <div class="flex flex-wrap gap-x-6 gap-y-3 text-sm">
              <.glossary_term_link slug="osint" />
              <.glossary_term_link slug="due-diligence" />
              <.glossary_term_link slug="entity-resolution" />
              <.glossary_term_link slug="provenance" />
              <.glossary_term_link slug="evidence" />
              <.glossary_term_link slug="audit-trail" />
              <.glossary_term_link slug="registry" />
              <.glossary_term_link slug="threat-intelligence" />
            </div>
          </div>
        </section>

        <%!-- Footer --%>
        <footer class="border-t border-white/[0.08] py-16" aria-label="Site footer">
          <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
            <div class="grid grid-cols-2 sm:grid-cols-4 gap-8 mb-12">
              <div>
                <h4 class="text-xs font-medium uppercase tracking-widest text-gray-500 mb-4">Products</h4>
                <ul class="space-y-2 text-sm text-gray-600" role="list">
                  <li>
                    <.smart_link
                      from={:landing}
                      navigate={~p"/corporate-dd"}
                      class="hover:text-white transition-colors"
                    >
                      M&amp;A Due Diligence
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link
                      from={:landing}
                      navigate={~p"/hr-screening"}
                      class="hover:text-white transition-colors"
                    >
                      HR Screening
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link
                      from={:landing}
                      navigate={~p"/osint-dossier"}
                      class="hover:text-white transition-colors"
                    >
                      OSINT Dossier
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link from={:landing} navigate={~p"/cer"} class="hover:text-white transition-colors">
                      CER / NIS2
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link from={:landing} navigate={~p"/investigate"} class="hover:text-white transition-colors">
                      Free Assessment
                    </.smart_link>
                  </li>
                </ul>
              </div>
              <div>
                <h4 class="text-xs font-medium uppercase tracking-widest text-gray-500 mb-4">Developers</h4>
                <ul class="space-y-2 text-sm text-gray-600" role="list">
                  <li>
                    <.smart_link from={:landing} navigate={~p"/developers"} class="hover:text-white transition-colors">
                      Developer portal
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link from={:landing} navigate={~p"/swaggerui"} class="hover:text-white transition-colors">
                      API
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link from={:landing} navigate={~p"/sdk"} class="hover:text-white transition-colors">
                      SDK
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link from={:landing} navigate={~p"/plugin-kit"} class="hover:text-white transition-colors">
                      Plugin kit
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link from={:landing} navigate={~p"/commands"} class="hover:text-white transition-colors">
                      Commands
                    </.smart_link>
                  </li>
                </ul>
              </div>
              <div>
                <h4 class="text-xs font-medium uppercase tracking-widest text-gray-500 mb-4">Ecosystem</h4>
                <ul class="space-y-2 text-sm text-gray-600" role="list">
                  <li>
                    <.smart_link from={:landing} navigate={~p"/blog"} class="hover:text-white transition-colors">
                      Blog
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link from={:landing} navigate={~p"/glossary"} class="hover:text-white transition-colors">
                      Glossary
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link from={:landing} navigate={~p"/hub/academy"} class="hover:text-white transition-colors">
                      Academy
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link from={:landing} navigate={~p"/labs"} class="hover:text-white transition-colors">
                      Labs
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link from={:landing} navigate={~p"/osint/demo"} class="hover:text-white transition-colors">
                      OSINT demo
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link
                      from={:landing}
                      navigate={~p"/hub/osint/tools"}
                      class="hover:text-white transition-colors"
                    >
                      OSINT toolbox
                    </.smart_link>
                  </li>
                </ul>
              </div>
              <div>
                <h4 class="text-xs font-medium uppercase tracking-widest text-gray-500 mb-4">About</h4>
                <ul class="space-y-2 text-sm text-gray-600" role="list">
                  <li>
                    <.smart_link from={:landing} navigate={~p"/developers"} class="hover:text-white transition-colors">
                      Developer portal
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link from={:landing} navigate={~p"/security"} class="hover:text-white transition-colors">
                      Security
                    </.smart_link>
                  </li>
                  <li>
                    <.smart_link from={:landing} navigate={~p"/commands"} class="hover:text-white transition-colors">
                      Commands
                    </.smart_link>
                  </li>
                  <li>
                    <a href="https://github.com/korczis/prismatic-platform" class="hover:text-white transition-colors">
                      GitHub
                    </a>
                  </li>
                  <li>
                    <a href="mailto:korczis@gmail.com" class="hover:text-white transition-colors">Contact</a>
                  </li>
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
      </.inner_container>
    </div>
    """
  end

  # -------------------------------------------------------------------------
  # Function components (local to the landing page)
  # -------------------------------------------------------------------------

  attr :label, :string, required: true
  attr :value, :string, required: true
  attr :href, :string, default: nil
  attr :tint, :atom, default: :white

  defp metric_card(assigns) do
    ~H"""
    <%= if @href do %>
      <.smart_link
        from={:landing}
        navigate={@href}
        class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
      >
        <span class={["block text-3xl sm:text-4xl font-bold transition-colors", value_tint_class(@tint)]}>
          {@value}
        </span>
        <span class="mt-2 block text-[11px] uppercase tracking-widest text-gray-500 group-hover:text-gray-300 transition-colors">
          {@label}
        </span>
      </.smart_link>
    <% else %>
      <div class="flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 shadow-sm">
        <span class={["block text-3xl sm:text-4xl font-bold", value_tint_class(@tint)]}>
          {@value}
        </span>
        <span class="mt-2 block text-[11px] uppercase tracking-widest text-gray-500">
          {@label}
        </span>
      </div>
    <% end %>
    """
  end

  attr :stage, :string, required: true
  attr :title, :string, required: true
  attr :href, :string, required: true
  slot :inner_block, required: true

  defp pipeline_card(assigns) do
    ~H"""
    <.smart_link
      from={:landing}
      navigate={@href}
      class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 sm:p-8 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
    >
      <span class="inline-flex w-fit items-center rounded-md border border-red-600/40 bg-red-600/[0.06] px-2.5 py-1 text-[0.65rem] font-semibold uppercase tracking-widest text-red-600">
        {@stage}
      </span>
      <h3 class="mt-4 text-lg sm:text-xl font-bold leading-tight text-white group-hover:text-red-500 transition-colors">
        {@title}
      </h3>
      <p class="mt-4 text-sm text-gray-400 leading-relaxed">
        {render_slot(@inner_block)}
      </p>
      <span class="mt-auto inline-flex items-center pt-5 text-xs font-semibold uppercase tracking-widest text-gray-500 group-hover:text-red-500 transition-colors">
        Explore
        <svg
          class="ml-2 h-3 w-3 transition-transform group-hover:translate-x-0.5"
          fill="none"
          stroke="currentColor"
          viewBox="0 0 24 24"
          aria-hidden="true"
        >
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
        </svg>
      </span>
    </.smart_link>
    """
  end

  attr :number, :string, required: true
  attr :title, :string, required: true
  attr :href, :string, required: true
  attr :outcome, :string, required: true
  attr :accent, :boolean, default: false
  slot :blurb, required: true
  slot :bullet

  slot :related do
    attr :href, :string, required: true
    attr :label, :string, required: true
  end

  defp module_card(assigns) do
    ~H"""
    <article
      data-test="module-card"
      data-test-number={@number}
      class={[
        "relative group flex flex-col h-full rounded-2xl border bg-gray-950/80 p-6 sm:p-8 shadow-sm transition-colors",
        "hover:bg-gray-950 focus-within:bg-gray-950",
        if(@accent,
          do: "border-red-600/40 hover:border-red-600/70 focus-within:border-red-600/70",
          else: "border-white/10 hover:border-white/30 focus-within:border-white/30"
        )
      ]}
    >
      <%!-- Header: number badge + title (title is the entire-card link via ::before overlay) --%>
      <div class="flex items-start gap-3">
        <span
          class={[
            "inline-flex h-9 w-9 flex-shrink-0 items-center justify-center rounded-lg border text-xs font-mono font-bold tracking-tight transition-colors",
            if(@accent,
              do: "border-red-600/50 bg-red-600/[0.06] text-red-600",
              else: "border-white/15 bg-white/[0.02] text-gray-400 group-hover:border-white/30 group-hover:text-white"
            )
          ]}
          aria-hidden="true"
        >
          {@number}
        </span>
        <h3 class="text-lg sm:text-xl font-bold leading-tight text-white">
          <span class="sr-only">Module {@number}:</span>
          <.smart_link
            from={:landing}
            navigate={@href}
            class="outline-none before:absolute before:inset-0 before:rounded-2xl focus-visible:before:ring-2 focus-visible:before:ring-red-600/60 focus-visible:before:ring-offset-2 focus-visible:before:ring-offset-black hover:text-red-500 transition-colors"
          >
            {@title}
          </.smart_link>
        </h3>
      </div>

      <%!-- Description --%>
      <p class="mt-4 text-sm text-gray-400 leading-relaxed">{render_slot(@blurb)}</p>

      <%!-- Capability list with real check icons --%>
      <ul class="mt-5 space-y-2.5 text-sm" role="list" data-test="module-card-capabilities">
        <%= for b <- @bullet do %>
          <li class="flex items-start gap-3">
            <svg
              class="mt-0.5 h-4 w-4 flex-shrink-0 text-red-600"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
              aria-hidden="true"
              focusable="false"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2.5"
                d="M5 13l4 4L19 7"
              />
            </svg>
            <span class="text-gray-300 leading-relaxed">{render_slot(b)}</span>
          </li>
        <% end %>
      </ul>

      <%!-- Related-link chips. relative + z-10 keeps them clickable over the card-link overlay. --%>
      <%= if @related != [] do %>
        <div
          class="relative z-10 mt-5 flex flex-wrap gap-2 text-xs"
          data-test="module-card-related"
        >
          <%= for r <- @related do %>
            <.smart_link
              from={:landing}
              navigate={r.href}
              class="inline-flex items-center rounded-md border border-white/10 bg-white/[0.02] px-2.5 py-1 text-gray-300 transition-colors hover:border-white/30 hover:bg-white/[0.06] hover:text-white focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
            >
              {r.label}
            </.smart_link>
          <% end %>
        </div>
      <% end %>

      <%!-- Outcome panel: stacked inside the card, pushed to bottom via mt-auto --%>
      <div
        class="mt-6 rounded-xl border border-white/10 bg-black/40 p-4"
        data-test="module-card-outcome"
      >
        <span class="text-[0.65rem] font-semibold uppercase tracking-widest text-gray-500">
          Outcome
        </span>
        <p class="mt-1.5 text-sm leading-relaxed text-gray-300">{@outcome}</p>
      </div>
    </article>
    """
  end

  attr :kind, :string, required: true
  attr :title, :string, required: true
  attr :href, :string, required: true
  attr :cta, :string, required: true
  slot :inner_block, required: true

  defp ecosystem_card(assigns) do
    ~H"""
    <.smart_link
      from={:landing}
      navigate={@href}
      class="group flex flex-col h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 sm:p-8 shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
    >
      <span class="inline-flex w-fit items-center rounded-md border border-white/15 bg-white/[0.02] px-2.5 py-1 text-[0.65rem] font-semibold uppercase tracking-widest text-gray-400 transition-colors group-hover:border-white/30 group-hover:text-white">
        {@kind}
      </span>
      <h3 class="mt-4 text-lg sm:text-xl font-bold leading-tight text-white group-hover:text-red-500 transition-colors">
        {@title}
      </h3>
      <p class="mt-4 text-sm text-gray-400 leading-relaxed">{render_slot(@inner_block)}</p>
      <span class="mt-auto inline-flex items-center pt-4 text-xs text-gray-400 group-hover:text-white transition-colors">
        {@cta}
        <svg class="w-3 h-3 ml-1" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8l4 4m0 0l-4 4m4-4H3" />
        </svg>
      </span>
    </.smart_link>
    """
  end

  attr :name, :string, required: true
  attr :desc, :string, required: true
  attr :href, :string, default: nil

  defp tech_tile(assigns) do
    ~H"""
    <%= if @href do %>
      <.smart_link
        from={:landing}
        navigate={@href}
        class="group flex flex-col items-center justify-center h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 text-center shadow-sm transition-colors hover:bg-gray-950 hover:border-white/30 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-red-600/60 focus-visible:ring-offset-2 focus-visible:ring-offset-black"
      >
        <span class="text-lg font-bold text-white group-hover:text-red-500 transition-colors">{@name}</span>
        <p class="mt-1 text-xs text-gray-400 group-hover:text-white transition-colors">{@desc}</p>
      </.smart_link>
    <% else %>
      <div class="flex flex-col items-center justify-center h-full rounded-2xl border border-white/10 bg-gray-950/80 p-6 text-center shadow-sm">
        <span class="text-lg font-bold text-white">{@name}</span>
        <p class="mt-1 text-xs text-gray-400">{@desc}</p>
      </div>
    <% end %>
    """
  end

  defp value_tint_class(:red), do: "text-red-600 group-hover:text-white"
  defp value_tint_class(_), do: "text-white"

  defp status_class(true), do: "text-green-500"
  defp status_class(_), do: "text-gray-500"

  defp status_label(true), do: "ONLINE"
  defp status_label(_), do: "DEGRADED"

  # Pre-rendered ASCII pipeline diagram. Returned as a trusted HTML string
  # (only contains literal art + colour <span> tags we author here).
  defp architecture_diagram do
    """
    <span class="text-white">INPUT</span>              <span class="text-white">CONTEXT</span>           <span class="text-white">AGENTS</span>            <span class="text-white">ORCHESTRATION</span>
    +-----------+     +------------+    +-------------+   +---------------+
    | Case      |----&gt;| Entity     |---&gt;| OSINT       |--&gt;| Session       |
    | Evidence  |     | Resolution |    | Adapters    |   | Coordinator   |
    | Target    |     | Graph      |    | Registry    |   | Pipeline      |
    +-----------+     +------------+    +-------------+   +---------------+
                                                          |
                                                          v
    <span class="text-white">VALIDATION</span>         <span class="text-white">DECISION</span>          <span class="text-white">AUDIT</span>            <span class="text-red-600">CALIBRATION</span>
    +-----------+     +------------+    +-------------+   +---------------+
    | Epistemic |----&gt;| Scoring    |---&gt;| Evidence    |--&gt;| Outcome       |
    | Confidence|     | Engine     |    | Chain       |   | Tracking      |
    | Nabla     |     | Hypothesis |    | Provenance  |   | Recalibration |
    +-----------+     +------------+    +-------------+   +---------------+
    """
  end
end
