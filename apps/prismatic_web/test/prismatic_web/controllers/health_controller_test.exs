defmodule PrismaticWeb.HealthControllerTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.HealthController

  describe "module structure" do
    test "exports health/2" do
      assert function_exported?(HealthController, :health, 2)
    end

    test "exports index/2" do
      assert function_exported?(HealthController, :index, 2)
    end

    test "exports live/2" do
      assert function_exported?(HealthController, :live, 2)
    end

    test "exports ready/2" do
      assert function_exported?(HealthController, :ready, 2)
    end

    test "has OpenApiSpex operations" do
      assert function_exported?(HealthController, :open_api_operation, 1)
    end
  end
end
