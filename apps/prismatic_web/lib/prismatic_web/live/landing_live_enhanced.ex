defmodule PrismaticWeb.LandingLiveEnhanced do
  @moduledoc """
  Enterprise Cyber Risk Quantification landing page.

  CFO-grade positioning focusing on:
  - Structured risk scoring with audit trails
  - Behavioral anomaly detection
  - Evidence-based compliance (NIS2, ZKB, SOC 2)
  - Board-ready risk reporting

  Features interactive risk gauge and metrics animation via LiveView hooks.
  """
  use PrismaticWeb, :live_view

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Prismatic - CFO-Grade Cyber Risk Quantification")
      |> assign(:risk_dimensions, build_risk_dimensions())

    {:ok, socket}
  end

  defp build_risk_dimensions do
    [
      %{name: "Network Security", target: 92, color: "emerald"},
      %{name: "DNS Health", target: 88, color: "emerald"},
      %{name: "Certificate Mgmt", target: 95, color: "emerald"},
      %{name: "Application Security", target: 78, color: "blue"},
      %{name: "Patching Cadence", target: 84, color: "blue"},
      %{name: "Endpoint Protection", target: 91, color: "emerald"},
      %{name: "Email Security", target: 86, color: "blue"},
      %{name: "Reputation", target: 94, color: "emerald"}
    ]
  end

  # Template is in landing_live_enhanced.html.heex
end
