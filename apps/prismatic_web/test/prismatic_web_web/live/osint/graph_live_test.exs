defmodule PrismaticWeb.OSINT.GraphLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.OSINT.GraphLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.OSINT.GraphLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.OSINT.GraphLive, :render, 1)
    end
  end
end
