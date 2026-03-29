defmodule PrismaticWeb.DD.Dataroom.OverviewLiveTest do
  @moduledoc """
  Tests for DD Dataroom Overview LiveView.
  TACH: Test coverage for apps/prismatic_web/lib/prismatic_web/live/dd/dataroom/overview_live.ex
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.Dataroom.OverviewLive

  test "module is compiled and available" do
    assert Code.ensure_loaded?(OverviewLive)
  end

  test "module implements LiveView callbacks" do
    exports = OverviewLive.__info__(:functions)
    assert {:mount, 3} in exports
    assert {:render, 1} in exports
    assert {:handle_event, 3} in exports
  end
end
