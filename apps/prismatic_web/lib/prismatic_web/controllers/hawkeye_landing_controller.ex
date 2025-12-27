defmodule PrismaticWeb.HawkeyeLandingController do
  @moduledoc """
  HAWKEYE Public Landing Page Controller (Controller-based, Non-LiveView)

  Handles the public-facing landing page for HAWKEYE visitor intelligence platform.
  No authentication required, no tracking, GDPR-first positioning.
  Eliminates LiveView refresh loop by using plain controller-rendered HEEx page.

  ## Features
  - Hero section with value proposition
  - Product features overview
  - Epistemic honesty block
  - Privacy-first messaging
  - Clear CTAs (Sign Up / Log In)
  """
  use PrismaticWeb, :controller

  @doc "Render the HAWKEYE landing page with landing layout"
  def index(conn, _params) do
    conn
    |> put_layout({PrismaticWeb.Layouts, :landing})
    |> assign(:page_title, "HAWKEYE - Privacy-First B2B Visitor Intelligence")
    |> assign(
      :meta_description,
      "Understand company intent and decision-maker signals without forms, dark patterns, or black-box identification."
    )
    |> render(:index)
  end
end
