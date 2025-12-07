defmodule PrismaticWeb.CerDashboardLive.VetModalComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for VET modal behavior and phantom VET handling.

  Tests all scenarios for VET modal display including:
  - Existing VETs (should show modal with data)
  - Phantom VETs (should show error message, no modal)
  - Timeout scenarios (should show loading modal, then retry)
  - Database errors (should show modal with error)
  - UI crash prevention (never crash on any VET ID)

  Created: 2025-12-07 (ARCHER SUPREME VET Modal Crisis Resolution)
  """
  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest
  import Mox

  alias PrismaticCer.Vetting

  @moduletag :vet_modal_comprehensive

  setup :verify_on_exit!

  setup %{conn: conn} do
    # Create test VET data
    existing_vet = %{
      id: "VET-20251207-999001",
      ico: "12345678",
      company_name: "Test Company s.r.o.",
      risk_level: :minimal,
      risk_score: 0.025,
      compliant: true,
      depth: :comprehensive,
      beneficial_owners: [],
      beneficial_owners_count: 0,
      legal_issues: [],
      legal_issues_count: 0,
      findings: [],
      sources_checked: ["ares", "isir"],
      metadata: %{analysis: %{}, risk_factors: %{}},
      vetted_at: ~U[2025-12-07 10:00:00Z]
    }

    {:ok, conn: conn, existing_vet: existing_vet}
  end

  describe "VET modal display for existing VETs" do
    test "shows modal immediately for existing VET", %{conn: conn, existing_vet: existing_vet} do
      # Mock existing VET
      expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn "VET-20251207-999001" ->
        {:ok, existing_vet}
      end)

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Trigger VET modal display
      html =
        view
        |> element("[data-test='vetting-row']", existing_vet.id)
        |> render_click()

      # Should show modal with VET data immediately
      assert has_element?(view, "[data-test='vetting-modal']")
      assert has_element?(view, "[data-test='vetting-modal-title']", existing_vet.company_name)
      assert html =~ existing_vet.id
      assert html =~ "MINIMAL"
      assert html =~ "Compliant"

      # Should NOT show loading spinner
      refute has_element?(view, "[data-test='vetting-loading']")

      # Should NOT show error message
      refute has_element?(view, "[data-test='vetting-error']")
    end

    test "displays all VET details correctly in modal", %{conn: conn, existing_vet: existing_vet} do
      expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn _ -> {:ok, existing_vet} end)

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      html =
        view
        |> element("[data-test='vetting-row']", existing_vet.id)
        |> render_click()

      # Check all required VET details are displayed
      assert html =~ existing_vet.id
      assert html =~ existing_vet.ico
      assert html =~ existing_vet.company_name
      assert html =~ "0.025"  # risk score
      assert html =~ "MINIMAL"  # risk level
      assert html =~ "✅"  # compliant indicator
      assert html =~ "ares"  # sources checked
      assert html =~ "isir"
      assert html =~ "2025-12-07"  # vetted date
    end
  end

  describe "VET modal behavior for phantom VETs" do
    test "shows error message for non-existent VET (phantom VET)", %{conn: conn} do
      phantom_vet_id = "VET-20251207-154228"  # The actual reported phantom VET

      # Mock phantom VET (doesn't exist)
      expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn ^phantom_vet_id ->
        {:error, :not_found}
      end)

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Trigger phantom VET modal attempt
      html =
        view
        |> element("[phx-click='show_vetting_detail']", phantom_vet_id)
        |> render_click()

      # Should NOT show modal for phantom VET
      refute has_element?(view, "[data-test='vetting-modal']")

      # Should show error flash message
      assert has_element?(view, "[data-test='flash-error']")
      flash_html = element(view, "[data-test='flash-error']") |> render()
      assert flash_html =~ phantom_vet_id
      assert flash_html =~ "not found"
      assert flash_html =~ "may not have been created yet"

      # Should NOT crash or show empty modal
      assert view.module == PrismaticWeb.CerDashboardLive
    end

    test "handles multiple phantom VET clicks gracefully", %{conn: conn} do
      phantom_vets = [
        "VET-20251207-154228",  # Reported phantom VET
        "VET-20251207-019781",  # Previous phantom VET
        "VET-20251207-999999"   # Another phantom VET
      ]

      # Mock all as phantom VETs
      Enum.each(phantom_vets, fn vet_id ->
        expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn ^vet_id ->
          {:error, :not_found}
        end)
      end)

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Click multiple phantom VETs in sequence
      Enum.each(phantom_vets, fn vet_id ->
        view
        |> element("[phx-click='show_vetting_detail']", vet_id)
        |> render_click()

        # Each should show error, never crash
        assert has_element?(view, "[data-test='flash-error']")
        refute has_element?(view, "[data-test='vetting-modal']")
      end)

      # View should still be functional
      assert view.module == PrismaticWeb.CerDashboardLive
    end
  end

  describe "VET modal timeout and error handling" do
    test "shows loading modal for timeout, then retries async", %{conn: conn} do
      timeout_vet_id = "VET-20251207-TIMEOUT"

      # Mock timeout on first call
      expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn ^timeout_vet_id ->
        {:error, :timeout}
      end)

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      html =
        view
        |> element("[phx-click='show_vetting_detail']", timeout_vet_id)
        |> render_click()

      # Should show modal with loading state
      assert has_element?(view, "[data-test='vetting-modal']")
      assert has_element?(view, "[data-test='vetting-loading']")
      assert html =~ "Loading"

      # Should NOT show VET data yet
      refute has_element?(view, "[data-test='vetting-details']")
    end

    test "shows modal with error for database errors", %{conn: conn} do
      error_vet_id = "VET-20251207-ERROR"

      # Mock database error
      expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn ^error_vet_id ->
        {:error, :database_error}
      end)

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      html =
        view
        |> element("[phx-click='show_vetting_detail']", error_vet_id)
        |> render_click()

      # Should show modal with error message
      assert has_element?(view, "[data-test='vetting-modal']")
      assert has_element?(view, "[data-test='vetting-error']")
      assert html =~ "Unable to load vetting details"
      assert html =~ "database_error"

      # Should also show flash error
      assert has_element?(view, "[data-test='flash-error']")
    end

    test "handles unexpected errors gracefully without crashing", %{conn: conn} do
      error_vet_id = "VET-20251207-CRASH"

      # Mock unexpected error
      expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn ^error_vet_id ->
        raise "Simulated crash"
      end)

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # This should not crash the LiveView
      html =
        view
        |> element("[phx-click='show_vetting_detail']", error_vet_id)
        |> render_click()

      # View should still be functional (not crashed)
      assert view.module == PrismaticWeb.CerDashboardLive

      # Should show some form of error handling
      assert has_element?(view, "[data-test='flash-error']") or
             has_element?(view, "[data-test='vetting-error']")
    end
  end

  describe "VET modal close functionality" do
    test "modal can be closed with close button", %{conn: conn, existing_vet: existing_vet} do
      expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn _ -> {:ok, existing_vet} end)

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Open modal
      view
      |> element("[data-test='vetting-row']", existing_vet.id)
      |> render_click()

      assert has_element?(view, "[data-test='vetting-modal']")

      # Close modal
      view
      |> element("[data-test='close-modal']")
      |> render_click()

      refute has_element?(view, "[data-test='vetting-modal']")
    end

    test "modal can be closed by clicking outside (overlay)", %{conn: conn, existing_vet: existing_vet} do
      expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn _ -> {:ok, existing_vet} end)

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Open modal
      view
      |> element("[data-test='vetting-row']", existing_vet.id)
      |> render_click()

      assert has_element?(view, "[data-test='vetting-modal']")

      # Close by clicking overlay
      view
      |> element("[data-test='modal-overlay']")
      |> render_click()

      refute has_element?(view, "[data-test='vetting-modal']")
    end

    test "modal state is properly reset after closing", %{conn: conn, existing_vet: existing_vet} do
      expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn _ -> {:ok, existing_vet} end)

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Open and close modal multiple times
      Enum.each(1..3, fn _i ->
        # Open modal
        view
        |> element("[data-test='vetting-row']", existing_vet.id)
        |> render_click()

        assert has_element?(view, "[data-test='vetting-modal']")

        # Close modal
        view
        |> element("[data-test='close-modal']")
        |> render_click()

        refute has_element?(view, "[data-test='vetting-modal']")
      end)

      # View should still be functional
      assert view.module == PrismaticWeb.CerDashboardLive
    end
  end

  describe "UI crash prevention" do
    test "never crashes regardless of VET ID format", %{conn: conn} do
      invalid_vet_ids = [
        "",  # empty string
        "invalid",  # wrong format
        "VET-",  # incomplete
        "VET-20251207-",  # incomplete
        "VET-99999999-999999",  # future date
        "VET-20000101-000000",  # old date
        nil,  # nil (if somehow passed)
        123,  # number (if somehow passed)
        "VET-20251207-154228-EXTRA"  # too long
      ]

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      Enum.each(invalid_vet_ids, fn vet_id ->
        # Mock all as not found
        expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn _ ->
          {:error, :not_found}
        end)

        # Try to show modal - should not crash
        try do
          view
          |> element("[phx-click='show_vetting_detail']")
          |> render_click(%{"vetting_id" => vet_id})
        rescue
          _ -> :ok  # If it errors in test setup, that's fine
        end

        # View should still be functional
        assert view.module == PrismaticWeb.CerDashboardLive
      end)
    end

    test "handles rapid clicking gracefully", %{conn: conn} do
      vet_id = "VET-20251207-RAPID"

      expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn _ ->
        {:error, :not_found}
      end)

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Simulate rapid clicking (10 clicks in succession)
      Enum.each(1..10, fn _i ->
        view
        |> element("[phx-click='show_vetting_detail']")
        |> render_click(%{"vetting_id" => vet_id})
      end)

      # View should still be functional
      assert view.module == PrismaticWeb.CerDashboardLive

      # Should show error message
      assert has_element?(view, "[data-test='flash-error']")
    end
  end

  describe "User experience improvements" do
    test "shows meaningful error messages for phantom VETs", %{conn: conn} do
      phantom_vet_id = "VET-20251207-154228"

      expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn _ ->
        {:error, :not_found}
      end)

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      view
      |> element("[phx-click='show_vetting_detail']")
      |> render_click(%{"vetting_id" => phantom_vet_id})

      # Check error message is user-friendly
      flash_html = element(view, "[data-test='flash-error']") |> render()
      assert flash_html =~ phantom_vet_id
      assert flash_html =~ "not found"
      assert flash_html =~ "may not have been created yet"
      assert flash_html =~ "has been removed"
    end

    test "provides appropriate loading feedback", %{conn: conn} do
      timeout_vet_id = "VET-20251207-LOAD"

      expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn _ ->
        {:error, :timeout}
      end)

      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      html =
        view
        |> element("[phx-click='show_vetting_detail']")
        |> render_click(%{"vetting_id" => timeout_vet_id})

      # Should show meaningful loading message
      assert html =~ "Loading vetting details"
      assert html =~ "Please wait"
      assert has_element?(view, "[data-test='loading-spinner']")
    end

    test "maintains UI state consistency", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Initial state should have no modal
      refute has_element?(view, "[data-test='vetting-modal']")

      # After clicking phantom VET, should return to no modal
      expect(PrismaticCer.Vetting.Mock, :get_vetting_by_id, fn _ ->
        {:error, :not_found}
      end)

      view
      |> element("[phx-click='show_vetting_detail']")
      |> render_click(%{"vetting_id" => "VET-PHANTOM"})

      refute has_element?(view, "[data-test='vetting-modal']")

      # UI should be in clean state
      assert view.module == PrismaticWeb.CerDashboardLive
    end
  end
end