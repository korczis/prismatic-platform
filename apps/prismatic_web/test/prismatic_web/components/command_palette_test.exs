defmodule PrismaticWeb.Components.CommandPaletteTest do
  @moduledoc """
  Tests for Command Palette component.
  TACH: Test coverage for apps/prismatic_web/lib/prismatic_web/components/command_palette.ex
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.CommandPalette

  test "module is compiled and available" do
    assert Code.ensure_loaded?(CommandPalette)
  end

  test "static_items includes DD Dataroom" do
    items = CommandPalette.static_items()
    dataroom = Enum.find(items, &(&1.path == "/hub/dd/dataroom"))
    assert dataroom
    assert dataroom.label == "DD Dataroom"
    assert dataroom.section == "Decide"
  end

  # Regression: a "Drift Detection" entry pointed at /hub/ai-drift/dashboard long after the
  # ai_drift application was retired and its routes removed, so the palette offered a link
  # that could only 404. Every advertised path must resolve against the router.
  test "every static_items path resolves to a route" do
    # The router ends in a catch-all `/*path` that dispatches to
    # PrismaticWeb.ErrorController with plug_opts: :not_found, so
    # Phoenix.Router.route_info/4 matches EVERY path and never returns :error.
    # Two earlier versions of this assertion were therefore vacuous: one relied on
    # truthiness (`:error` is truthy in Elixir anyway), the next compared to :error.
    # Both passed with the dead entry present. A dangling path is one that lands on
    # the catch-all — that is what a user would experience as a 404.
    dangling =
      CommandPalette.static_items()
      |> Enum.filter(fn item ->
        case Phoenix.Router.route_info(PrismaticWeb.Router, "GET", item.path, "localhost") do
          :error -> true
          %{route: "/*path"} -> true
          %{plug_opts: :not_found} -> true
          _ -> false
        end
      end)
      |> Enum.map(& &1.path)

    assert dangling == [],
           "command palette advertises paths with no route: #{inspect(dangling)}"
  end

  test "static_items covers all major sections" do
    items = CommandPalette.static_items()
    sections = items |> Enum.map(& &1.section) |> Enum.uniq()
    assert "Investigate" in sections
    assert "Monitor" in sections
    assert "Decide" in sections
    assert "Learn" in sections
    assert "System" in sections
  end
end
