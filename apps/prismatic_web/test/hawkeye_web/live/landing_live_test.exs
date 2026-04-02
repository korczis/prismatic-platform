defmodule HawkeyeWeb.LandingLiveTest do
  use PrismaticWeb.ConnCase, async: true

  describe "module exists" do
    test "module is loaded" do
      assert Code.ensure_loaded?(HawkeyeWeb.LandingLive)
    end
  end
end
