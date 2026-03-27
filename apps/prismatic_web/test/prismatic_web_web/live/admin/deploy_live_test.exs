defmodule PrismaticWeb.Admin.DeployLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Admin.DeployLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(DeployLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(DeployLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(DeployLive, :render, 1)
    end
  end
end
