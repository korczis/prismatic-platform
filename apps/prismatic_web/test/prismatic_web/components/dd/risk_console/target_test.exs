defmodule PrismaticWeb.Components.DD.RiskConsole.TargetTest do
  @moduledoc """
  TACH-required per-module test for `RiskConsole.Target`. Full rendering
  coverage lives in `risk_console_test.exs`.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.RiskConsole.Target

  test "module is loaded" do
    assert Code.ensure_loaded?(Target)
  end

  test "components are exported" do
    assert function_exported?(Target, :target_banner, 1)
    assert function_exported?(Target, :status_pill, 1)
  end
end
