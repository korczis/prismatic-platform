defmodule PrismaticWeb.Cases.UnifiedCasesLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  # Cold full-app boot in this umbrella is slow; the default 60s ExUnit timeout
  # races the supervision tree on first mount. Bump for this integration suite.
  @moduletag timeout: 120_000

  describe "mount /hub/cases" do
    setup [:register_and_log_in_user]

    test "renders the unified cases page for an authenticated user", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/cases")

      assert html =~ "All Cases"
      assert html =~ "cases across DD and OSINT"
    end

    test "renders the source filter controls", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/cases")

      # Source filter buttons (All / DD / OSINT) are always present.
      assert html =~ "DD"
      assert html =~ "OSINT"
    end
  end
end
