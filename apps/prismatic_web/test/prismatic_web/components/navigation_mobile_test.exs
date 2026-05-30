defmodule PrismaticWeb.NavigationMobileTest do
  @moduledoc """
  Regression tests for mobile navigation accessibility.

  Covers the M5M mobile-navigation fix: the navbar menu toggle must be
  reachable on phones (<640px) on layouts without a sidebar hamburger
  (e.g. the landing layout, which passes `show_hamburger={false}`).
  Previously the toggle was gated `hidden sm:inline-flex`, making global
  navigation unreachable below 640px on those layouts.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.Navigation

  describe "mobile navbar menu toggle visibility" do
    test "toggle is visible on phones when no sidebar hamburger (landing layout)" do
      html = render_component(&Navigation.main_navbar/1, show_hamburger: false)

      # The navbar menu toggle controls #navbar-menu. With no sidebar it must
      # be visible at all widths below lg (i.e. inline-flex, not hidden on <sm).
      toggle = toggle_button_html(html)

      assert toggle =~ "inline-flex"
      assert toggle =~ "lg:hidden"
      refute toggle =~ "sm:hidden"
    end

    test "toggle is hidden below sm when sidebar hamburger exists (app layout)" do
      html = render_component(&Navigation.main_navbar/1, show_hamburger: true)

      toggle = toggle_button_html(html)

      # When a sidebar hamburger already covers <640px, the navbar toggle
      # must defer to it below sm to avoid two menu affordances.
      assert toggle =~ "sm:hidden"
      assert toggle =~ "lg:hidden"
    end

    test "navbar menu toggle meets 44px minimum touch target" do
      html = render_component(&Navigation.main_navbar/1, show_hamburger: false)
      toggle = toggle_button_html(html)

      assert toggle =~ "min-w-[44px]"
      assert toggle =~ "min-h-[44px]"
    end
  end

  # Extracts the <button aria-controls="navbar-menu"> element so assertions
  # target the navbar menu toggle, not the sidebar hamburger.
  defp toggle_button_html(html) do
    case Regex.run(~r/<button[^>]*aria-controls="navbar-menu"[^>]*>/, html) do
      [match] -> match
      nil -> flunk("navbar-menu toggle button not found in rendered navbar")
    end
  end
end
