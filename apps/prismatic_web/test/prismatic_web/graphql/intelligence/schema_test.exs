defmodule PrismaticWeb.GraphQL.Intelligence.SchemaTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.GraphQL.Intelligence.Schema

  describe "schema/0" do
    test "returns a complete schema definition" do
      schema = Schema.schema()

      assert Map.has_key?(schema, :types)
      assert Map.has_key?(schema, :queries)
      assert Map.has_key?(schema, :mutations)
      assert Map.has_key?(schema, :subscriptions)
      assert Map.has_key?(schema, :scalars)
      assert Map.has_key?(schema, :description)
    end

    test "includes types from Types module" do
      schema = Schema.schema()
      assert is_list(schema.types)
      assert length(schema.types) > 0
    end

    test "includes all query definitions" do
      schema = Schema.schema()
      query_names = Enum.map(schema.queries, & &1.name)

      expected_queries = [
        "intelligenceOverview",
        "qualityPredictions",
        "qualityPrediction",
        "predictionDashboard",
        "alertStatus",
        "currentFeatures",
        "modelStatus",
        "predictionHistory",
        "qualityGuardianStatus",
        "qualityDashboard",
        "trendAnalysis",
        "domainHealth",
        "healingStatus",
        "healthStatus",
        "healingHistory",
        "pendingIssues",
        "failureEngineStatus",
        "failurePatterns",
        "failurePredictions",
        "anomalies",
        "failureHistory"
      ]

      for query <- expected_queries do
        assert query in query_names, "Missing query: #{query}"
      end
    end

    test "includes subscription definitions" do
      schema = Schema.schema()
      assert is_list(schema.subscriptions)
      assert length(schema.subscriptions) > 0

      sub_names = Enum.map(schema.subscriptions, & &1.name)
      assert "predictionUpdated" in sub_names
      assert "alertLevelChanged" in sub_names
      assert "intelligenceHeartbeat" in sub_names
    end

    test "includes custom scalar definitions" do
      schema = Schema.schema()
      scalar_names = Enum.map(schema.scalars, & &1.name)

      assert "DateTime" in scalar_names
      assert "JSON" in scalar_names
    end

    test "mutations list is empty (read-only API)" do
      schema = Schema.schema()
      assert schema.mutations == []
    end
  end

  describe "to_sdl/0" do
    test "generates valid SDL string" do
      sdl = Schema.to_sdl()

      assert is_binary(sdl)
      assert String.length(sdl) > 0
    end

    test "SDL contains type definitions" do
      sdl = Schema.to_sdl()

      assert sdl =~ "type QualityPrediction"
      assert sdl =~ "type IntelligenceOverview"
      assert sdl =~ "type HealingStatus"
      assert sdl =~ "type FailurePattern"
    end

    test "SDL contains enum definitions" do
      sdl = Schema.to_sdl()

      assert sdl =~ "enum PredictionHorizon"
      assert sdl =~ "enum AlertLevel"
      assert sdl =~ "enum HealthLevel"
    end

    test "SDL contains query type" do
      sdl = Schema.to_sdl()

      assert sdl =~ "type Query"
      assert sdl =~ "intelligenceOverview"
      assert sdl =~ "qualityPredictions"
    end

    test "SDL contains subscription type" do
      sdl = Schema.to_sdl()

      assert sdl =~ "type Subscription"
      assert sdl =~ "predictionUpdated"
    end

    test "SDL contains scalar definitions" do
      sdl = Schema.to_sdl()

      assert sdl =~ "scalar DateTime"
      assert sdl =~ "scalar JSON"
    end
  end

  describe "resolve_query/3" do
    test "returns error for unknown field" do
      result = Schema.resolve_query("nonExistentField", %{}, %{})
      assert {:error, "Unknown query field: nonExistentField"} = result
    end

    test "returns a resolver function for known fields" do
      resolver = Schema.resolver_for_query("intelligenceOverview")
      assert is_function(resolver, 3)
    end

    test "returns nil for unknown query name" do
      assert Schema.resolver_for_query("unknown") == nil
    end

    test "has resolvers for all defined queries" do
      schema = Schema.schema()

      for query <- schema.queries do
        resolver = Schema.resolver_for_query(query.name)
        assert is_function(resolver, 3), "Missing resolver for query: #{query.name}"
      end
    end
  end

  describe "query definitions structure" do
    test "all queries have required fields" do
      schema = Schema.schema()

      for query <- schema.queries do
        assert Map.has_key?(query, :name), "Query missing :name"
        assert Map.has_key?(query, :type), "Query #{query.name} missing :type"
        assert Map.has_key?(query, :description), "Query #{query.name} missing :description"
        assert Map.has_key?(query, :args), "Query #{query.name} missing :args"
        assert is_list(query.args), "Query #{query.name} :args should be a list"
      end
    end

    test "qualityPrediction query requires horizon argument" do
      schema = Schema.schema()
      query = Enum.find(schema.queries, &(&1.name == "qualityPrediction"))

      assert query != nil
      assert length(query.args) == 1

      horizon_arg = List.first(query.args)
      assert horizon_arg.name == "horizon"
      assert horizon_arg.type == {:non_null, :string}
    end

    test "failurePredictions query accepts optional component argument" do
      schema = Schema.schema()
      query = Enum.find(schema.queries, &(&1.name == "failurePredictions"))

      assert query != nil
      assert length(query.args) == 1

      component_arg = List.first(query.args)
      assert component_arg.name == "component"
      assert component_arg.type == :string
    end

    test "predictionHistory query accepts limit and horizon arguments" do
      schema = Schema.schema()
      query = Enum.find(schema.queries, &(&1.name == "predictionHistory"))

      assert query != nil
      assert length(query.args) == 2

      arg_names = Enum.map(query.args, & &1.name)
      assert "limit" in arg_names
      assert "horizon" in arg_names
    end
  end
end
