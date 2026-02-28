defmodule PrismaticWeb.E2E.UserOnboardingTest do
  @moduledoc """
  Comprehensive E2E tests for User Onboarding flow.

  Tests cover:
  - Welcome tour
  - Feature highlights
  - Progress tracking
  - Skip functionality
  - Completion state
  - Re-triggering tour
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :onboarding

  describe "User Onboarding - Welcome Tour" do
    test "tour starts for new users", %{session: session} do
      session
      |> visit("/register")
      |> fill_in(css("#email-input"), with: "newuser_#{System.unique_integer([:positive])}@example.com")
      |> fill_in(css("#password-input"), with: "SecurePass123!")
      |> fill_in(css("#password-confirm-input"), with: "SecurePass123!")
      |> click(css("#terms-checkbox"))
      |> click(css(".register-button"))
      |> assert_has(css(".onboarding-tour"))
    end

    @tag :authenticated
    test "tour shows welcome message", %{session: session} do
      session
      |> visit("/dashboard?tour=true")
      |> assert_has(css(".tour-step"))
      |> assert_has(css(".tour-title", text: "Welcome"))
    end

    @tag :authenticated
    test "tour highlights dashboard features", %{session: session} do
      session
      |> visit("/dashboard?tour=true")
      |> assert_has(css(".tour-highlight"))
    end

    @tag :authenticated
    test "can navigate tour steps", %{session: session} do
      session
      |> visit("/dashboard?tour=true")
      |> click(css(".tour-next-button"))
      |> assert_has(css(".tour-step[data-step='2']"))
    end

    @tag :authenticated
    test "can go back in tour", %{session: session} do
      session
      |> visit("/dashboard?tour=true")
      |> click(css(".tour-next-button"))
      |> click(css(".tour-back-button"))
      |> assert_has(css(".tour-step[data-step='1']"))
    end

    @tag :authenticated
    test "tour progress indicator", %{session: session} do
      session
      |> visit("/dashboard?tour=true")
      |> assert_has(css(".tour-progress"))
      |> assert_has(css(".progress-dot", count: :any))
    end
  end

  describe "User Onboarding - Feature Highlights" do
    @tag :authenticated
    test "navigation tour step", %{session: session} do
      session
      |> visit("/dashboard?tour=true&step=navigation")
      |> assert_has(css(".tour-highlight-navigation"))
      |> assert_has(css(".tour-content", text: "navigation"))
    end

    @tag :authenticated
    test "investigations tour step", %{session: session} do
      session
      |> visit("/dashboard?tour=true&step=investigations")
      |> assert_has(css(".tour-content", text: "investigation"))
    end

    @tag :authenticated
    test "agents tour step", %{session: session} do
      session
      |> visit("/dashboard?tour=true&step=agents")
      |> assert_has(css(".tour-content", text: "agent"))
    end

    @tag :authenticated
    test "analytics tour step", %{session: session} do
      session
      |> visit("/dashboard?tour=true&step=analytics")
      |> assert_has(css(".tour-content", text: "analytics"))
    end
  end

  describe "User Onboarding - Skip and Complete" do
    @tag :authenticated
    test "can skip tour", %{session: session} do
      session
      |> visit("/dashboard?tour=true")
      |> click(css(".tour-skip-button"))
      |> assert_element_not_present(css(".onboarding-tour"))
    end

    @tag :authenticated
    test "skip confirmation dialog", %{session: session} do
      session
      |> visit("/dashboard?tour=true")
      |> click(css(".tour-skip-button"))
      |> assert_has(css(".skip-confirmation"))
    end

    @tag :authenticated
    test "tour completion message", %{session: session} do
      session
      |> visit("/dashboard?tour=true&step=final")
      |> click(css(".tour-finish-button"))
      |> assert_has(css(".tour-completed-message"))
    end

    @tag :authenticated
    test "tour not shown on subsequent visits", %{session: session} do
      session
      |> visit("/dashboard?tour=completed")
      |> assert_element_not_present(css(".onboarding-tour"))
    end
  end

  describe "User Onboarding - Restart Tour" do
    @tag :authenticated
    test "can restart tour from settings", %{session: session} do
      session
      |> visit("/settings")
      |> click(css(".restart-tour-button"))
      |> assert_has(css(".onboarding-tour"))
    end

    @tag :authenticated
    test "can restart tour from help menu", %{session: session} do
      session
      |> visit("/dashboard")
      |> click(css(".help-menu-button"))
      |> click(css(".take-tour-option"))
      |> assert_has(css(".onboarding-tour"))
    end
  end

  describe "User Onboarding - Contextual Tips" do
    @tag :authenticated
    test "first-time feature tip shown", %{session: session} do
      session
      |> visit("/investigations/new?first_time=true")
      |> assert_has(css(".feature-tip"))
    end

    @tag :authenticated
    test "can dismiss tip", %{session: session} do
      session
      |> visit("/investigations/new?first_time=true")
      |> click(css(".dismiss-tip-button"))
      |> assert_element_not_present(css(".feature-tip"))
    end

    @tag :authenticated
    test "dismissed tip not shown again", %{session: session} do
      session
      |> visit("/investigations/new?first_time=true")
      |> click(css(".dismiss-tip-button"))
      |> visit("/dashboard")
      |> visit("/investigations/new")
      |> assert_element_not_present(css(".feature-tip"))
    end

    @tag :authenticated
    test "tips can be re-enabled in settings", %{session: session} do
      session
      |> visit("/settings/preferences")
      |> click(css(".enable-tips-toggle"))
      |> assert_has(css(".enable-tips-toggle.enabled"))
    end
  end

  describe "User Onboarding - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "tour is keyboard navigable", %{session: session} do
      session
      |> visit("/dashboard?tour=true")
      |> send_keys([:tab])
      |> assert_has(css(".tour-next-button:focus"))
    end

    @tag :authenticated
    @tag :a11y
    test "tour has accessible descriptions", %{session: session} do
      session
      |> visit("/dashboard?tour=true")
      |> assert_has(css(".tour-step[aria-label]"))
    end

    @tag :authenticated
    @tag :a11y
    test "escape closes tour", %{session: session} do
      session
      |> visit("/dashboard?tour=true")
      |> send_keys([:escape])
      |> assert_has(css(".skip-confirmation"))
    end
  end
end
