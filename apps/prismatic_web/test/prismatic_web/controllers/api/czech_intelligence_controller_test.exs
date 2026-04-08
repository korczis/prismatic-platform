defmodule PrismaticWeb.Api.CzechIntelligenceControllerTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Api.CzechIntelligenceController

  describe "module structure" do
    test "exports search/2" do
      assert function_exported?(CzechIntelligenceController, :search, 2)
    end

    test "exports get_entity/2" do
      assert function_exported?(CzechIntelligenceController, :get_entity, 2)
    end

    test "has OpenApiSpex operations" do
      assert function_exported?(CzechIntelligenceController, :open_api_operation, 1)
    end
  end
end
