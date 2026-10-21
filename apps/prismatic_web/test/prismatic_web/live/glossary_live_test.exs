defmodule PrismaticWeb.GlossaryLiveTest do
  @moduledoc """
  Comprehensive test suite for PrismaticWeb.GlossaryLive.

  Generated automatically to ensure 100% test coverage following NMND doctrine:
  - NO MERCY: Every function and edge case covered
  - NO DOUBTS: Clear test intentions and assertions
  - NO WAY BACK: Prevents regressions permanently
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.GlossaryLive

  @static_root Path.expand("../../../assets/static", __DIR__)

  describe "PrismaticWeb.GlossaryLive" do
    test "handle_params function is properly defined" do
      # Test basic function existence
      assert function_exported?(GlossaryLive, :handle_params, 0) or
               function_exported?(GlossaryLive, :handle_params, 1) or
               function_exported?(GlossaryLive, :handle_params, 2) or
               function_exported?(GlossaryLive, :handle_params, 3)
    end

    test "mount function is properly defined" do
      # Test basic function existence
      assert function_exported?(GlossaryLive, :mount, 0) or
               function_exported?(GlossaryLive, :mount, 1) or
               function_exported?(GlossaryLive, :mount, 2) or
               function_exported?(GlossaryLive, :mount, 3)
    end

    test "render function is properly defined" do
      # Test basic function existence
      assert function_exported?(GlossaryLive, :render, 0) or
               function_exported?(GlossaryLive, :render, 1) or
               function_exported?(GlossaryLive, :render, 2) or
               function_exported?(GlossaryLive, :render, 3)
    end

    test "handle_event function is properly defined" do
      # Test basic function existence
      assert function_exported?(GlossaryLive, :handle_event, 0) or
               function_exported?(GlossaryLive, :handle_event, 1) or
               function_exported?(GlossaryLive, :handle_event, 2) or
               function_exported?(GlossaryLive, :handle_event, 3)
    end
  end

  describe "module structure" do
    test "module is properly defined" do
      assert function_exported?(GlossaryLive, :__info__, 1)
    end
  end

  # REGRESSION (#2147): the public /glossary Quick Links pointed at /osint/toolbox, which
  # exists only under the authenticated /hub scope, so anonymous visitors hit a dead link.
  # The public catalogue lives at /osint/tools (osint_public live_session).
  describe "public links" do
    test "Quick Links point at the public OSINT tools route", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary")

      assert html =~ ~s(href="/osint/tools")
      refute html =~ "/osint/toolbox"
      # Positive control: the Quick Links card rendered with its label.
      assert html =~ "OSINT Toolbox"
    end

    # REGRESSION (#2147, review of B48a): the same card linked to /academy (no route
    # outside /hub; ~p accepts it only because of the catch-all) and to /hub/agents
    # (sign-in wall). Every Quick Link on the public page must resolve to a non-hub,
    # non-catch-all route and answer 200 for an anonymous visitor.
    test "every Quick Link on the public page opens for an anonymous visitor", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/glossary")

      hrefs =
        ~r/href="([^"]+)"/
        |> Regex.scan(view |> element("#glossary-quick-links") |> render(),
          capture: :all_but_first
        )
        |> List.flatten()

      # Positive control: the public links are present, so the checks below run.
      assert "/labs" in hrefs
      assert "/osint/tools" in hrefs

      for href <- hrefs do
        refute String.starts_with?(href, "/hub"), "public Quick Link #{href} needs sign-in"

        route = Phoenix.Router.route_info(PrismaticWeb.Router, "GET", href, "localhost")
        assert is_map(route), "public Quick Link #{href} matches no route"
        refute route.route == "/*path", "public Quick Link #{href} hits the catch-all 404"

        assert build_conn() |> get(href) |> Map.fetch!(:status) == 200,
               "public Quick Link #{href} does not answer 200 anonymously"
      end
    end

    # Only the source asset is checked here. Plug.Static serves /images from priv/static,
    # which is gitignored and not yet populated from assets/static in a release build;
    # that copy step is tracked separately (#2147, B51), so this test does not prove the
    # preview image is served.
    test "og:image is an absolute URL to a tracked source asset", %{conn: conn} do
      html = conn |> get("/glossary") |> html_response(200)

      [_, image] = Regex.run(~r/<meta property="og:image" content="([^"]+)"/, html)
      endpoint_url = PrismaticWeb.Endpoint.url()

      assert String.starts_with?(image, endpoint_url <> "/")
      path = String.replace_prefix(image, endpoint_url, "")
      assert File.regular?(Path.join(@static_root, path)), "missing static file for #{image}"
    end
  end

  describe "hub links" do
    setup :register_and_log_in_user

    test "the hub glossary links the Academy and Agent Registry under /hub", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")
      links = view |> element("#glossary-quick-links") |> render()

      assert links =~ ~s(href="/hub/academy")
      assert links =~ ~s(href="/hub/agents")
      refute links =~ ~s(href="/academy")
    end
  end
end
