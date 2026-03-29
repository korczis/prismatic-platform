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
