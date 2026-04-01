defmodule PrismaticWeb.GraphQL.Intelligence.TypesTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.GraphQL.Intelligence.Types

  describe "schema_definitions/0" do
    test "returns a non-empty list of type definitions" do
      definitions = Types.schema_definitions()
      assert is_list(definitions)
      refute Enum.empty?(definitions)
    end

    test "includes all expected enum types" do
      definitions = Types.schema_definitions()
      enum_names = definitions |> Enum.filter(&(&1.kind == :enum)) |> Enum.map(& &1.name)

      assert "PredictionHorizon" in enum_names
      assert "AlertLevel" in enum_names
      assert "TrendDirection" in enum_names
      assert "EnforcementLevel" in enum_names
      assert "HealthLevel" in enum_names
      assert "HealingMode" in enum_names
      assert "SeverityLevel" in enum_names
      assert "FailureCategory" in enum_names
    end

    test "includes all expected object types" do
      definitions = Types.schema_definitions()
      object_names = definitions |> Enum.filter(&(&1.kind == :object)) |> Enum.map(& &1.name)

      expected_types = [
        "ConfidenceInterval",
        "Recommendation",
        "QualityPrediction",
        "FeatureSet",
        "ModelStatus",
        "PredictionDashboard",
        "PredictiveAlert",
        "QualityGuardianStatus",
        "QualityDashboardMetrics",
        "TrendAnalysis",
        "ComponentHealth",
        "HealingEvent",
        "HealingStatus",
        "FailurePattern",
        "FailurePrediction",
        "Anomaly",
        "FailureEngineStatus",
        "IntelligenceOverview"
      ]

      for type <- expected_types do
        assert type in object_names, "Missing object type: #{type}"
      end
    end

    test "all object types have non-empty fields" do
      definitions = Types.schema_definitions()

      definitions
      |> Enum.filter(&(&1.kind == :object))
      |> Enum.each(fn type_def ->
        assert is_list(type_def.fields), "#{type_def.name} fields should be a list"
        assert not Enum.empty?(type_def.fields), "#{type_def.name} should have at least one field"
      end)
    end

    test "all enum types have non-empty values" do
      definitions = Types.schema_definitions()

      definitions
      |> Enum.filter(&(&1.kind == :enum))
      |> Enum.each(fn enum_def ->
        assert is_list(enum_def.values), "#{enum_def.name} values should be a list"
        assert not Enum.empty?(enum_def.values), "#{enum_def.name} should have at least one value"
      end)
    end

    test "all definitions have descriptions" do
      definitions = Types.schema_definitions()

      Enum.each(definitions, fn def ->
        assert is_binary(def.description), "#{def.name} should have a string description"
        assert String.length(def.description) > 0, "#{def.name} description should not be empty"
      end)
    end

    test "all fields have name, type, and description" do
      definitions = Types.schema_definitions()

      definitions
      |> Enum.filter(&(&1.kind == :object))
      |> Enum.each(fn type_def ->
        Enum.each(type_def.fields, fn field ->
          assert Map.has_key?(field, :name), "Field in #{type_def.name} missing :name"
          assert Map.has_key?(field, :type), "Field #{field.name} in #{type_def.name} missing :type"

          assert Map.has_key?(field, :description),
                 "Field #{field.name} in #{type_def.name} missing :description"
        end)
      end)
    end
  end

  describe "enum_type/3" do
    test "creates a valid enum type definition" do
      result = Types.enum_type("TestEnum", ~w(A B C), "Test enum")

      assert result.kind == :enum
      assert result.name == "TestEnum"
      assert result.values == ["A", "B", "C"]
      assert result.description == "Test enum"
    end
  end

  describe "object_type/3" do
    test "creates a valid object type definition" do
      fields = [Types.field("name", :string, "A name field")]
      result = Types.object_type("TestObject", fields, "Test object")

      assert result.kind == :object
      assert result.name == "TestObject"
      assert length(result.fields) == 1
      assert result.description == "Test object"
    end
  end

  describe "field/3" do
    test "creates a valid field definition" do
      result = Types.field("testField", :string, "A test field")

      assert result.name == "testField"
      assert result.type == :string
      assert result.description == "A test field"
    end

    test "supports complex types" do
      result = Types.field("items", {:list, {:object, "Item"}}, "List of items")

      assert result.type == {:list, {:object, "Item"}}
    end

    test "supports non-null types" do
      result = Types.field("id", {:non_null, :id}, "Required ID")

      assert result.type == {:non_null, :id}
    end
  end
end
