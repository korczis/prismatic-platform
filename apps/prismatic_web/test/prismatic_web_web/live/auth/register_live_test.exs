defmodule PrismaticWeb.Auth.RegisterLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Auth.RegisterLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.Auth.RegisterLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.Auth.RegisterLive, :render, 1)
    end
  end
end
