defmodule PrismaticWeb.Admin.TraitsLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Admin.TraitsLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(TraitsLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(TraitsLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(TraitsLive, :render, 1)
    end
  end
end
