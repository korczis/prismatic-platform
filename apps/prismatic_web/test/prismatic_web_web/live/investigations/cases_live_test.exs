defmodule PrismaticWeb.Investigations.CasesLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Investigations.CasesLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(CasesLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(CasesLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(CasesLive, :render, 1)
    end
  end
end
