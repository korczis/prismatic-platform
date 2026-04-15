defmodule PrismaticWeb.Components.DD.RiskConsole.HeaderTest do
  @moduledoc """
  TACH-required per-module test for `RiskConsole.Header`. Full rendering
  coverage lives in `risk_console_test.exs`.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.RiskConsole.Header

  test "module is loaded" do
    assert Code.ensure_loaded?(Header)
  end

  test "components are exported" do
    assert function_exported?(Header, :console_header, 1)
    assert function_exported?(Header, :tagline_bar, 1)
  end
end
