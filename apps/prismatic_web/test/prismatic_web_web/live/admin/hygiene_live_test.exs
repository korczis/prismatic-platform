defmodule PrismaticWeb.Admin.HygieneLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Admin.HygieneLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(HygieneLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(HygieneLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(HygieneLive, :render, 1)
    end
  end
end
