defmodule PrismaticWeb.Crawler.IdnerCzLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Crawler.IdnerCzLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(IdnerCzLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(IdnerCzLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(IdnerCzLive, :render, 1)
    end
  end
end
