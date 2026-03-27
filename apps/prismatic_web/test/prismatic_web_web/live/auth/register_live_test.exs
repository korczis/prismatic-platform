defmodule PrismaticWeb.Auth.RegisterLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Auth.RegisterLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(RegisterLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(RegisterLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(RegisterLive, :render, 1)
    end
  end
end
