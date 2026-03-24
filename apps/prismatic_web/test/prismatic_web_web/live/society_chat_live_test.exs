defmodule PrismaticWeb.SocietyChatLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.SocietyChatLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.SocietyChatLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.SocietyChatLive, :render, 1)
    end
  end
end
