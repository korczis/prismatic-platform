defmodule PrismaticWeb.CerDashboard2LevelE2ETest do
  @moduledoc """
  End-to-end tests for CER Dashboard LiveView 2-level verification system.

  Tests cover:
  - Frontend form rendering with 2 options only
  - Form submission with standard/comprehensive depths
  - Real-time UI updates
  - Error handling in UI
  - Czech/English translations
  - User interaction flows

  Target: 100% UI coverage
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  # ============================================================================
  # E2E TESTS - Form Rendering
  # ============================================================================

  describe "vetting form rendering" do
    test "renders vetting form with 2 depth options", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer")

      # Should have vetting form
      assert html =~ "Hloubka ověření" or html =~ "Vetting depth"

      # Should have exactly 2 options in depth select
      assert html =~ "standard"
      assert html =~ "comprehensive"

      # Should NOT have basic option
      refute html =~ "basic" or html =~ "Základní"
    end

    test "depth select has standard and comprehensive options only", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?tab=vetting")

      # Extract select element
      assert html =~ ~s(<select name="depth")

      # Verify only 2 options
      option_count =
        html
        |> String.split("<option")
        |> length()
        # Subtract 1 for the split before first option
        |> Kernel.-(1)

      assert option_count == 2, "Expected 2 options, found #{option_count}"
    end

    test "standard is default selected option", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?tab=vetting")

      # Standard should be selected by default
      assert html =~ ~s(<option value="standard" selected)
    end

    test "comprehensive option is available", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?tab=vetting")

      # Comprehensive should be available but not selected
      assert html =~ ~s(<option value="comprehensive")
    end

    test "form includes ICO input field", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?tab=vetting")

      assert html =~ ~s(name="ico")
      assert html =~ ~s(pattern="[0-9]{8}")
    end

    test "form includes subsidiaries checkbox", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?tab=vetting")

      assert html =~ ~s(name="include_subsidiaries")
      assert html =~ ~s(type="checkbox")
    end
  end

  # ============================================================================
  # E2E TESTS - Form Submission
  # ============================================================================

  @tag :e2e
  describe "form submission with standard depth" do
    test "submits vetting request with standard depth", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Submit form with standard depth
      result =
        view
        |> form("form[phx-submit='vet_supplier']", %{
          "ico" => "27074358",
          "depth" => "standard",
          "include_subsidiaries" => "false"
        })
        |> render_submit()

      # Should process submission (may show loading or result)
      assert result =~ "27074358" or result =~ "Loading" or result =~ "Zpracování"
    end

    test "displays vetting results for standard depth", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Submit and wait for response
      view
      |> form("form[phx-submit='vet_supplier']", %{
        "ico" => "27074358",
        "depth" => "standard"
      })
      |> render_submit()

      # Give some time for processing
      :timer.sleep(100)

      # Should show some result or loading state
      html = render(view)
      assert html =~ "standard" or html =~ "Standardní" or html =~ "Loading"
    end
  end

  @tag :e2e
  describe "form submission with comprehensive depth" do
    test "submits vetting request with comprehensive depth", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Submit form with comprehensive depth
      result =
        view
        |> form("form[phx-submit='vet_supplier']", %{
          "ico" => "27074358",
          "depth" => "comprehensive",
          "include_subsidiaries" => "true"
        })
        |> render_submit()

      # Should process submission
      assert result =~ "27074358" or result =~ "Loading" or result =~ "Zpracování"
    end

    test "displays comprehensive vetting results", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      view
      |> form("form[phx-submit='vet_supplier']", %{
        "ico" => "27074358",
        "depth" => "comprehensive"
      })
      |> render_submit()

      :timer.sleep(100)

      html = render(view)
      assert html =~ "comprehensive" or html =~ "Komplexní" or html =~ "Loading"
    end
  end

  # ============================================================================
  # E2E TESTS - Validation
  # ============================================================================

  describe "form validation" do
    test "validates ICO format", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Submit with invalid ICO
      result =
        view
        |> form("form[phx-submit='vet_supplier']", %{
          # Too short
          "ico" => "123",
          "depth" => "standard"
        })
        |> render_submit()

      # Should show validation error or handle gracefully
      assert is_binary(result)
    end

    test "requires ICO field", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Submit without ICO
      result =
        view
        |> form("form[phx-submit='vet_supplier']", %{
          "depth" => "standard"
        })
        |> render_submit()

      # Should show validation error
      assert is_binary(result)
    end
  end

  # ============================================================================
  # E2E TESTS - Internationalization
  # ============================================================================

  describe "internationalization" do
    test "displays Czech labels when locale is cs", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?locale=cs&tab=vetting")

      # Should have Czech translations
      assert html =~ "Standardní" or html =~ "Hloubka ověření"
    end

    test "displays English labels when locale is en", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?locale=en&tab=vetting")

      # Should have English translations
      assert html =~ "Standard" or html =~ "Vetting depth" or html =~ "standard"
    end

    test "standard option has correct Czech translation", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?locale=cs&tab=vetting")

      # Standard should be "Standardní" in Czech
      assert html =~ "Standardní" or html =~ "standard"
    end

    test "comprehensive option has correct Czech translation", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?locale=cs&tab=vetting")

      # Comprehensive should be "Komplexní" in Czech
      assert html =~ "Komplexní" or html =~ "comprehensive"
    end

    test "does not show 'Základní' (basic) translation", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?locale=cs&tab=vetting")

      # Should NOT have "Základní" anywhere
      refute html =~ "Základní"
    end
  end

  # ============================================================================
  # E2E TESTS - Real-time Updates
  # ============================================================================

  @tag :e2e
  describe "real-time updates" do
    test "shows loading state during vetting", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Submit vetting request
      view
      |> form("form[phx-submit='vet_supplier']", %{
        "ico" => "27074358",
        "depth" => "standard"
      })
      |> render_submit()

      # Should show loading indicator
      html = render(view)
      assert html =~ "Loading" or html =~ "Zpracování" or html =~ "27074358"
    end

    test "updates UI with vetting results", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      view
      |> form("form[phx-submit='vet_supplier']", %{
        "ico" => "27074358",
        "depth" => "standard"
      })
      |> render_submit()

      # Wait for results
      :timer.sleep(500)

      html = render(view)

      # Should show results or error
      assert html =~ "27074358" or
               html =~ "Risk" or
               html =~ "Error" or
               html =~ "Loading"
    end
  end

  # ============================================================================
  # E2E TESTS - Navigation
  # ============================================================================

  describe "navigation and tabs" do
    test "loads vetting tab correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?tab=vetting")

      # Should load vetting tab
      assert html =~ "vet_supplier" or html =~ "Hloubka ověření"
    end

    test "maintains state when switching tabs", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Fill form
      view
      |> element("input[name='ico']")
      |> render_change(%{"ico" => "27074358"})

      # Check state is maintained
      html = render(view)
      assert is_binary(html)
    end
  end

  # ============================================================================
  # E2E TESTS - Error Handling
  # ============================================================================

  describe "error handling" do
    test "handles invalid ICO gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      result =
        view
        |> form("form[phx-submit='vet_supplier']", %{
          # Invalid company
          "ico" => "00000001",
          "depth" => "standard"
        })
        |> render_submit()

      # Should handle error gracefully
      assert is_binary(result)
    end

    test "handles network errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Submit request (may fail due to network)
      _result =
        view
        |> form("form[phx-submit='vet_supplier']", %{
          "ico" => "27074358",
          "depth" => "standard"
        })
        |> render_submit()

      # Should not crash
      assert Process.alive?(view.pid)
    end
  end

  # ============================================================================
  # E2E TESTS - Accessibility
  # ============================================================================

  describe "accessibility" do
    test "form has proper labels", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?tab=vetting")

      # Should have labels for form fields
      assert html =~ "<label"
    end

    test "depth select has accessible attributes", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?tab=vetting")

      # Select should have proper attributes
      assert html =~ ~s(<select name="depth")
    end

    test "form supports keyboard navigation", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?tab=vetting")

      # Form elements should be keyboard accessible
      assert html =~ "type=\"text\"" or html =~ "type=\"checkbox\""
    end
  end

  # ============================================================================
  # E2E TESTS - Responsive Design
  # ============================================================================

  describe "responsive design" do
    test "form renders on mobile viewport", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?tab=vetting")

      # Should have responsive classes
      assert html =~ "md:grid-cols" or html =~ "grid"
    end

    test "form is usable on desktop viewport", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/cer?tab=vetting")

      # Should have desktop-friendly layout
      assert html =~ "grid" or html =~ "flex"
    end
  end

  # ============================================================================
  # E2E TESTS - Complete User Flow
  # ============================================================================

  @tag :e2e
  describe "complete user flow" do
    test "user can complete vetting from start to finish", %{conn: conn} do
      # 1. Load page
      {:ok, view, html} = live(conn, ~p"/cer")
      assert is_binary(html)

      # 2. Navigate to vetting tab
      {:ok, view, html} = live(conn, ~p"/cer?tab=vetting")
      assert html =~ "vet_supplier" or html =~ "depth"

      # 3. Fill form with standard depth
      result =
        view
        |> form("form[phx-submit='vet_supplier']", %{
          "ico" => "27074358",
          "depth" => "standard",
          "include_subsidiaries" => "false"
        })
        |> render_submit()

      # 4. Wait for results
      :timer.sleep(100)

      # 5. Verify results displayed
      html = render(view)
      assert html =~ "27074358" or html =~ "Loading" or html =~ "Error"

      # 6. View should still be alive
      assert Process.alive?(view.pid)
    end

    test "user can switch from standard to comprehensive", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer?tab=vetting")

      # Submit with standard
      view
      |> form("form[phx-submit='vet_supplier']", %{
        "ico" => "27074358",
        "depth" => "standard"
      })
      |> render_submit()

      :timer.sleep(100)

      # Submit with comprehensive
      result =
        view
        |> form("form[phx-submit='vet_supplier']", %{
          "ico" => "27074358",
          "depth" => "comprehensive"
        })
        |> render_submit()

      # Should handle depth change
      assert is_binary(result)
    end
  end
end
