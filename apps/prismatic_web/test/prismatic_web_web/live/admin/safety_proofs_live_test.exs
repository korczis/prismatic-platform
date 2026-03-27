defmodule PrismaticWeb.Admin.SafetyProofsLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Admin.SafetyProofsLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(SafetyProofsLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(SafetyProofsLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(SafetyProofsLive, :render, 1)
    end
  end
end
