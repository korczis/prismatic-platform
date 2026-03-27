defmodule PrismaticWeb.Admin.QualityGatesLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Admin.QualityGatesLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(QualityGatesLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(QualityGatesLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(QualityGatesLive, :render, 1)
    end
  end
end
