defmodule PrismaticWeb.Academy.P5DemoLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Academy.P5DemoLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.Academy.P5DemoLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.Academy.P5DemoLive, :render, 1)
    end
  end
end
