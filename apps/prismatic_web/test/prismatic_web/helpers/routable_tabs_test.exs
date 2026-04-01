defmodule PrismaticWeb.Helpers.RoutableTabsTest do
  @moduledoc """
  Tests for RoutableTabs helper functions.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Helpers.RoutableTabs

  describe "extract_tab/4" do
    test "returns tab when valid" do
      assert RoutableTabs.extract_tab(
               %{"tab" => "overview"},
               ~w(overview details settings),
               "overview"
             ) == "overview"
    end

    test "returns default for invalid tab" do
      assert RoutableTabs.extract_tab(
               %{"tab" => "malicious"},
               ~w(overview details settings),
               "overview"
             ) == "overview"
    end

    test "returns default when param missing" do
      assert RoutableTabs.extract_tab(
               %{},
               ~w(overview details settings),
               "overview"
             ) == "overview"
    end

    test "supports custom param name" do
      assert RoutableTabs.extract_tab(
               %{"section" => "details"},
               ~w(overview details settings),
               "overview",
               "section"
             ) == "details"
    end

    test "returns default for empty string tab" do
      assert RoutableTabs.extract_tab(
               %{"tab" => ""},
               ~w(overview details settings),
               "overview"
             ) == "overview"
    end
  end

  describe "tab_path/3" do
    test "builds path with default tab param" do
      assert RoutableTabs.tab_path("/hub/my-page", "details") ==
               "/hub/my-page?tab=details"
    end

    test "builds path with custom param name" do
      assert RoutableTabs.tab_path("/hub/my-page", "details", "section") ==
               "/hub/my-page?section=details"
    end

    test "handles root path" do
      assert RoutableTabs.tab_path("/", "overview") == "/?tab=overview"
    end
  end
end
