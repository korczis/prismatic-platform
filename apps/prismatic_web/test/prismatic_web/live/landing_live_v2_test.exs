defmodule PrismaticWeb.LandingLiveV2Test do
  use PrismaticWeb.ConnCase, async: true

  describe "module exists" do
    test "module is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.LandingLiveV2)
    end
  end
end
