defmodule PrismaticWeb.IdeLive.InspectorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.IdeLive.Inspector)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.IdeLive.Inspector, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.IdeLive.Inspector, :render, 1)
    end
  end
end
