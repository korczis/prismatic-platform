defmodule PrismaticWeb.Blog.IndexLiveTest do
  use PrismaticWeb.ConnCase, async: true

  describe "module exists" do
    test "module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Blog.IndexLive)
    end
  end
end
