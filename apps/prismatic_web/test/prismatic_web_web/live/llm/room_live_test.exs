defmodule PrismaticWeb.LLM.RoomLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.LLM.RoomLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(RoomLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(RoomLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(RoomLive, :render, 1)
    end
  end
end
