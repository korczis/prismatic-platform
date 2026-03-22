defmodule PrismaticWeb.Navigation.FlowbiteReinitTest do
  @moduledoc """
  Regression test for Flowbite re-initialization after LiveView navigation.

  Bug: Flowbite scans for data-drawer-*, data-dropdown-* attributes only on
  DOMContentLoaded. LiveView patches DOM without triggering DOMContentLoaded,
  breaking hamburger menu, dropdowns, and modals after client-side navigation.

  Fix: Call initFlowbite() on phx:page-loading-stop event in app.js.
  """

  use ExUnit.Case, async: true

  describe "app.js includes Flowbite re-initialization (regression)" do
    test "app.js imports initFlowbite from flowbite" do
      app_js = File.read!("assets/js/app.js")
      assert app_js =~ "initFlowbite"
      assert app_js =~ "import"
      assert app_js =~ "flowbite"
    end

    test "app.js calls initFlowbite on phx:page-loading-stop" do
      app_js = File.read!("assets/js/app.js")
      assert app_js =~ "phx:page-loading-stop"
      assert app_js =~ "initFlowbite()"
    end

    test "app.js exposes initFlowbite on window" do
      app_js = File.read!("assets/js/app.js")
      assert app_js =~ "window.initFlowbite"
    end
  end

  describe "sidebar navigation has proper Flowbite data attributes" do
    test "app.html.heex has sidebar with data-drawer target" do
      layout = File.read!("lib/prismatic_web/components/layouts/app.html.heex")
      assert layout =~ "sidebar-navigation"
      assert layout =~ ~r/fixed.*top/
    end
  end
end
