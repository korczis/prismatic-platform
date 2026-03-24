# TACH:EXEMPT - LiveView UI module, presentation pages
# KNOW:INTERNAL - Presales presentation showcase
# DOCS:NO_DOC_OK - LiveView callbacks are self-documenting (@impl true)
# DOCS:NO_SPEC_OK - LiveView callbacks have framework-defined specs
# OTEL:NO_LOGGING_OK - Static presentation pages, no business logic to log
defmodule PrismaticWeb.PresalesPresentationLive do
  @moduledoc """
  Presales Analyzer Presentation - Unified showcase of all platform capabilities.

  Provides a consistent, tab-based presentation interface with unified hero sections
  following the UIDL (UI Design Language) doctrine. Each tab showcases a specific
  platform domain with a consistent hero pattern using the shared HeroSection component.

  ## Tabs

  - Přehled (Overview) - Platform overview and key metrics
  - Pipeline - Presales pipeline and workflow stages
  - Agenti - AI agent ecosystem (1,090 agents)
  - NMND - NO MERCY, NO DOUBTS doctrine enforcement
  - Architektura - Platform architecture and OTP design
  - Cases - Due diligence case management
  - Knowledge - Knowledge base, Academy, and Glossary
  - Evoluce - Platform evolution and SEADF framework
  - Tech - Technology stack and infrastructure
  - Integrace - Integrations and MCP protocol
  - UI - UI/UX design system (Flowbite + FLLM)
  - Security - Security framework and color-team ops
  - Testy - Testing doctrine (TACH) and coverage
  - Business - Business model and ROI analysis
  - Roadmap - Product roadmap and future vision

  ## UIDL Doctrine

  All tabs enforce the unified hero section pattern via `PrismaticWeb.Components.HeroSection`.
  This ensures visual consistency across the entire presales presentation.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.HeroSection

  embed_templates "presales_presentation/*"

  @tabs [
    {"prehled", "Přehled", "chart-bar"},
    {"pipeline", "Pipeline", "funnel"},
    {"agenti", "Agenti", "cpu-chip"},
    {"nmnd", "NMND", "shield-exclamation"},
    {"architektura", "Architektura", "building-library"},
    {"cases", "Cases", "document-magnifying-glass"},
    {"knowledge", "Knowledge", "academic-cap"},
    {"evoluce", "Evoluce", "arrow-trending-up"},
    {"tech", "Tech", "server-stack"},
    {"integrace", "Integrace", "puzzle-piece"},
    {"ui", "UI", "paint-brush"},
    {"security", "Security", "lock-closed"},
    {"testy", "Testy", "beaker"},
    {"business", "Business", "banknotes"},
    {"roadmap", "Roadmap", "map"}
  ]

  @tab_ids Enum.map(@tabs, fn {id, _, _} -> id end)

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Presales Analyzer - Presentation")
      |> assign(:current_tab, "prehled")
      |> assign(:tabs, @tabs)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"tab" => tab}, _uri, socket) when tab in @tab_ids do
    {:noreply, assign(socket, :current_tab, tab)}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, :current_tab, "prehled")}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) when tab in @tab_ids do
    {:noreply,
     socket
     |> assign(:current_tab, tab)
     |> push_patch(to: ~p"/hub/presales/presentation/#{tab}")}
  end

  def handle_event("switch_tab", _params, socket) do
    {:noreply, socket}
  end

  # DOCS:NO_DOCTEST_OK - Private helper, not part of public API
  @doc false
  @spec tab_icon(String.t()) :: String.t()
  def tab_icon(tab_id) do
    case Enum.find(@tabs, fn {id, _, _} -> id == tab_id end) do
      {_, _, icon} -> icon
      nil -> "squares-2x2"
    end
  end
end
