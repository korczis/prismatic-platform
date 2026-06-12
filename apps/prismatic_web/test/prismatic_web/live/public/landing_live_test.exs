defmodule PrismaticWeb.Live.Public.LandingLiveTest do
  @moduledoc """
  Tests for the public homepage / early-access landing page mounted at `/`.

  Covers: hero copy + brand line, primary CTA, early-access form rendering,
  SEO/social meta tags, the "signal to decision" carousel with controls, and
  the form submission flow (valid persists + success, invalid errors, honeypot
  does not persist).
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Prismatic.EarlyAccess

  describe "rendering" do
    test "renders hero headline, brand line and primary CTA", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Ukažte tvar rizika"
      assert html =~ "Messy signals in. Traceable decisions out."
      assert html =~ "Požádat o omezený přístup"
    end

    test "/ now serves the public LandingLive (not the old DecisionLandingLive)", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")
      # Pins the route swap: "/" mounts the new public landing view explicitly.
      assert view.module == PrismaticWeb.Live.Public.LandingLive
    end

    test "does not show field validation errors on initial load", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")
      # The empty changeset carries required/consent errors, but they must stay
      # hidden until the user actually validates/submits (changeset.action gate).
      refute html =~ "musíte souhlasit se zpracováním údajů"
      refute html =~ "Opravte prosím chyby"
    end

    test "renders the early-access form", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      assert has_element?(view, "form#early-access-form")
      assert has_element?(view, "input#early_access_email")
      assert has_element?(view, "select#early_access_use_case")
      assert has_element?(view, "input#early_access_consent")
    end

    test "renders the signal-to-decision carousel with controls", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      assert has_element?(view, "#signal-decision-carousel[data-carousel]")
      assert has_element?(view, "[data-carousel-prev]")
      assert has_element?(view, "[data-carousel-next]")
      assert has_element?(view, "[data-carousel-slide-to]")
      assert html =~ "Zachyťte signály"
      assert html =~ "Uzavřete výstup"
    end

    test "renders OG / meta / theme-color tags with public positioning", %{conn: conn} do
      # Dead render carries the layout <head> with the meta tags.
      html = conn |> get("/") |> html_response(200)

      assert html =~ ~s(property="og:title")
      assert html =~ ~s(property="og:description")
      assert html =~ ~s(property="og:image")
      assert html =~ ~s(name="theme-color")
      # Public positioning, not the old agent-count copy.
      assert html =~ "due-diligence"
      assert html =~ "prismatic-early-access.png"
    end
  end

  describe "early-access submission" do
    @valid %{
      "name" => "Petr Svoboda",
      "email" => "petr@example.cz",
      "organization" => "Beta a.s.",
      "role" => "Partner",
      "use_case" => "ma",
      "message" => "M&A pipeline.",
      "consent" => "true"
    }

    test "valid submission shows success state and persists", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      html =
        view
        |> form("#early-access-form", early_access: @valid)
        |> render_submit()

      assert html =~ "Žádost přijata"
      assert [request] = EarlyAccess.list_requests()
      assert request.email == "petr@example.cz"
    end

    test "invalid submission shows errors and does not persist", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      invalid = %{@valid | "email" => "bad", "consent" => "false"}

      html =
        view
        |> form("#early-access-form", early_access: invalid)
        |> render_submit()

      assert html =~ "Opravte prosím chyby"
      assert EarlyAccess.list_requests() == []
    end

    test "duplicate email shows success UI and does not double-persist", %{conn: conn} do
      # First submission persists.
      {:ok, view1, _} = live(conn, "/")

      view1
      |> form("#early-access-form", early_access: @valid)
      |> render_submit()

      assert [_one] = EarlyAccess.list_requests()

      # Second submission with the same email: anti-enumeration — the UI shows
      # success (not an error) and no second row is written.
      {:ok, view2, _} = live(conn, "/")

      html =
        view2
        |> form("#early-access-form", early_access: @valid)
        |> render_submit()

      assert html =~ "Žádost přijata"
      assert [_still_one] = EarlyAccess.list_requests()
    end

    test "honeypot-filled submission does NOT persist but shows success", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Inject the hidden honeypot field alongside the real params.
      html =
        view
        |> element("#early-access-form")
        |> render_submit(%{"early_access" => @valid, "company_website" => "spam"})

      assert html =~ "Žádost přijata"
      assert EarlyAccess.list_requests() == []
    end

    test "malformed save event without early_access key does not crash the view", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # A raw client could emit "save" without the "early_access" key. The
      # fallback clause must keep the LiveView alive (no FunctionClauseError)
      # and persist nothing.
      assert render_hook(view, "save", %{}) =~ "early-access-form"
      assert Process.alive?(view.pid)
      assert EarlyAccess.list_requests() == []
    end

    test "rate limit throttles submissions past the cap (shared bucket)", %{conn: conn} do
      # The test "/live" socket exposes no :peer_data, so the rate-limit seed is
      # the shared bucket. Reset it first so this test is independent of the
      # other submission tests that also increment the shared counter.
      seed = "shared:early-access"
      hash = :crypto.hash(:sha256, seed) |> Base.encode16(case: :lower)
      PrismaticWeb.RateLimiter.reset("early_access:" <> hash)

      # @rate_limit is 5; distinct emails avoid the unique-constraint path. A
      # fresh view per submit because a successful submit hides the form. The
      # 6th submission is throttled, so exactly 5 rows persist — this verifies
      # the shared-bucket behaviour (a per-connection key would let every reload
      # through and persist all 6).
      for i <- 1..6 do
        {:ok, view, _} = live(conn, "/")

        view
        |> form("#early-access-form", early_access: %{@valid | "email" => "u#{i}@example.cz"})
        |> render_submit()
      end

      assert Enum.count(EarlyAccess.list_requests()) == 5
    end
  end
end
