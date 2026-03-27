defmodule PrismaticWeb.Hawkeye.SessionReplayLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Hawkeye.SessionReplayLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(SessionReplayLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(SessionReplayLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(SessionReplayLive, :render, 1)
    end
  end
end
