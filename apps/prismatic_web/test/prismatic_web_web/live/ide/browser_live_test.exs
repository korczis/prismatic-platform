defmodule PrismaticWeb.IdeLive.BrowserTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.IdeLive.Browser

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(Browser)
    end

    test "has mount/3 callback" do
      assert function_exported?(Browser, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(Browser, :render, 1)
    end
  end
end
