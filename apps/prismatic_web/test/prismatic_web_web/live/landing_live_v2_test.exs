defmodule PrismaticWeb.LandingLiveV2Test do
  @moduledoc false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.LandingLiveV2)
    end
  end
end
