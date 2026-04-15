defmodule PrismaticWeb.Components.DD.RiskConsole.FeedTest do
  @moduledoc """
  TACH-required per-module test for `RiskConsole.Feed`. Full rendering
  coverage lives in `risk_console_test.exs`.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.DD.RiskConsole.Feed

  test "module is loaded" do
    assert Code.ensure_loaded?(Feed)
  end

  test "components are exported" do
    assert function_exported?(Feed, :risk_feed, 1)
    assert function_exported?(Feed, :risk_event, 1)
  end
end
