defmodule PrismaticWeb.DD.Dataroom.DocumentsLiveTest do
  @moduledoc """
  Tests for DD Dataroom Documents LiveView.
  TACH: Test coverage for apps/prismatic_web/lib/prismatic_web/live/dd/dataroom/documents_live.ex
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.Dataroom.DocumentsLive

  test "module is compiled and available" do
    assert Code.ensure_loaded?(DocumentsLive)
  end

  test "module implements LiveView callbacks" do
    exports = DocumentsLive.__info__(:functions)
    assert {:mount, 3} in exports
    assert {:render, 1} in exports
    assert {:handle_params, 3} in exports
    assert {:handle_event, 3} in exports
    assert {:handle_info, 2} in exports
  end
end
