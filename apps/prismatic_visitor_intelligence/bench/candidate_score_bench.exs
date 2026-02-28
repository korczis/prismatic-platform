# Benchee benchmarks for CandidateScore schema operations
#
# Run with: mix run apps/prismatic_visitor_intelligence/bench/candidate_score_bench.exs
#
# Performance targets:
# - Schema creation: <2ms
# - Changeset validation: <3ms
# - Score calculation: <0.5ms
# - Shortlist evaluation: <1ms
# - Prioritization (50 candidates): <10ms

alias PrismaticVisitorIntelligence.Schemas.CandidateScore

# Sample data generators
defmodule BenchData do
  def random_session_id, do: Ecto.UUID.generate()
  def random_candidate_id, do: "cand_" <> Base.encode16(:crypto.strong_rand_bytes(12), case: :lower)

  def random_candidate do
    %{
      id: random_candidate_id(),
      name: "Candidate #{:rand.uniform(1000)}",
      title: Enum.random(["CEO", "CTO", "VP Engineering", "Director", "Manager", "Engineer"]),
      email: "candidate#{:rand.uniform(10000)}@example.com",
      linkedin_url: "https://linkedin.com/in/user#{:rand.uniform(10000)}",
      company_name: "Company #{:rand.uniform(500)}",
      company_domain: "company#{:rand.uniform(500)}.com"
    }
  end

  def random_scoring_result do
    %{
      match_score: :rand.uniform() |> Float.round(2),
      role_match_score: :rand.uniform() |> Float.round(2),
      role_match_type: Enum.random([:exact, :related, :department, :none]),
      seniority_score: :rand.uniform() |> Float.round(2),
      seniority_level: Enum.random([:c_suite, :vp_director, :manager, :senior_ic, :ic]),
      current_role_bonus: Enum.random([0.0, 0.5, 1.0]),
      is_currently_employed: Enum.random([true, false]),
      inferred_roles: Enum.take_random(["ceo", "cto", "vp_eng", "manager", "engineer"], :rand.uniform(3)),
      matched_role: Enum.random(["cto_vp_engineering", "product_manager", "engineering_manager", nil]),
      matched_role_confidence: :rand.uniform() |> Float.round(2)
    }
  end

  def valid_attrs do
    %{
      session_id: random_session_id(),
      candidate_id: random_candidate_id(),
      candidate_name: "Test Candidate",
      candidate_email: "test@example.com",
      match_score: :rand.uniform() |> Float.round(2),
      role_match_score: :rand.uniform() |> Float.round(2),
      role_match_type: "exact",
      seniority_score: :rand.uniform() |> Float.round(2),
      seniority_level: "vp_director",
      current_role_bonus: 1.0,
      is_currently_employed: true
    }
  end

  def batch_candidates(count) do
    Enum.map(1..count, fn _ ->
      session_id = random_session_id()
      candidate = random_candidate()
      scoring = random_scoring_result()
      CandidateScore.from_scoring_result(session_id, candidate, scoring)
    end)
  end
end

# Pre-generate test data
session_id = BenchData.random_session_id()
candidate = BenchData.random_candidate()
scoring_result = BenchData.random_scoring_result()
valid_attrs = BenchData.valid_attrs()
batch_50 = BenchData.batch_candidates(50)
batch_200 = BenchData.batch_candidates(200)

# Pre-create structs for calculation benchmarks
score_struct = CandidateScore.from_scoring_result(session_id, candidate, scoring_result)

IO.puts("\n" <> String.duplicate("=", 60))
IO.puts("HAWKEYE CandidateScore Schema Benchmarks")
IO.puts(String.duplicate("=", 60) <> "\n")

Benchee.run(
  %{
    # Schema creation benchmarks
    "from_scoring_result/3 (single)" => fn ->
      CandidateScore.from_scoring_result(session_id, candidate, scoring_result)
    end,

    "from_scoring_result/3 (batch 50)" => fn ->
      Enum.map(1..50, fn _ ->
        CandidateScore.from_scoring_result(
          BenchData.random_session_id(),
          BenchData.random_candidate(),
          BenchData.random_scoring_result()
        )
      end)
    end,

    # Changeset validation benchmarks
    "changeset/2 (valid)" => fn ->
      CandidateScore.changeset(%CandidateScore{}, valid_attrs)
    end,

    "changeset/2 (with validation errors)" => fn ->
      invalid_attrs = %{valid_attrs | match_score: 2.0, candidate_email: "invalid"}
      CandidateScore.changeset(%CandidateScore{}, invalid_attrs)
    end,

    # Calculation benchmarks
    "calculate_match_score/1" => fn ->
      CandidateScore.calculate_match_score(score_struct)
    end,

    "should_shortlist?/1" => fn ->
      CandidateScore.should_shortlist?(score_struct)
    end,

    "should_shortlist?/2 (with opts)" => fn ->
      CandidateScore.should_shortlist?(score_struct, threshold: 0.6, min_seniority: :senior_ic)
    end,

    # Prioritization benchmarks
    "prioritize/1 (50 candidates)" => fn ->
      CandidateScore.prioritize(batch_50)
    end,

    "prioritize/1 (200 candidates)" => fn ->
      CandidateScore.prioritize(batch_200)
    end,

    # Combined pipeline
    "full_pipeline (create + validate + score + shortlist)" => fn ->
      score = CandidateScore.from_scoring_result(session_id, candidate, scoring_result)
      attrs = Map.from_struct(score) |> Map.drop([:__meta__, :id, :inserted_at, :updated_at])
      changeset = CandidateScore.changeset(%CandidateScore{}, attrs)
      _calculated = CandidateScore.calculate_match_score(score)
      {_shortlisted, _reason} = CandidateScore.should_shortlist?(score)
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
IO.puts("Benchmark Complete - HAWKEYE CandidateScore")
IO.puts(String.duplicate("=", 60) <> "\n")
