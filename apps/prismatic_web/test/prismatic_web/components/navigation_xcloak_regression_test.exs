defmodule PrismaticWeb.Components.NavigationXcloakRegressionTest do
  use ExUnit.Case, async: true

  @source_path "lib/prismatic_web/components/navigation.ex"

  describe "navbar mobile menu x-cloak (Iter 15 FOUC fix)" do
    # Bug: After Iter 6 chrome restore (commit 65b336cd98) replaced x-show
    # with class-binding to fix x-show overriding lg:!flex on desktop,
    # x-cloak attribute was dropped. Without x-cloak, the navbar mobile
    # menu briefly displays before Alpine.js initializes, causing FOUC
    # (Flash of Unstyled Content) on slow networks.

    test "navbar-menu div has x-cloak attribute (prevents FOUC before Alpine init)" do
      source = File.read!(@source_path)

      # Find the navbar-menu div block (id="navbar-menu") and verify x-cloak present
      navbar_section =
        source
        |> String.split(~s(id="navbar-menu"))
        |> Enum.at(0)
        |> String.split("<div")
        |> List.last()

      assert navbar_section =~ "x-cloak",
             "navbar-menu div must have x-cloak attribute to prevent FOUC during Alpine init"

      assert navbar_section =~ ~s(x-bind:class="mobileMenuOpen),
             "navbar-menu must use x-bind:class (not x-show) to avoid lg:!flex override"
    end
  end
end
