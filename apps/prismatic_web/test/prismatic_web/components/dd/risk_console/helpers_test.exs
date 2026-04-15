defmodule PrismaticWeb.Components.DD.RiskConsole.HelpersTest do
  @moduledoc """
  TACH-required per-module test for `RiskConsole.Helpers`.

  Full coverage lives in `risk_console_test.exs`; this file exists to
  satisfy the mirrored-path TACH requirement.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.RiskConsole.Helpers

  test "module is loaded" do
    assert Code.ensure_loaded?(Helpers)
  end

  test "every public helper is exported" do
    assert function_exported?(Helpers, :severity_text_class, 1)
    assert function_exported?(Helpers, :severity_bar_class, 1)
    assert function_exported?(Helpers, :severity_badge_class, 1)
    assert function_exported?(Helpers, :severity_label, 1)
    assert function_exported?(Helpers, :tint_ring_class, 1)
    assert function_exported?(Helpers, :tint_text_class, 1)
    assert function_exported?(Helpers, :trend_class, 1)
    assert function_exported?(Helpers, :trend_glyph, 1)
  end
end
