defmodule PrismaticWeb.Blog.ShowLiveTest do
  use PrismaticWeb.ConnCase, async: true

  describe "module exists" do
    test "module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Blog.ShowLive)
    end
  end
end
