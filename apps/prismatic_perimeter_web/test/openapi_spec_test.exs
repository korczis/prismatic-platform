defmodule PrismaticPerimeterWeb.OpenApiSpecTest do
  use ExUnit.Case

  test "OpenAPI spec is valid and can be converted to JSON" do
    spec = PrismaticPerimeterWeb.ApiSpec.spec()

    # Convert to map (this should not raise)
    json_spec = OpenApiSpex.OpenApi.to_map(spec)

    # Verify basic structure
    assert json_spec.openapi == "3.0.0"
    assert json_spec.info.title == "Prismatic Perimeter EASM API"
    assert json_spec.info.version == "1.0.0"

    # Verify paths are included
    assert is_map(json_spec.paths)

    # Verify components are included
    assert is_map(json_spec.components)
    assert is_map(json_spec.components.schemas)
  end

  test "Security rating request schema is properly structured" do
    # Load the spec directly from the schema module
    schema = PrismaticPerimeterWeb.Schemas.SecurityRatingApi.SecurityRatingRequest.schema()

    # Verify basic structure
    assert schema.title == "SecurityRatingRequest"
    assert schema.type == :object

    # Check domain property
    domain_field = schema.properties.domain

    # Verify domain field uses format instead of pattern
    assert domain_field.format == :hostname
    refute Map.has_key?(domain_field, :pattern)
  end
end
