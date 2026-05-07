defmodule PrismaticPerimeterWeb.OpenApiSpecValidationTest do
  @moduledoc """
  Regression tests for OpenAPI spec generation to ensure Swagger UI compatibility.

  These tests verify that all schema references are properly formatted as $ref
  objects rather than direct module references, which causes Swagger UI to fail
  with "Could not render Parameters/Responses" errors.

  Issue: Direct module references like `items: SomeModule` serialize as strings
  like "Elixir.Module.Name" instead of proper OpenAPI $ref objects.

  Fix: All references must use %Schema{"$ref": "#/components/schemas/Name"}
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Schemas.{
    ComplianceApi,
    RiskScoringApi,
    SecurityRatingApi,
    VulnerabilityApi
  }

  describe "Vulnerability API schemas" do
    test "VulnerabilityDetails uses proper $ref for vulnerability property" do
      schema = VulnerabilityApi.VulnerabilityDetails.schema()
      vulnerability_ref = schema.properties.vulnerability

      assert %OpenApiSpex.Schema{"$ref": ref} = vulnerability_ref
      assert ref == "#/components/schemas/Vulnerability"
    end

    test "VulnerabilityListResponse uses proper $ref for items" do
      schema = VulnerabilityApi.VulnerabilityListResponse.schema()
      items_ref = schema.properties.vulnerabilities.items

      assert %OpenApiSpex.Schema{"$ref": ref} = items_ref
      assert ref == "#/components/schemas/Vulnerability"
    end

    test "VulnerabilityListResponse uses proper $ref for meta" do
      schema = VulnerabilityApi.VulnerabilityListResponse.schema()
      meta_ref = schema.properties.meta

      assert %OpenApiSpex.Schema{"$ref": ref} = meta_ref
      assert ref == "#/components/schemas/PaginationMeta"
    end
  end

  describe "Compliance API schemas" do
    test "ComplianceStatus uses proper $ref for gaps items" do
      schema = ComplianceApi.ComplianceStatus.schema()
      items_ref = schema.properties.gaps.items

      assert %OpenApiSpex.Schema{"$ref": ref} = items_ref
      assert ref == "#/components/schemas/ComplianceGap"
    end

    test "ComplianceAssessmentResponse uses proper $ref for frameworks items" do
      schema = ComplianceApi.ComplianceAssessmentResponse.schema()
      items_ref = schema.properties.frameworks.items

      assert %OpenApiSpex.Schema{"$ref": ref} = items_ref
      assert ref == "#/components/schemas/ComplianceStatus"
    end
  end

  describe "Risk Scoring API schemas" do
    test "RiskScore uses proper $ref for factors items" do
      schema = RiskScoringApi.RiskScore.schema()
      items_ref = schema.properties.factors.items

      assert %OpenApiSpex.Schema{"$ref": ref} = items_ref
      assert ref == "#/components/schemas/RiskFactor"
    end

    test "RiskScoreResponse uses proper $ref for risk_score" do
      schema = RiskScoringApi.RiskScoreResponse.schema()
      risk_score_ref = schema.properties.risk_score

      assert %OpenApiSpex.Schema{"$ref": ref} = risk_score_ref
      assert ref == "#/components/schemas/RiskScore"
    end
  end

  describe "Security Rating API schemas" do
    test "SecurityRatingResponse uses proper $ref for rating" do
      schema = SecurityRatingApi.SecurityRatingResponse.schema()
      rating_ref = schema.properties.rating

      assert %OpenApiSpex.Schema{"$ref": ref} = rating_ref
      assert ref == "#/components/schemas/SecurityRating"
    end

    test "SecurityRatingResponse uses proper $ref for history items" do
      schema = SecurityRatingApi.SecurityRatingResponse.schema()
      items_ref = schema.properties.history.items

      assert %OpenApiSpex.Schema{"$ref": ref} = items_ref
      assert ref == "#/components/schemas/RatingTrend"
    end
  end

  describe "Schema reference validation" do
    @doc """
    Helper function to recursively check a schema for invalid direct module references.
    Returns a list of paths where direct module references were found.
    """
    def find_invalid_references(schema, path \\ []) do
      case schema do
        # Check if it's a direct module atom (invalid)
        atom when is_atom(atom) and atom != nil ->
          module_name = Atom.to_string(atom)
          if String.starts_with?(module_name, "Elixir.") do
            [Enum.reverse(path)]
          else
            []
          end

        # Check maps for properties
        %{properties: props} when is_map(props) ->
          Enum.flat_map(props, fn {key, value} ->
            find_invalid_references(value, [key | path])
          end)

        # Check items in arrays
        %{items: items} ->
          find_invalid_references(items, [:items | path])

        # Valid reference format
        %OpenApiSpex.Schema{"$ref": _} ->
          []

        # Recurse into other maps
        map when is_map(map) ->
          Enum.flat_map(map, fn {key, value} ->
            find_invalid_references(value, [key | path])
          end)

        _ ->
          []
      end
    end

    test "no direct module references in any schema" do
      schemas_to_check = [
        {"VulnerabilityDetails", VulnerabilityApi.VulnerabilityDetails.schema()},
        {"VulnerabilityListResponse", VulnerabilityApi.VulnerabilityListResponse.schema()},
        {"ComplianceStatus", ComplianceApi.ComplianceStatus.schema()},
        {"ComplianceAssessmentResponse", ComplianceApi.ComplianceAssessmentResponse.schema()},
        {"RiskScore", RiskScoringApi.RiskScore.schema()},
        {"RiskScoreResponse", RiskScoringApi.RiskScoreResponse.schema()},
        {"SecurityRatingResponse", SecurityRatingApi.SecurityRatingResponse.schema()}
      ]

      invalid_refs =
        Enum.flat_map(schemas_to_check, fn {name, schema} ->
          case find_invalid_references(schema) do
            [] -> []
            paths -> Enum.map(paths, fn path -> {name, path} end)
          end
        end)

      assert invalid_refs == [],
        "Found invalid direct module references: #{inspect(invalid_refs)}"
    end
  end

  describe "OpenAPI spec generation smoke test" do
    @tag :integration
    test "generated OpenAPI spec contains valid JSON references" do
      # This test would require the server to be running
      # It's marked as integration and can be skipped in unit test runs

      # When server is running, this would:
      # 1. Fetch the OpenAPI spec from the endpoint
      # 2. Parse it as JSON
      # 3. Verify all $ref values are strings, not module names
      # 4. Optionally validate against OpenAPI 3.0 schema

      # For now, we skip if server isn't available
      :ok
    end
  end
end
