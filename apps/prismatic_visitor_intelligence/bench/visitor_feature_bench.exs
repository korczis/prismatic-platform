# Benchee benchmarks for VisitorFeature schema operations
#
# Run with: mix run apps/prismatic_visitor_intelligence/bench/visitor_feature_bench.exs
#
# Performance targets:
# - Schema creation: <1ms
# - Changeset validation: <2ms
# - Intent score calculation: <0.5ms
# - Batch operations (100 records): <50ms

alias PrismaticVisitorIntelligence.Schemas.VisitorFeature

# Sample data generators
defmodule BenchData do
  def random_session_id, do: Ecto.UUID.generate()

  def random_features do
    %{
      viewed_pricing: Enum.random([true, false]),
      viewed_demo: Enum.random([true, false]),
      viewed_enterprise: Enum.random([true, false]),
      viewed_security: Enum.random([true, false]),
      viewed_api_docs: Enum.random([true, false]),
      viewed_case_studies: Enum.random([true, false]),
      viewed_integrations: Enum.random([true, false]),
      viewed_about: Enum.random([true, false]),
      viewed_careers: Enum.random([true, false]),
      viewed_blog: Enum.random([true, false]),
      viewed_support: Enum.random([true, false]),
      viewed_contact: Enum.random([true, false]),
      pages_viewed: :rand.uniform(50),
      time_on_site_seconds: :rand.uniform(3600),
      depth_score: :rand.uniform() |> Float.round(2),
      return_visitor: Enum.random([true, false]),
      scroll_depth_avg: :rand.uniform() |> Float.round(2),
      business_hours_visit: Enum.random([true, false]),
      weekday_visit: Enum.random([true, false]),
      time_of_day: Enum.random(~w(morning afternoon evening night)),
      company_size: Enum.random(~w(small medium large enterprise)),
      company_industry: Enum.random(["Technology", "Finance", "Healthcare", "Retail"]),
      company_is_tech: Enum.random([true, false])
    }
  end

  def valid_attrs do
    Map.put(random_features(), :session_id, random_session_id())
  end

  def batch(count) do
    Enum.map(1..count, fn _ -> valid_attrs() end)
  end
end

# Pre-generate test data to avoid benchmarking data generation
session_id = BenchData.random_session_id()
features = BenchData.random_features()
valid_attrs = BenchData.valid_attrs()
batch_100 = BenchData.batch(100)
batch_1000 = BenchData.batch(1000)

# Pre-create a feature struct for calculation benchmarks
feature_struct = VisitorFeature.from_extraction(session_id, features)

IO.puts("\n" <> String.duplicate("=", 60))
IO.puts("HAWKEYE VisitorFeature Schema Benchmarks")
IO.puts(String.duplicate("=", 60) <> "\n")

Benchee.run(
  %{
    # Schema creation benchmarks
    "from_extraction/2 (single)" => fn ->
      VisitorFeature.from_extraction(session_id, features)
    end,

    "from_extraction/2 (batch 100)" => fn ->
      Enum.map(batch_100, fn attrs ->
        VisitorFeature.from_extraction(attrs.session_id, attrs)
      end)
    end,

    # Changeset validation benchmarks
    "changeset/2 (valid)" => fn ->
      VisitorFeature.changeset(%VisitorFeature{}, valid_attrs)
    end,

    "changeset/2 (batch 100)" => fn ->
      Enum.map(batch_100, fn attrs ->
        VisitorFeature.changeset(%VisitorFeature{}, attrs)
      end)
    end,

    # Calculation benchmarks
    "calculate_intent_score/1" => fn ->
      VisitorFeature.calculate_intent_score(feature_struct)
    end,

    "intent_categories/1" => fn ->
      VisitorFeature.intent_categories(feature_struct)
    end,

    # Combined operations
    "full_pipeline (extract + validate + score)" => fn ->
      feature = VisitorFeature.from_extraction(session_id, features)
      changeset = VisitorFeature.changeset(%VisitorFeature{}, Map.from_struct(feature))
      _score = VisitorFeature.calculate_intent_score(feature)
      _categories = VisitorFeature.intent_categories(feature)
      changeset.valid?
    end
  },
  time: 5,
  memory_time: 2,
  warmup: 1,
  print: [fast_warning: false],
  formatters: [
    Benchee.Formatters.Console
  ]
)

IO.puts("\n" <> String.duplicate("=", 60))
IO.puts("Benchmark Complete - HAWKEYE VisitorFeature")
IO.puts(String.duplicate("=", 60) <> "\n")
