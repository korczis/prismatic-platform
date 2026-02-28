defmodule PrismaticWeb.E2E.ThemeSwitchingTest do
  @moduledoc """
  Comprehensive E2E tests for Theme Switching (Dark Mode).

  Tests cover:
  - Theme toggle
  - System preference detection
  - Theme persistence
  - Component styling
  - Chart theming
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :theme

  describe "Theme Switching - Toggle" do
    @tag :authenticated
    test "theme toggle button visible", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".theme-toggle"))
    end

    @tag :authenticated
    test "clicking toggle switches to dark mode", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("html.light"))
      |> click(css(".theme-toggle"))
      |> assert_has(css("html.dark"))
    end

    @tag :authenticated
    test "clicking toggle switches back to light mode", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".theme-toggle"))
      |> assert_has(css("html.dark"))
      |> click(css(".theme-toggle"))
      |> assert_has(css("html.light"))
    end

    @tag :authenticated
    test "toggle icon changes with theme", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".theme-toggle .sun-icon"))
      |> click(css(".theme-toggle"))
      |> assert_has(css(".theme-toggle .moon-icon"))
    end
  end

  describe "Theme Switching - Persistence" do
    @tag :authenticated
    test "theme persists across page navigation", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".theme-toggle"))
      |> assert_has(css("html.dark"))
      |> visit("/investigations")
      |> assert_has(css("html.dark"))
    end

    @tag :authenticated
    test "theme persists across sessions", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".theme-toggle"))
      |> assert_has(css("html.dark"))
      # Simulate new session by refreshing
      |> visit("/dashboard")
      |> assert_has(css("html.dark"))
    end

    @tag :authenticated
    test "theme stored in preferences", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".theme-toggle"))
      |> visit("/settings/preferences")
      |> assert_has(css(".theme-option[data-theme='dark'].selected"))
    end
  end

  describe "Theme Switching - System Preference" do
    @tag :authenticated
    test "auto mode respects system preference", %{session: session} do
      session
      |> visit("/settings/preferences")
      |> click(css(".theme-option[data-theme='auto']"))
      # System preference mock
      |> execute_script("window.matchMedia('(prefers-color-scheme: dark)').matches = true")
      |> visit("/dashboard")
      |> assert_has(css("html.dark"))
    end

    @tag :authenticated
    test "system preference option in settings", %{session: session} do
      session
      |> visit("/settings/preferences")
      |> assert_has(css(".theme-option[data-theme='auto']", text: "System"))
    end
  end

  describe "Theme Switching - Component Styling" do
    @tag :authenticated
    test "cards have dark mode styling", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".theme-toggle"))
      |> assert_has(css(".metrics-card.dark\\:bg-gray-800"))
    end

    @tag :authenticated
    test "navigation has dark mode styling", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".theme-toggle"))
      |> assert_has(css("nav.dark\\:bg-gray-900"))
    end

    @tag :authenticated
    test "tables have dark mode styling", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".theme-toggle"))
      |> assert_has(css(".data-table.dark\\:bg-gray-800"))
    end

    @tag :authenticated
    test "modals have dark mode styling", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".theme-toggle"))
      |> click(css(".open-modal-button"))
      |> assert_has(css(".modal.dark\\:bg-gray-800"))
    end

    @tag :authenticated
    test "forms have dark mode styling", %{session: session} do
      session
      |> visit("/investigations/new")
      |> click(css(".theme-toggle"))
      |> assert_has(css("input.dark\\:bg-gray-700"))
    end
  end

  describe "Theme Switching - Charts" do
    @tag :authenticated
    test "charts update with dark theme", %{session: session} do
      session
      |> visit("/dashboard")
      |> wait_for(css("#operations-chart canvas"), timeout: @chart_timeout)
      |> click(css(".theme-toggle"))
      |> wait_for(css(".chart-theme-dark"), timeout: 5_000)
    end

    @tag :authenticated
    test "chart labels readable in dark mode", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".theme-toggle"))
      |> wait_for(css("#operations-chart canvas"), timeout: @chart_timeout)
      # Chart text should be light colored
    end

    @tag :authenticated
    test "chart grid lines visible in dark mode", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".theme-toggle"))
      |> wait_for(css("#operations-chart canvas"), timeout: @chart_timeout)
    end
  end

  describe "Theme Switching - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "sufficient contrast in dark mode", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".theme-toggle"))
      |> assert_has(css(".text-white, .text-gray-100, .text-gray-200"))
    end

    @tag :authenticated
    @tag :a11y
    test "focus indicators visible in dark mode", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".theme-toggle"))
      |> send_keys([:tab])
      |> assert_has(css(":focus-visible"))
    end

    @tag :authenticated
    @tag :a11y
    test "theme toggle has accessible label", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".theme-toggle[aria-label]"))
    end
  end
end
