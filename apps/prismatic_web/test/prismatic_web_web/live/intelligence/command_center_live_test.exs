defmodule PrismaticWeb.Intelligence.CommandCenterLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Intelligence.CommandCenterLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(CommandCenterLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(CommandCenterLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(CommandCenterLive, :render, 1)
    end
  end
end
