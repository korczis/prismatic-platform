defmodule PrismaticWeb.Live.Public.LandingLive do
  @moduledoc """
  Public homepage / early-access landing page for the Prismatic Platform.

  Positions the product as an OSINT + due-diligence + risk-intelligence
  workspace: messy public signals in, traceable decisions out. Renders the
  public brand narrative, a "signal to decision" carousel, a workflow strip,
  value/audience cards, and a real early-access registration form backed by
  `Prismatic.EarlyAccess`.

  SEO/social metadata for `/` is sourced from `PrismaticWeb.SocialMeta` via the
  `SocialMetaHook` (page_title / og_title / og_description / meta_description).
  This module additionally sets `:og_image` in `mount/3` because the hook does
  not manage it.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.EarlyAccess
  alias Prismatic.EarlyAccess.Request

  # Early-access submissions allowed per IP per hour (RateLimiter window = 1h).
  @rate_limit 5

  # Name of the hidden honeypot field. If a bot fills it, we show the success
  # state WITHOUT persisting. Documented here as there is no prior pattern.
  @honeypot_field "company_website"

  @impl true
  @spec mount(map(), map(), Phoenix.LiveView.Socket.t()) ::
          {:ok, Phoenix.LiveView.Socket.t()}
  def mount(_params, _session, socket) do
    changeset = EarlyAccess.change_request(%Request{})
    og_image = PrismaticWeb.Endpoint.url() <> "/images/og/prismatic-early-access.png"

    # connect_info is only readable during mount; capture the IP hash now so
    # the rate limiter can key on it later from handle_event.
    {:ok,
     socket
     |> assign(:page_title, "Prismatic — OSINT a due-diligence workspace pro dohledatelná rozhodnutí")
     |> assign(:og_image, og_image)
     |> assign(:check_errors, false)
     |> assign(:submitted, false)
     |> assign(:client_ip_hash, client_ip_hash(socket))
     |> assign(:form, to_form(changeset, as: "early_access"))}
  end

  @impl true
  @spec handle_event(String.t(), map(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_event("validate", %{"early_access" => params}, socket) do
    changeset =
      %Request{}
      |> EarlyAccess.change_request(params)
      |> Map.put(:action, :validate)

    {:noreply,
     socket
     |> assign(:form, to_form(changeset, as: "early_access"))
     |> assign(:check_errors, false)}
  end

  @impl true
  def handle_event("save", %{"early_access" => params} = raw, socket) do
    cond do
      # Honeypot tripped — silently succeed, do NOT persist.
      honeypot_filled?(raw) ->
        {:noreply, assign(socket, :submitted, true)}

      rate_limited?(socket) ->
        {:noreply,
         socket
         |> put_flash(:error, "Příliš mnoho žádostí. Zkuste to prosím později.")
         |> assign(:check_errors, true)}

      true ->
        persist(socket, params)
    end
  end

  # Fallback for a malformed "save" event missing the "early_access" key. A raw
  # WebSocket client could otherwise crash the LiveView with FunctionClauseError
  # (cheap process-churn vector). Ignore it silently rather than raise (ZERO).
  def handle_event("save", _params, socket) do
    {:noreply, socket}
  end

  defp persist(socket, params) do
    case EarlyAccess.create_request(params) do
      {:ok, _request} ->
        {:noreply, assign(socket, :submitted, true)}

      {:error, :already_registered} ->
        # Treat a duplicate as success from the user's perspective.
        {:noreply, assign(socket, :submitted, true)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply,
         socket
         |> assign(:form, to_form(changeset, as: "early_access"))
         |> assign(:check_errors, true)}
    end
  end

  defp honeypot_filled?(raw) do
    case Map.get(raw, @honeypot_field) do
      value when is_binary(value) -> String.trim(value) != ""
      _ -> false
    end
  end

  defp rate_limited?(socket) do
    rate_limit_key = "early_access:" <> (socket.assigns[:client_ip_hash] || "unknown")

    case PrismaticWeb.RateLimiter.check_limit(rate_limit_key, @rate_limit) do
      :ok -> false
      {:error, :rate_limit_exceeded} -> true
      # Any other/unexpected return (e.g. stale ETS after a restart) fails open
      # rather than raising — matches the RateLimiter's own fail-open policy (ZERO).
      _ -> false
    end
  end

  defp client_ip_hash(socket) do
    :crypto.hash(:sha256, rate_limit_seed(socket)) |> Base.encode16(case: :lower)
  end

  # Prefer the real peer IP. When it cannot be determined (the "/live" socket
  # does not expose :peer_data, so this is the common case in production behind
  # a proxy), fall back to a SHARED bucket — NOT the per-connection socket id.
  #
  # A per-connection key resets on every page reload (each mount gets a fresh
  # socket.id), which makes the limit trivially bypassable. A shared bucket is
  # fail-safe: it caps total throughput from all undetermined-IP clients
  # together. That can throttle legitimate users behind the same NAT during an
  # attack, but the honeypot + the unique-email DB constraint are the primary
  # anti-abuse controls; the rate limiter is defense-in-depth.
  defp rate_limit_seed(socket) do
    case peer_ip(socket) do
      ip when is_binary(ip) and ip != "unknown" -> "ip:" <> ip
      _ -> "shared:early-access"
    end
  end

  # Reads the peer IP from connect_info. Only available on the connected mount,
  # and only if the LiveView socket exposes `:peer_data` (it may not, depending
  # on endpoint config) — both cases degrade to "unknown" rather than crash.
  defp peer_ip(socket) do
    if Phoenix.LiveView.connected?(socket) do
      case get_connect_info(socket, :peer_data) do
        %{address: address} -> address |> :inet.ntoa() |> to_string()
        _ -> "unknown"
      end
    else
      "unknown"
    end
  rescue
    ArgumentError -> "unknown"
  end

  @use_case_options [
    {"OSINT analýza", "osint"},
    {"Due diligence", "due_diligence"},
    {"M&A", "ma"},
    {"Investiční analýza", "investment"},
    {"Riziková analýza dodavatelů", "supplier_risk"},
    {"Kritická infrastruktura", "critical_infra"},
    {"Technická investigace", "technical_investigation"},
    {"Jiné", "other"}
  ]

  @carousel_slides [
    %{
      n: "01",
      title: "Zachyťte signály",
      body: "Veřejné zdroje, dokumenty, zmínky, vztahy a změny vstupují do jednoho analytického prostoru."
    },
    %{
      n: "02",
      title: "Spojte důkazy",
      body: "Tvrzení, entity a vztahy se vážou ke zdrojům, aby bylo jasné, odkud závěr pochází."
    },
    %{
      n: "03",
      title: "Zmapujte rizika",
      body: "Hypotézy, nejistoty a červené vlajky se mění v prioritizovaný přehled rizik."
    },
    %{
      n: "04",
      title: "Obhajte rozhodnutí",
      body: "Každý klíčový závěr má stopu od zdroje přes interpretaci až po report."
    },
    %{
      n: "05",
      title: "Uzavřete výstup",
      body: "Výsledkem není další dashboard. Výsledkem je report, který analytik dokáže vysvětlit."
    }
  ]

  @value_cards [
    %{
      icon: "hero-finger-print",
      title: "Provenience",
      body: "Každé tvrzení nese odkaz na zdroj. Víte, odkud informace pochází."
    },
    %{
      icon: "hero-question-mark-circle",
      title: "Nejistota",
      body: "Slabé a rozporné signály se nezahazují — explicitně se značí jako nejisté."
    },
    %{
      icon: "hero-share",
      title: "Topologie",
      body: "Entity a vztahy se mapují jako síť, ne jako plochý seznam řádků."
    },
    %{
      icon: "hero-map",
      title: "Dohledatelnost rozhodnutí",
      body: "Cesta od zdroje přes interpretaci až k závěru zůstává auditovatelná."
    },
    %{
      icon: "hero-adjustments-horizontal",
      title: "Kontrola analytika",
      body: "Nástroj nerozhoduje za vás. Strukturuje práci a nechává úsudek na člověku."
    },
    %{
      icon: "hero-document-text",
      title: "Reportovatelnost",
      body: "Výstupem je report, který lze předat, obhájit a archivovat."
    }
  ]

  @audience_cards [
    %{title: "OSINT analytici", body: "Práce s veřejnými zdroji, korelace signálů, sledování stop."},
    %{title: "Due-diligence týmy", body: "Prověrky protistran, vlastnických struktur a rizik."},
    %{title: "Investoři a M&A operátoři", body: "Rozhodnutí o transakcích s dohledatelnou evidencí."},
    %{
      title: "Bezpečnostní a infrastrukturní analytici",
      body: "Mapování expozice, dodavatelů a rizik kritické infrastruktury."
    },
    %{title: "Technické vyšetřovací týmy", body: "Stopování entit napříč doménami, e-maily a sítěmi."},
    %{title: "Foundeři řešící komplexní trhy", body: "Orientace v prostředí, kde data nejsou čistá."}
  ]

  @workflow_nodes [
    "Veřejné zdroje",
    "Důkazy",
    "Entity",
    "Vztahy",
    "Rizika",
    "Report"
  ]

  @impl true
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    assigns =
      assigns
      |> assign(:use_case_options, @use_case_options)
      |> assign(:carousel_slides, @carousel_slides)
      |> assign(:value_cards, @value_cards)
      |> assign(:audience_cards, @audience_cards)
      |> assign(:workflow_nodes, @workflow_nodes)
      |> assign(:honeypot_field, @honeypot_field)

    ~H"""
    <div class="bg-gray-950 text-white">
      <%!-- ============================ A. HERO ============================ --%>
      <section class="border-white/5 relative overflow-hidden border-b">
        <div class="w-[800px] h-[600px] bg-purple-500/10 blur-[140px] pointer-events-none absolute top-0 left-1/2 -translate-x-1/2 rounded-full">
        </div>
        <div class="w-[400px] h-[400px] bg-cyan-500/10 blur-[120px] pointer-events-none absolute top-40 right-10 rounded-full">
        </div>

        <div class="relative z-10 mx-auto max-w-5xl px-6 py-24 text-center sm:py-32">
          <p class="bg-white/5 border-white/10 mb-6 inline-flex items-center gap-2 rounded-full border px-3 py-1.5 text-xs font-semibold uppercase tracking-widest text-cyan-300">
            OSINT · Due Diligence · Risk Intelligence
          </p>

          <h1 class="mb-6 text-4xl font-black leading-tight tracking-tight sm:text-6xl">
            Ukažte tvar rizika
            <span class="bg-gradient-to-r from-cyan-400 to-purple-500 bg-clip-text text-transparent">
              dřív, než se začne šířit.
            </span>
          </h1>

          <p class="mx-auto mb-4 max-w-3xl text-lg leading-relaxed text-gray-300 sm:text-xl">
            Prismatic převádí chaotické veřejné zdroje do strukturovaných due-diligence
            a rizikových reportů s dohledatelnými zdroji, nejistotou a auditovatelnou
            rozhodovací stopou.
          </p>

          <p class="font-mono text-cyan-300/90 mb-10 text-base">
            Messy signals in. Traceable decisions out.
          </p>

          <div class="flex flex-wrap justify-center gap-4">
            <a
              href="#early-access"
              class="shadow-purple-900/30 inline-flex items-center justify-center rounded-xl bg-gradient-to-r from-indigo-500 to-purple-600 px-7 py-3.5 text-sm font-semibold text-white shadow-lg transition-all hover:-translate-y-0.5 hover:from-indigo-400 hover:to-purple-500 focus:outline-none focus:ring-2 focus:ring-purple-400"
            >
              Požádat o omezený přístup
            </a>
            <a
              href="#workflow"
              class="bg-white/5 border-white/10 inline-flex items-center justify-center rounded-xl border px-7 py-3.5 text-sm font-semibold text-white transition-all hover:bg-white/10 hover:-translate-y-0.5 focus:ring-white/30 focus:outline-none focus:ring-2"
            >
              Prohlédnout workflow
            </a>
          </div>

          <p class="mx-auto mt-8 max-w-2xl text-sm text-gray-500">
            Omezený early access pro analytiky, investory a týmy pracující s komplexními
            veřejnými zdroji.
          </p>
        </div>
      </section>

      <%!-- ========================= B. NARRATIVE ========================= --%>
      <section class="border-white/5 border-b">
        <div class="mx-auto max-w-4xl px-6 py-20">
          <p class="text-xl leading-relaxed text-gray-200 sm:text-2xl">
            Svět neposílá čisté dashboardy. Nechává za sebou fragmenty: veřejné zdroje,
            slabé signály, rozpory, vztahy, změny a rizika, která se začnou pohybovat
            dřív, než jsou vidět v tabulkách.
            <span class="font-medium text-white">
              Prismatic z těchto fragmentů skládá pracovní prostor pro analýzu, důkazy
              a rozhodnutí.
            </span>
          </p>
        </div>
      </section>

      <%!-- ========================== C. CAROUSEL ========================= --%>
      <section class="border-white/5 border-b" aria-labelledby="carousel-heading">
        <div class="mx-auto max-w-5xl px-6 py-20">
          <div class="mb-10 text-center">
            <p class="mb-2 text-xs font-semibold uppercase tracking-widest text-purple-300">
              From signal to decision
            </p>
            <h2 id="carousel-heading" class="text-3xl font-black tracking-tight sm:text-4xl">
              Od signálu k rozhodnutí
            </h2>
          </div>

          <%!-- phx-update="ignore" so LiveView does not fight Flowbite's DOM manipulation --%>
          <div id="signal-decision-carousel-wrapper" phx-update="ignore">
            <div
              id="signal-decision-carousel"
              class="relative w-full"
              data-carousel="slide"
              role="region"
              aria-roledescription="carousel"
              aria-label="Od signálu k rozhodnutí"
            >
              <div class="border-white/10 bg-white/5 relative h-72 overflow-hidden rounded-2xl border motion-reduce:transition-none sm:h-64">
                <div
                  :for={{slide, idx} <- Enum.with_index(@carousel_slides)}
                  class="hidden duration-700 ease-in-out motion-reduce:duration-0"
                  data-carousel-item={if idx == 0, do: "active"}
                  role="group"
                  aria-roledescription="slide"
                  aria-label={"#{idx + 1} z #{length(@carousel_slides)}: #{slide.title}"}
                >
                  <div class="flex h-full flex-col items-center justify-center px-10 text-center">
                    <span class="font-mono text-cyan-300/80 mb-3 text-sm">{slide.n}</span>
                    <h3 class="mb-3 text-2xl font-bold text-white">{slide.title}</h3>
                    <p class="max-w-xl leading-relaxed text-gray-300">{slide.body}</p>
                  </div>
                </div>
              </div>

              <%!-- Indicators --%>
              <div
                class="absolute bottom-4 left-1/2 z-30 flex -translate-x-1/2 space-x-3"
                role="group"
                aria-label="Indikátory snímků"
              >
                <button
                  :for={{slide, idx} <- Enum.with_index(@carousel_slides)}
                  type="button"
                  class="bg-white/40 h-2.5 w-2.5 rounded-full hover:bg-white focus:outline-none focus:ring-2 focus:ring-cyan-400"
                  aria-current={idx == 0}
                  aria-label={"Snímek #{idx + 1}: #{slide.title}"}
                  data-carousel-slide-to={idx}
                >
                </button>
              </div>

              <%!-- Prev / Next --%>
              <button
                type="button"
                class="group absolute top-0 left-0 z-30 flex h-full cursor-pointer items-center justify-center px-4 focus:outline-none"
                data-carousel-prev
              >
                <span class="bg-white/10 inline-flex h-10 w-10 items-center justify-center rounded-full group-hover:bg-white/20 group-focus:ring-2 group-focus:ring-cyan-400">
                  <.icon name="hero-chevron-left" class="h-5 w-5 text-white" />
                  <span class="sr-only">Předchozí</span>
                </span>
              </button>
              <button
                type="button"
                class="group absolute top-0 right-0 z-30 flex h-full cursor-pointer items-center justify-center px-4 focus:outline-none"
                data-carousel-next
              >
                <span class="bg-white/10 inline-flex h-10 w-10 items-center justify-center rounded-full group-hover:bg-white/20 group-focus:ring-2 group-focus:ring-cyan-400">
                  <.icon name="hero-chevron-right" class="h-5 w-5 text-white" />
                  <span class="sr-only">Další</span>
                </span>
              </button>
            </div>
          </div>
        </div>
      </section>

      <%!-- ========================= D. WORKFLOW ========================== --%>
      <section id="workflow" class="border-white/5 border-b" aria-labelledby="workflow-heading">
        <div class="mx-auto max-w-5xl px-6 py-20">
          <h2
            id="workflow-heading"
            class="mb-12 text-center text-3xl font-black tracking-tight sm:text-4xl"
          >
            Od veřejných zdrojů k reportu
          </h2>

          <div class="border-white/10 from-white/5 rounded-2xl border bg-gradient-to-br to-transparent p-8">
            <ol class="flex flex-col gap-4 md:flex-row md:items-center md:justify-between md:gap-0">
              <li
                :for={{node, idx} <- Enum.with_index(@workflow_nodes)}
                class="flex items-center gap-4 md:flex-1 md:flex-col md:text-center"
              >
                <span class="border-cyan-400/40 bg-cyan-400/10 font-mono inline-flex h-12 w-12 shrink-0 items-center justify-center rounded-full border text-sm text-cyan-300">
                  {idx + 1}
                </span>
                <span class="font-medium text-white md:mt-3">{node}</span>
                <span
                  :if={idx < length(@workflow_nodes) - 1}
                  class="hidden md:from-cyan-400/40 md:to-purple-500/40 md:mx-2 md:block md:h-px md:flex-1 md:bg-gradient-to-r"
                  aria-hidden="true"
                >
                </span>
              </li>
            </ol>
          </div>
        </div>
      </section>

      <%!-- ========================== E. VALUE ============================ --%>
      <section class="border-white/5 border-b" aria-labelledby="value-heading">
        <div class="mx-auto max-w-6xl px-6 py-20">
          <h2
            id="value-heading"
            class="mb-12 text-center text-3xl font-black tracking-tight sm:text-4xl"
          >
            Na čem Prismatic stojí
          </h2>
          <div class="grid gap-6 sm:grid-cols-2 lg:grid-cols-3">
            <div
              :for={card <- @value_cards}
              class="border-white/10 bg-white/5 rounded-xl border p-6 transition-all hover:border-cyan-400/30 hover:-translate-y-0.5"
            >
              <span class="from-cyan-400/20 to-purple-500/20 mb-4 inline-flex h-11 w-11 items-center justify-center rounded-lg bg-gradient-to-br">
                <.icon name={card.icon} class="h-5 w-5 text-cyan-300" />
              </span>
              <h3 class="mb-2 text-lg font-bold text-white">{card.title}</h3>
              <p class="text-sm leading-relaxed text-gray-400">{card.body}</p>
            </div>
          </div>
        </div>
      </section>

      <%!-- ========================= F. AUDIENCE ========================= --%>
      <section class="border-white/5 border-b" aria-labelledby="audience-heading">
        <div class="mx-auto max-w-6xl px-6 py-20">
          <h2
            id="audience-heading"
            class="mb-12 text-center text-3xl font-black tracking-tight sm:text-4xl"
          >
            Pro koho je Prismatic
          </h2>
          <div class="grid gap-6 sm:grid-cols-2 lg:grid-cols-3">
            <div
              :for={card <- @audience_cards}
              class="border-white/10 bg-white/5 rounded-xl border p-6 transition-all hover:border-purple-400/30 hover:-translate-y-0.5"
            >
              <h3 class="mb-2 text-lg font-bold text-white">{card.title}</h3>
              <p class="text-sm leading-relaxed text-gray-400">{card.body}</p>
            </div>
          </div>
        </div>
      </section>

      <%!-- ======================= G. EARLY ACCESS ======================= --%>
      <section
        id="early-access"
        class="border-white/5 border-b"
        aria-labelledby="early-access-heading"
      >
        <div class="mx-auto max-w-2xl px-6 py-20">
          <div class="mb-8 text-center">
            <h2 id="early-access-heading" class="mb-3 text-3xl font-black tracking-tight sm:text-4xl">
              Požádat o omezený přístup
            </h2>
            <p class="text-gray-400">
              Early access je záměrně omezený. Vyhodnocujeme případy užití podle aktuální fáze.
            </p>
          </div>

          <div class="border-white/10 bg-white/5 rounded-2xl border p-6 sm:p-8">
            <div
              :if={@submitted}
              id="early-access-success"
              class="bg-emerald-500/10 border-emerald-400/30 rounded-lg border p-6 text-center"
              role="status"
            >
              <.icon name="hero-check-circle" class="mx-auto mb-3 h-10 w-10 text-emerald-400" />
              <p class="font-medium text-emerald-200">
                Žádost přijata. Pokud bude váš případ odpovídat aktuální fázi early access,
                ozveme se.
              </p>
            </div>

            <.form
              :if={!@submitted}
              for={@form}
              id="early-access-form"
              phx-change="validate"
              phx-submit="save"
              class="space-y-5"
            >
              <div
                :if={@check_errors and @form.source.errors != []}
                class="bg-red-500/10 border-red-400/30 rounded-lg border p-4 text-sm text-red-300"
              >
                Opravte prosím chyby níže.
              </div>

              <%!-- Honeypot: visually hidden, off-screen. Bots fill it; humans don't. --%>
              <div class="left-[-9999px] absolute" aria-hidden="true">
                <label for="company_website">Nevyplňujte toto pole</label>
                <input
                  type="text"
                  id="company_website"
                  name={@honeypot_field}
                  tabindex="-1"
                  autocomplete="off"
                />
              </div>

              <div>
                <label for="early_access_name" class="mb-1.5 block text-sm font-medium text-white">
                  Jméno *
                </label>
                <input
                  type="text"
                  id="early_access_name"
                  name="early_access[name]"
                  value={Phoenix.HTML.Form.input_value(@form, :name)}
                  required
                  class="border-white/10 bg-white/5 block w-full rounded-lg border p-2.5 text-sm text-white placeholder-gray-500 focus:border-cyan-400 focus:ring-cyan-400"
                  placeholder="Jan Novák"
                />
                <.field_error form={@form} field={:name} />
              </div>

              <div>
                <label for="early_access_email" class="mb-1.5 block text-sm font-medium text-white">
                  Email *
                </label>
                <input
                  type="email"
                  id="early_access_email"
                  name="early_access[email]"
                  value={Phoenix.HTML.Form.input_value(@form, :email)}
                  required
                  class="border-white/10 bg-white/5 block w-full rounded-lg border p-2.5 text-sm text-white placeholder-gray-500 focus:border-cyan-400 focus:ring-cyan-400"
                  placeholder="jan@example.com"
                />
                <.field_error form={@form} field={:email} />
              </div>

              <div class="grid grid-cols-1 gap-5 sm:grid-cols-2">
                <div>
                  <label
                    for="early_access_organization"
                    class="mb-1.5 block text-sm font-medium text-white"
                  >
                    Organizace
                  </label>
                  <input
                    type="text"
                    id="early_access_organization"
                    name="early_access[organization]"
                    value={Phoenix.HTML.Form.input_value(@form, :organization)}
                    class="border-white/10 bg-white/5 block w-full rounded-lg border p-2.5 text-sm text-white placeholder-gray-500 focus:border-cyan-400 focus:ring-cyan-400"
                    placeholder="Vaše organizace"
                  />
                </div>
                <div>
                  <label for="early_access_role" class="mb-1.5 block text-sm font-medium text-white">
                    Role
                  </label>
                  <input
                    type="text"
                    id="early_access_role"
                    name="early_access[role]"
                    value={Phoenix.HTML.Form.input_value(@form, :role)}
                    class="border-white/10 bg-white/5 block w-full rounded-lg border p-2.5 text-sm text-white placeholder-gray-500 focus:border-cyan-400 focus:ring-cyan-400"
                    placeholder="Analytik, partner, …"
                  />
                </div>
              </div>

              <div>
                <label for="early_access_use_case" class="mb-1.5 block text-sm font-medium text-white">
                  Primární případ užití *
                </label>
                <select
                  id="early_access_use_case"
                  name="early_access[use_case]"
                  required
                  class="border-white/10 bg-white/5 block w-full rounded-lg border p-2.5 text-sm text-white focus:border-cyan-400 focus:ring-cyan-400"
                >
                  <option value="">Vyberte případ užití</option>
                  <option
                    :for={{label, value} <- @use_case_options}
                    value={value}
                    selected={Phoenix.HTML.Form.input_value(@form, :use_case) == value}
                  >
                    {label}
                  </option>
                </select>
                <.field_error form={@form} field={:use_case} />
              </div>

              <div>
                <label for="early_access_message" class="mb-1.5 block text-sm font-medium text-white">
                  Zpráva
                </label>
                <textarea
                  id="early_access_message"
                  name="early_access[message]"
                  rows="3"
                  class="border-white/10 bg-white/5 block w-full rounded-lg border p-2.5 text-sm text-white placeholder-gray-500 focus:border-cyan-400 focus:ring-cyan-400"
                  placeholder="Volitelně: na čem pracujete a co od Prismatic potřebujete."
                ><%= Phoenix.HTML.Form.input_value(@form, :message) %></textarea>
              </div>

              <div class="flex items-start gap-3">
                <input type="hidden" name="early_access[consent]" value="false" />
                <input
                  type="checkbox"
                  id="early_access_consent"
                  name="early_access[consent]"
                  value="true"
                  checked={Phoenix.HTML.Form.input_value(@form, :consent) == true}
                  class="border-white/20 bg-white/5 mt-1 h-4 w-4 rounded text-purple-500 focus:ring-purple-400"
                />
                <label for="early_access_consent" class="text-sm text-gray-300">
                  Souhlasím se zpracováním uvedených údajů pro vyhodnocení přístupu. *
                </label>
              </div>
              <.field_error form={@form} field={:consent} />

              <button
                type="submit"
                phx-disable-with="Odesílám…"
                class="inline-flex w-full items-center justify-center rounded-xl bg-gradient-to-r from-indigo-500 to-purple-600 px-6 py-3 text-sm font-semibold text-white transition-all hover:from-indigo-400 hover:to-purple-500 focus:outline-none focus:ring-2 focus:ring-purple-400"
              >
                Odeslat žádost
              </button>

              <p class="text-center text-xs text-gray-500">
                Údaje použijeme pouze pro vyhodnocení přístupu k Prismatic early access.
              </p>
            </.form>
          </div>
        </div>
      </section>

      <%!-- ======================= H. CREDIBILITY ======================== --%>
      <section class="border-white/5 border-b">
        <div class="mx-auto max-w-5xl px-6 py-16">
          <div class="grid gap-6 text-center sm:grid-cols-2 lg:grid-cols-4">
            <p class="text-gray-300">Built for evidence-heavy analysis.</p>
            <p class="text-gray-300">Designed for analysts who need traceable conclusions.</p>
            <p class="text-gray-300">
              Focused on provenance, uncertainty, and decision accountability.
            </p>
            <p class="text-gray-300">Early access je záměrně omezený.</p>
          </div>
        </div>
      </section>

      <%!-- ========================= I. FINAL CTA ========================= --%>
      <section class="relative overflow-hidden">
        <div class="from-purple-500/10 to-cyan-500/10 pointer-events-none absolute inset-0 bg-gradient-to-br">
        </div>
        <div class="relative z-10 mx-auto max-w-3xl px-6 py-24 text-center">
          <h2 class="mb-8 text-3xl font-black leading-tight tracking-tight sm:text-4xl">
            Z veřejných signálů se rozhodnutí nestanou sama. Dejte jim strukturu.
          </h2>
          <a
            href="#early-access"
            class="shadow-purple-900/30 inline-flex items-center justify-center rounded-xl bg-gradient-to-r from-indigo-500 to-purple-600 px-8 py-4 text-sm font-semibold text-white shadow-lg transition-all hover:-translate-y-0.5 hover:from-indigo-400 hover:to-purple-500 focus:outline-none focus:ring-2 focus:ring-purple-400"
          >
            Požádat o omezený přístup
          </a>
        </div>
      </section>
    </div>
    """
  end

  attr(:form, :any, required: true)
  attr(:field, :atom, required: true)

  defp field_error(assigns) do
    # Only surface field errors once the changeset has been acted on
    # (validate/submit set :action). On the initial mount the changeset already
    # carries required/consent errors from the empty struct — without this guard
    # they would render on page load before the user types anything.
    errors =
      if assigns.form.source.action,
        do: Keyword.get_values(assigns.form.source.errors, assigns.field),
        else: []

    assigns = assign(assigns, :errors, errors)

    ~H"""
    <p :for={{msg, _opts} <- @errors} class="mt-1.5 text-sm text-red-400">
      {msg}
    </p>
    """
  end
end
