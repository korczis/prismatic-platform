defmodule PrismaticWeb.Components.DD.RiskConsole.MetricsTest do
  @moduledoc """
  TACH-required per-module test for `RiskConsole.Metrics`. Full rendering
  coverage lives in `risk_console_test.exs`.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.RiskConsole.Metrics

  test "module is loaded" do
    assert Code.ensure_loaded?(Metrics)
  end

  test "components are exported" do
    assert function_exported?(Metrics, :metric_card, 1)
    assert function_exported?(Metrics, :metric_bar, 1)
  end
end
