defmodule PrismaticWeb.Dev.ConsoleLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Dev.ConsoleLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(ConsoleLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(ConsoleLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(ConsoleLive, :render, 1)
    end
  end
end
