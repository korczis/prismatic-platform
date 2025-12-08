defmodule PrismaticWeb.CerDashboardOverviewVettingsTest do
  @moduledoc """
  MANDATORY REGRESSION TEST: Overview Tab Must Load Recent Vettings

  This test suite prevents the bug where the CER dashboard overview tab
  displays "nedávná ověření" (recent vettings) table but doesn't load
  any vettings from the database.

  ROOT CAUSE (2025-12-08):
  - load_tab_data("overview") was empty - didn't call list_recent_vettings()
  - Data was being saved correctly to database
  - UI showed "no vettings" even when database had 19+ records
  - User reported ICO 60779713 vetting "shows but disappears on refresh"

  FIX:
  - Added PrismaticCer.Vetting.list_recent_vettings(limit: 20) to overview tab
  - cer_dashboard_live.ex:537-540

  DEPLOYMENT: v149 - https://prismatic-prod.fly.dev/cer

  SESSION: 2025-12-08-archer-supreme-overview-vettings-fix
  COMMIT: 1820f047e
  """

  use PrismaticWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  alias PrismaticCer.Schema.VettingResult

  describe "CER Dashboard Overview Tab - Vettings Loading" do
    setup do
      # Create test vetting results in database
      create_test_vettings()
    end

    @tag :regression
    @tag :cer_vettings
    test "overview tab loads recent vettings from database on mount", %{conn: conn} do
      # This is the CRITICAL regression test
      # Before fix: @vettings was [] even with database records
      # After fix: @vettings contains records from list_recent_vettings()

      {:ok, view, html} = live(conn, ~p"/cer")

      # Overview is the default tab
      assert html =~ "CER Compliance Dashboard" or html =~ "Přehled"

      # CRITICAL: The vettings list must NOT be empty when database has records
      # Before the fix, this would show "no vettings" message
      refute html =~ "Žádná nedávná ověření" or html =~ "no_vettings"

      # The test vettings should appear in the table
      assert html =~ "12345678" or html =~ "Test Company"
    end

    @tag :regression
    @tag :cer_vettings
    test "overview tab refreshes vettings on page refresh", %{conn: conn} do
      # First visit
      {:ok, view1, html1} = live(conn, ~p"/cer")

      # Vettings should be present
      refute html1 =~ "Žádná nedávná ověření"

      # Simulate refresh (new LiveView connection)
      {:ok, view2, html2} = live(conn, ~p"/cer")

      # Vettings should STILL be present after refresh
      # This was the exact user-reported bug: "shows but disappears on refresh"
      refute html2 =~ "Žádná nedávná ověření"
    end

    @tag :regression
    @tag :cer_vettings
    test "load_tab_data/2 with 'overview' loads vettings", %{conn: conn} do
      # Test that load_tab_data("overview") actually loads vettings
      {:ok, view, _html} = live(conn, ~p"/cer")

      # Get the socket assigns
      socket = :sys.get_state(view.pid)

      # CRITICAL: @vettings must not be empty when database has records
      # Before fix: socket.assigns.vettings was []
      # After fix: socket.assigns.vettings contains database records
      assert is_list(socket.assigns.vettings)
      assert length(socket.assigns.vettings) > 0, "Vettings list should not be empty when database has records"
    end

    @tag :regression
    @tag :cer_vettings
    test "vetting tab also loads vettings (for comparison)", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      html = render(view)

      # Vetting tab should also show vettings
      refute html =~ "Žádná nedávná ověření"
    end

    @tag :regression
    @tag :cer_vettings
    test "new vetting appears in overview after creation", %{conn: conn} do
      # Load overview tab
      {:ok, view, html1} = live(conn, ~p"/cer")

      # Create a new vetting
      {:ok, new_vetting} = create_vetting("87654321", "New Test Company")

      # Trigger data refresh
      send(view.pid, :refresh_data)

      # Wait for the refresh
      html2 = render(view)

      # New vetting should appear
      assert html2 =~ "87654321" or html2 =~ "New Test Company"
    end
  end

  describe "VettingResult Database Operations" do
    @tag :regression
    @tag :cer_vettings
    test "list_recent_vettings/1 returns records when database has data" do
      # Create test data
      {:ok, _} = create_vetting("11111111", "Company A")
      {:ok, _} = create_vetting("22222222", "Company B")

      # Query should return records
      vettings = PrismaticCer.Vetting.list_recent_vettings(limit: 10)

      assert is_list(vettings)
      assert length(vettings) >= 2
    end

    @tag :regression
    @tag :cer_vettings
    test "vetting result is persisted to database after vet_supplier" do
      # This tests the full flow: vetting -> database save -> query retrieval
      ico = "33333333"

      # Note: This may need mocking if external services are called
      # For now, just verify the database save/retrieve cycle works
      {:ok, vetting} = create_vetting(ico, "Persistence Test Company")

      # Verify it can be retrieved
      retrieved = PrismaticCer.Schema.VettingResult.get(vetting.id)

      assert retrieved != nil
      assert retrieved.ico == ico
    end
  end

  # Helper functions

  defp create_test_vettings do
    # Create several test vetting results
    Enum.each(1..5, fn i ->
      create_vetting(
        String.pad_leading("#{i}", 8, "0"),
        "Test Company #{i}"
      )
    end)

    :ok
  end

  defp create_vetting(ico, company_name) do
    attrs = %{
      id: "VET-TEST-#{:erlang.unique_integer([:positive])}",
      ico: ico,
      company_name: company_name,
      risk_score: 0.25,
      risk_level: :low,
      compliant: true,
      depth: :comprehensive,
      beneficial_owners_count: 1,
      legal_issues_count: 0,
      findings: [],
      sources_checked: ["ares", "isir"],
      metadata: %{},
      vetted_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    VettingResult.save(attrs)
  end
end
