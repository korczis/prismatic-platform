defmodule PrismaticWeb.Admin.LlmPvmReplLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Admin.LlmPvmReplLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(LlmPvmReplLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(LlmPvmReplLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(LlmPvmReplLive, :render, 1)
    end
  end
end
