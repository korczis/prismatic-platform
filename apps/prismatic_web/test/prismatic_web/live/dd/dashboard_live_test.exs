defmodule PrismaticWeb.DD.DashboardLiveTest do
  @moduledoc """
  Tests for DD Dashboard LiveView.
  TACH: Test coverage for apps/prismatic_web/lib/prismatic_web/live/dd/dashboard_live.ex
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.DashboardLive

  test "module is compiled and available" do
    assert Code.ensure_loaded?(DashboardLive)
  end

  test "module implements LiveView callbacks" do
    exports = DashboardLive.__info__(:functions)
    assert {:mount, 3} in exports
    assert {:render, 1} in exports
  end
end
