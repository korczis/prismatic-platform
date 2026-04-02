defmodule PrismaticWeb.ExecutiveDetailLiveTest do
  use PrismaticWeb.ConnCase, async: true

  describe "module exists" do
    test "module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.ExecutiveDetailLive)
    end
  end
end
