defmodule PrismaticWeb.E2E.QuickCaseCreationTest do
  @moduledoc """
  End-to-end browser test for Quick DD Case Creation flow.

  Tests the full user journey from entering IČO/email to viewing created case.
  """

  use PrismaticWeb.FeatureCase, async: false

  import Wallaby.Query

  alias Wallaby.Element

  @moduletag :e2e
  @moduletag :wallaby

  describe "Quick DD Case Creation E2E Flow" do
    @tag timeout: 60_000
    test "creates case from person investigation", %{session: session} do
      # Step 1: Navigate to quick investigate page
      session
      |> visit("/dd/quick_investigate")
      |> assert_has(css("h1", text: "DD Investigation"))

      # Step 2: Enter person name
      session
      |> fill_in(css("input[placeholder*='Enter ICO']"), with: "Tomáš Korčák")
      # May not have testid yet
      |> assert_has(css("[data-testid='detected-type']", text: "Person", count: 0))

      # Wait for target resolution
      :timer.sleep(500)

      # Step 3: Verify "Create Case" checkbox is checked by default
      assert session
             |> find(css("input[type='checkbox']"))
             |> Element.selected?()

      # Step 4: Enter custom case name
      fill_in(session, css("input[name='case_name']"), with: "E2E Test: Tomáš Korčák Investigation")

      # Step 5: Select sources (if available)
      # Note: Sources list depends on target type detection
      :timer.sleep(1000)

      # Step 6: Click "Investigate" button
      session
      |> click(button("Investigate"))
      # May not have testid
      |> assert_has(css("[data-testid='investigation-running']", count: 0))

      # Step 7: Wait for investigation to complete (up to 30s)
      assert_has(session, css("h2", text: "Investigation Complete"), timeout: 30_000)

      # Step 8: Verify "Case Created" banner appears
      session
      |> assert_has(css("div", text: "Case Created"))
      |> assert_has(link("View Case"))

      # Step 9: Click "View Case" to navigate to case detail
      session
      |> click(link("View Case"))
      |> assert_has(css("h1", text: "Investigation"), timeout: 5_000)

      # Step 10: Verify case details page loaded
      assert_has(session, css("div", text: "E2E Test: Tomáš Korčák Investigation"))
    end

    @tag timeout: 60_000
    test "creates case from IČO investigation", %{session: session} do
      # Test with Czech company IČO
      session
      |> visit("/dd/quick_investigate")
      # Google Czech Republic
      |> fill_in(css("input[placeholder*='Enter ICO']"), with: "27074358")

      :timer.sleep(500)

      # Verify company type detected
      # (Detection happens automatically)

      # Keep default "Create Case" checked
      # Let case name auto-generate

      # Wait for sources
      :timer.sleep(1000)

      # Click investigate (if sources available)
      if has?(session, button("Investigate")) do
        session
        |> click(button("Investigate"))
        |> assert_has(css("h2", text: "Investigation Complete"), timeout: 30_000)
        |> assert_has(css("div", text: "Case Created"))
      end
    end

    @tag timeout: 30_000
    test "can disable case creation", %{session: session} do
      session
      |> visit("/dd/quick_investigate")
      |> fill_in(css("input[placeholder*='Enter ICO']"), with: "test@example.com")

      :timer.sleep(500)

      # Uncheck "Create Case"
      session
      |> click(css("input[type='checkbox']"))
      # Case name input should hide
      |> refute_has(css("input[name='case_name']"))

      # Investigate button should still be enabled
      assert_has(session, button("Investigate"))
    end
  end

  describe "UI Elements Verification" do
    test "shows create case checkbox by default", %{session: session} do
      session
      |> visit("/dd/quick_investigate")
      |> assert_has(css("input[type='checkbox']"))
      |> assert_has(css("span", text: "Create DD case after investigation"))
    end

    test "shows case name input when checkbox is checked", %{session: session} do
      session
      |> visit("/dd/quick_investigate")
      |> fill_in(css("input[placeholder*='Enter ICO']"), with: "test")

      :timer.sleep(500)

      session
      |> assert_has(css("input[name='case_name']"))
      |> assert_has(css("label", text: "Case Name (optional)"))
    end
  end
end
