defmodule PrismaticWeb.Admin.TraitsLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Admin.TraitsLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.Admin.TraitsLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.Admin.TraitsLive, :render, 1)
    end
  end
end
