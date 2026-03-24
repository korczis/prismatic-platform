defmodule PrismaticWeb.ChangelogLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.ChangelogLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.ChangelogLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.ChangelogLive, :render, 1)
    end
  end
end
