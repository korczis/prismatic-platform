defmodule PrismaticWeb.Academy.IntegrationLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Academy.IntegrationLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(IntegrationLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(IntegrationLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(IntegrationLive, :render, 1)
    end
  end
end
