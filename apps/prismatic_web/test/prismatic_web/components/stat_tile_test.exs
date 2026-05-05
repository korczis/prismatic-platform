defmodule PrismaticWeb.Components.StatTileTest do
  @moduledoc false
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.Components.StatTile

  describe "stat_tile/1 — defaults" do
    test "renders link, label, value, and chevron" do
      html =
        render_component(&StatTile.stat_tile/1,
          label: "Cases",
          value: 42,
          navigate: "/dd/cases"
        )

      assert html =~ "Cases"
      assert html =~ "42"
      assert html =~ ~s(href="/dd/cases")
      assert html =~ "<svg"
      assert html =~ "text-white"
      assert html =~ "group-hover:text-blue-500"
    end
  end

  describe "stat_tile/1 — custom value color" do
    test "applies value_color and chevron_color" do
      html =
        render_component(&StatTile.stat_tile/1,
          label: "Active",
          value: 17,
          navigate: "/dd/cases?status=active",
          value_color: "text-green-600",
          chevron_color: "green-500"
        )

      assert html =~ "text-green-600"
      assert html =~ "group-hover:text-green-500"
      refute html =~ "text-white"
    end
  end

  describe "stat_tile/1 — value can be string or atom" do
    test "renders string value" do
      html =
        render_component(&StatTile.stat_tile/1,
          label: "Status",
          value: "active",
          navigate: "/x"
        )

      assert html =~ "active"
    end
  end
end
