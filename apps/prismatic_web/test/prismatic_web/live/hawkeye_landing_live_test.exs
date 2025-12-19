defmodule PrismaticWeb.HawkeyeLandingLiveTest do
  @moduledoc """
  Tests for HAWKEYE Public Landing Page (Issue #281)
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "HAWKEYE Landing Page" do
    test "renders public landing page at root path", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify hero headline
      assert html =~ "Hawkeye reveals buying intent"
      assert html =~ "with confidence, not guesses"
    end

    test "displays HAWKEYE value proposition", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify subheadline
      assert html =~ "Privacy-first B2B visitor intelligence"
      assert html =~ "without forms, dark patterns, or black-box identification"
    end

    test "shows all four key features", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Identifies visiting companies in real time"
      assert html =~ "Infers buying intent probabilistically"
      assert html =~ "Detects likely decision-maker roles"
      assert html =~ "Shows confidence levels or abstains when uncertain"
    end

    test "includes epistemic honesty block", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Epistemic Honesty"
      assert html =~ "Hawkeye never pretends certainty where there is none"
      assert html =~ "Built for GDPR — not retrofitted for it"
    end

    test "renders sign up and log in CTAs", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Both buttons should be present
      assert has_element?(view, "button", "Sign up")
      assert has_element?(view, "button", "Log in")
    end

    test "sign up button navigates correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Click sign up button (will attempt navigation)
      # Note: This will fail until /auth/signup route exists (Issue #283)
      view
      |> element("button", "Sign up")
      |> render_click()
    end

    test "log in button navigates correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Click log in button (will attempt navigation)
      # Note: This will fail until /auth/login route exists (Issue #283)
      view
      |> element("button", "Log in")
      |> render_click()
    end

    test "renders footer with legal placeholders", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Privacy Policy"
      assert html =~ "Terms of Service"
      assert html =~ "GDPR Compliance"
    end

    test "accessible without authentication", %{conn: conn} do
      # Should render successfully without any authenticated user
      assert {:ok, _view, _html} = live(conn, "/")
    end

    test "no tracking or analytics loaded", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify no tracking scripts present
      refute html =~ "analytics"
      refute html =~ "gtag"
      refute html =~ "google-analytics"
      refute html =~ "facebook pixel"
    end
  end
end
