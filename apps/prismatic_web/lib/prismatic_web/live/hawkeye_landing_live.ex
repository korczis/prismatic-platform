defmodule PrismaticWeb.HawkeyeLandingLive do
  # UNUSED: landing handled by controller now (HawkeyeLandingController)
  # LiveView version disabled to eliminate refresh loops.
  # Controller version provides same functionality without LiveView refresh issues.

  @moduledoc """
  HAWKEYE Public Landing Page (Issue #281) - UNUSED

  ⚠️ DEPRECATED: This LiveView is no longer used.
  Landing page is now handled by PrismaticWeb.HawkeyeLandingController
  to eliminate LiveView refresh loops.

  Public-facing landing page for HAWKEYE visitor intelligence platform.
  No authentication required, no tracking, GDPR-first positioning.

  ## Features
  - Hero section with value proposition
  - Product features overview
  - Epistemic honesty block
  - Privacy-first messaging
  - Clear CTAs (Sign Up / Log In)
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "HAWKEYE - Privacy-First B2B Visitor Intelligence")
     |> assign(
       :meta_description,
       "Understand company intent and decision-maker signals without forms, dark patterns, or black-box identification."
     )}
  end

  @impl true
  def handle_event("navigate_signup", _params, socket) do
    {:noreply, push_navigate(socket, to: ~p"/users/register")}
  end

  @impl true
  def handle_event("navigate_login", _params, socket) do
    {:noreply, push_navigate(socket, to: ~p"/users/log_in")}
  end
end
