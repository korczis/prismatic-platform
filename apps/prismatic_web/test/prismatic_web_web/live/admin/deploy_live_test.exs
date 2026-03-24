defmodule PrismaticWeb.Admin.DeployLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Admin.DeployLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.Admin.DeployLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.Admin.DeployLive, :render, 1)
    end
  end
end
