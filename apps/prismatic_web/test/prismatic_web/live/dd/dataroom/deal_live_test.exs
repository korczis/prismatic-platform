defmodule PrismaticWeb.DD.Dataroom.DealLiveTest do
  @moduledoc """
  Tests for DD Dataroom Deal Detail LiveView.
  TACH: Test coverage for apps/prismatic_web/lib/prismatic_web/live/dd/dataroom/deal_live.ex
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.Dataroom.DealLive

  test "module is compiled and available" do
    assert Code.ensure_loaded?(DealLive)
  end

  test "module implements LiveView callbacks" do
    exports = DealLive.__info__(:functions)
    assert {:mount, 3} in exports
    assert {:render, 1} in exports
    assert {:handle_params, 3} in exports
    assert {:handle_event, 3} in exports
    assert {:handle_info, 2} in exports
  end
end
