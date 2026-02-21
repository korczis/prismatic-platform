defmodule PrismaticPerimeterWeb.ApiSpecTest do
  use PrismaticPerimeterWeb.ConnCase, async: true

  alias PrismaticPerimeterWeb.ApiSpec

  describe "OpenAPI spec" do
    test "generates valid spec" do
      spec = ApiSpec.spec()

      assert spec.info.title == "Prismatic Perimeter EASM API"
      assert spec.info.version == "1.0.0"

      # Check that schemas are present
      assert Map.has_key?(spec.components.schemas, "ErrorResponse")
      assert Map.has_key?(spec.components.schemas, "SecurityRatingRequest")
      assert Map.has_key?(spec.components.schemas, "SecurityRatingResponse")

      # Check that paths are generated
      assert is_map(spec.paths)
      assert map_size(spec.paths) > 0
    end

    test "spec can be serialized to JSON" do
      spec = ApiSpec.spec()

      # This should not raise
      assert {:ok, json} = Jason.encode(spec)
      assert is_binary(json)
    end
  end
end
