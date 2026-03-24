defmodule PrismaticWeb.Labs.DataAnalysisLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Labs.DataAnalysisLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.Labs.DataAnalysisLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.Labs.DataAnalysisLive, :render, 1)
    end
  end
end
