defmodule PrismaticWeb.Components.DD.RiskConsole.DimensionsTest do
  @moduledoc """
  TACH-required per-module test for `RiskConsole.Dimensions`. Full
  rendering coverage lives in `risk_console_test.exs`.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.RiskConsole.Dimensions

  test "module is loaded" do
    assert Code.ensure_loaded?(Dimensions)
  end

  test "components are exported" do
    assert function_exported?(Dimensions, :dimension_card, 1)
    assert function_exported?(Dimensions, :dimension_grid, 1)
  end
end
