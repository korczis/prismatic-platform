defmodule PrismaticWeb.ApiSpecTest do
  @moduledoc """
  Tests for PrismaticWeb.ApiSpec.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.ApiSpec

  describe "spec/0" do
    test "returns a valid OpenApi struct" do
      spec = ApiSpec.spec()

      assert %OpenApiSpex.OpenApi{} = spec
      assert spec.info.title == "Prismatic Platform API"
      assert is_binary(spec.info.version)
    end

    test "contains expected tags" do
      spec = ApiSpec.spec()

      tag_names = Enum.map(spec.tags, & &1.name)

      assert "MCP" in tag_names
      assert "OSINT" in tag_names
      assert "System" in tag_names
      assert "CER" in tag_names
    end

    test "defines security schemes" do
      spec = ApiSpec.spec()

      assert Map.has_key?(spec.components.securitySchemes, "ApiToken")
      assert Map.has_key?(spec.components.securitySchemes, "JWT")
      assert Map.has_key?(spec.components.securitySchemes, "CerApiKey")
    end

    test "defines common error schema" do
      spec = ApiSpec.spec()

      assert Map.has_key?(spec.components.schemas, "Error")
      assert Map.has_key?(spec.components.schemas, "HealthCheck")
    end
  end
end
