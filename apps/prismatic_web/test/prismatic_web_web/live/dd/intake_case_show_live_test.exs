defmodule PrismaticWeb.DD.IntakeCaseShowLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.DD.IntakeCaseShowLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.DD.IntakeCaseShowLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.DD.IntakeCaseShowLive, :render, 1)
    end
  end
end
