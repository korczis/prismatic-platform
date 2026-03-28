defmodule PrismaticWeb.DD.DashboardLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.DD.DashboardLive)
    end
  end

  describe "mount/3" do
    test "mounts without crash", %{conn: conn} do
      case live(conn, "/dd") do
        {:ok, _view, html} ->
          assert is_binary(html)

        {:error, {:redirect, _}} ->
          assert true

        {:error, {:live_redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end
  end

  describe "navigation links" do
    test "all card links use /hub/ prefix to stay in :hub live_session" do
      # Regression test: DD dashboard cards must link within :hub live_session
      # Previously linked to /dashboard, /perimeter, /investigations, /health (missing /hub/)
      # and /corporate-dd (cross-session to :landing)
      source = File.read!("lib/prismatic_web/live/dd/dashboard_live.ex")

      # These cross-session/broken paths must NOT appear as navigate targets
      refute source =~ ~s(navigate={~p"/corporate-dd"}),
             "Link to /corporate-dd crosses live_session boundary - use /hub/dd/capital"

      refute source =~ ~s(navigate={~p"/dashboard"}),
             "Link to /dashboard missing /hub/ prefix - use /hub/dashboard"

      refute source =~ ~s(navigate={~p"/health"}),
             "Link to /health is not a LiveView route - use /hub/health-dashboard"

      # Verify /perimeter and /investigations only appear with /hub/ prefix
      navigate_targets =
        ~r/navigate=\{~p"([^"]+)"\}/
        |> Regex.scan(source)
        |> Enum.map(fn [_, path] -> path end)

      for path <- navigate_targets do
        refute path == "/perimeter",
               "Link to /perimeter missing /hub/ prefix"

        refute path == "/investigations",
               "Link to /investigations missing /hub/ prefix"
      end
    end
  end
end
