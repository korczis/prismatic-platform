defmodule PrismaticVisitorIntelligence.Schemas.CandidateScoreTest do
  @moduledoc """
  Tests for CandidateScore Ecto schema.

  Covers:
  - Changeset validation
  - Score calculation
  - Shortlisting logic
  - Prioritization
  """

  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Schemas.CandidateScore

  @valid_attrs %{
    session_id: Ecto.UUID.generate(),
    candidate_id: "cand_abc123def456",
    candidate_name: "John Smith",
    candidate_title: "VP of Engineering",
    candidate_email: "john@example.com",
    candidate_linkedin_url: "https://linkedin.com/in/johnsmith",
    company_name: "Tech Corp",
    company_domain: "techcorp.com",
    match_score: 0.85,
    role_match_score: 0.9,
    role_match_type: "exact",
    seniority_score: 0.8,
    seniority_level: "vp_director",
    current_role_bonus: 1.0,
    is_currently_employed: true,
    inferred_roles: ["cto_vp_engineering", "engineering_manager"],
    matched_role: "cto_vp_engineering",
    matched_role_confidence: 0.92
  }

  describe "changeset/2" do
    test "valid changeset with all required fields" do
      changeset = CandidateScore.changeset(%CandidateScore{}, @valid_attrs)
      assert changeset.valid?
    end

    test "invalid without session_id" do
      attrs = Map.delete(@valid_attrs, :session_id)
      changeset = CandidateScore.changeset(%CandidateScore{}, attrs)
      refute changeset.valid?
      assert %{session_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "invalid without candidate_id" do
      attrs = Map.delete(@valid_attrs, :candidate_id)
      changeset = CandidateScore.changeset(%CandidateScore{}, attrs)
      refute changeset.valid?
      assert %{candidate_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates match_score range 0.0-1.0" do
      changeset = CandidateScore.changeset(%CandidateScore{}, %{@valid_attrs | match_score: 1.5})
      refute changeset.valid?

      changeset = CandidateScore.changeset(%CandidateScore{}, %{@valid_attrs | match_score: -0.1})
      refute changeset.valid?
    end

    test "validates role_match_type inclusion" do
      for type <- ~w(exact related department none) do
        changeset = CandidateScore.changeset(%CandidateScore{}, %{@valid_attrs | role_match_type: type})
        assert changeset.valid?, "Expected #{type} to be valid"
      end

      changeset = CandidateScore.changeset(%CandidateScore{}, %{@valid_attrs | role_match_type: "invalid"})
      refute changeset.valid?
    end

    test "validates seniority_level inclusion" do
      for level <- ~w(c_suite vp_director manager senior_ic ic unknown) do
        changeset = CandidateScore.changeset(%CandidateScore{}, %{@valid_attrs | seniority_level: level})
        assert changeset.valid?, "Expected #{level} to be valid"
      end

      changeset = CandidateScore.changeset(%CandidateScore{}, %{@valid_attrs | seniority_level: "ceo"})
      refute changeset.valid?
    end

    test "validates email format when present" do
      # Valid emails
      changeset = CandidateScore.changeset(%CandidateScore{}, %{@valid_attrs | candidate_email: "test@example.com"})
      assert changeset.valid?

      # Invalid email
      changeset = CandidateScore.changeset(%CandidateScore{}, %{@valid_attrs | candidate_email: "invalid-email"})
      refute changeset.valid?
      assert %{candidate_email: ["is not a valid email format"]} = errors_on(changeset)
    end

    test "validates LinkedIn URL format when present" do
      # Valid LinkedIn URL
      changeset = CandidateScore.changeset(%CandidateScore{}, %{@valid_attrs | candidate_linkedin_url: "https://linkedin.com/in/user"})
      assert changeset.valid?

      # Invalid URL
      changeset = CandidateScore.changeset(%CandidateScore{}, %{@valid_attrs | candidate_linkedin_url: "https://twitter.com/user"})
      refute changeset.valid?
      assert %{candidate_linkedin_url: ["must be a LinkedIn URL"]} = errors_on(changeset)
    end

    test "validates priority_rank is positive" do
      changeset = CandidateScore.changeset(%CandidateScore{}, %{@valid_attrs | priority_rank: 0})
      refute changeset.valid?

      changeset = CandidateScore.changeset(%CandidateScore{}, %{@valid_attrs | priority_rank: 1})
      assert changeset.valid?
    end
  end

  describe "from_scoring_result/3" do
    test "creates struct from session_id, candidate, and scoring result" do
      session_id = Ecto.UUID.generate()

      candidate = %{
        name: "Jane Doe",
        title: "CTO",
        email: "jane@startup.io",
        linkedin_url: "https://linkedin.com/in/janedoe",
        company_name: "Startup.io",
        company_domain: "startup.io"
      }

      scoring_result = %{
        match_score: 0.95,
        role_match_score: 1.0,
        role_match_type: :exact,
        seniority_score: 1.0,
        seniority_level: :c_suite,
        current_role_bonus: 1.0,
        is_currently_employed: true,
        inferred_roles: ["ceo_president", "cto_vp_engineering"],
        matched_role: "cto_vp_engineering",
        matched_role_confidence: 0.98
      }

      result = CandidateScore.from_scoring_result(session_id, candidate, scoring_result)

      assert result.session_id == session_id
      assert result.candidate_name == "Jane Doe"
      assert result.candidate_title == "CTO"
      assert result.match_score == 0.95
      assert result.role_match_type == "exact"
      assert result.seniority_level == "c_suite"
      assert result.scoring_version == "2.3"
    end

    test "generates candidate_id when not provided" do
      result = CandidateScore.from_scoring_result(
        Ecto.UUID.generate(),
        %{email: "test@example.com"},
        %{}
      )

      assert String.starts_with?(result.candidate_id, "cand_")
      assert String.length(result.candidate_id) == 29  # "cand_" + 24 hex chars
    end

    test "applies defaults for missing scoring result fields" do
      result = CandidateScore.from_scoring_result(
        Ecto.UUID.generate(),
        %{id: "test_id"},
        %{}
      )

      assert result.match_score == 0.0
      assert result.role_match_score == 0.0
      assert result.role_match_type == "none"
      assert result.seniority_level == "unknown"
      assert result.is_currently_employed == false
    end
  end

  describe "calculate_match_score/1" do
    test "calculates correct composite score" do
      score = %CandidateScore{
        session_id: Ecto.UUID.generate(),
        candidate_id: "test",
        role_match_score: 1.0,  # × 0.5 = 0.5
        seniority_score: 1.0,   # × 0.3 = 0.3
        current_role_bonus: 1.0 # × 0.2 = 0.2
      }

      assert CandidateScore.calculate_match_score(score) == 1.0
    end

    test "returns 0.0 for zero scores" do
      score = %CandidateScore{
        session_id: Ecto.UUID.generate(),
        candidate_id: "test",
        role_match_score: 0.0,
        seniority_score: 0.0,
        current_role_bonus: 0.0
      }

      assert CandidateScore.calculate_match_score(score) == 0.0
    end

    test "calculates partial scores correctly" do
      score = %CandidateScore{
        session_id: Ecto.UUID.generate(),
        candidate_id: "test",
        role_match_score: 0.7,   # × 0.5 = 0.35
        seniority_score: 0.6,    # × 0.3 = 0.18
        current_role_bonus: 0.5  # × 0.2 = 0.10
      }

      expected = 0.35 + 0.18 + 0.10
      assert CandidateScore.calculate_match_score(score) == Float.round(expected, 3)
    end
  end

  describe "should_shortlist?/2" do
    test "shortlists high score with sufficient seniority" do
      score = %CandidateScore{
        session_id: Ecto.UUID.generate(),
        candidate_id: "test",
        match_score: 0.85,
        seniority_level: "vp_director",
        role_match_type: "exact",
        is_currently_employed: true
      }

      {shortlisted, reason} = CandidateScore.should_shortlist?(score)
      assert shortlisted
      assert reason =~ "High match score"
    end

    test "shortlists exceptional match regardless of seniority" do
      score = %CandidateScore{
        session_id: Ecto.UUID.generate(),
        candidate_id: "test",
        match_score: 0.95,
        seniority_level: "ic",
        role_match_type: "related",
        is_currently_employed: false
      }

      {shortlisted, reason} = CandidateScore.should_shortlist?(score)
      assert shortlisted
      assert reason =~ "Exceptional match score"
    end

    test "shortlists exact role match when currently employed" do
      score = %CandidateScore{
        session_id: Ecto.UUID.generate(),
        candidate_id: "test",
        match_score: 0.5,
        seniority_level: "senior_ic",
        role_match_type: "exact",
        is_currently_employed: true
      }

      {shortlisted, reason} = CandidateScore.should_shortlist?(score)
      assert shortlisted
      assert reason =~ "Exact role match"
    end

    test "does not shortlist low score with low seniority" do
      score = %CandidateScore{
        session_id: Ecto.UUID.generate(),
        candidate_id: "test",
        match_score: 0.4,
        seniority_level: "ic",
        role_match_type: "none",
        is_currently_employed: false
      }

      {shortlisted, reason} = CandidateScore.should_shortlist?(score)
      refute shortlisted
      assert is_nil(reason)
    end

    test "respects custom threshold" do
      score = %CandidateScore{
        session_id: Ecto.UUID.generate(),
        candidate_id: "test",
        match_score: 0.5,
        seniority_level: "manager",
        role_match_type: "related",
        is_currently_employed: true
      }

      {shortlisted, _} = CandidateScore.should_shortlist?(score, threshold: 0.4)
      assert shortlisted

      {shortlisted, _} = CandidateScore.should_shortlist?(score, threshold: 0.6)
      refute shortlisted
    end
  end

  describe "prioritize/1" do
    test "sorts candidates by match_score descending" do
      candidates = [
        %CandidateScore{session_id: Ecto.UUID.generate(), candidate_id: "a", match_score: 0.5},
        %CandidateScore{session_id: Ecto.UUID.generate(), candidate_id: "b", match_score: 0.9},
        %CandidateScore{session_id: Ecto.UUID.generate(), candidate_id: "c", match_score: 0.7}
      ]

      prioritized = CandidateScore.prioritize(candidates)

      assert Enum.at(prioritized, 0).candidate_id == "b"
      assert Enum.at(prioritized, 1).candidate_id == "c"
      assert Enum.at(prioritized, 2).candidate_id == "a"
    end

    test "assigns priority_rank starting from 1" do
      candidates = [
        %CandidateScore{session_id: Ecto.UUID.generate(), candidate_id: "a", match_score: 0.8},
        %CandidateScore{session_id: Ecto.UUID.generate(), candidate_id: "b", match_score: 0.6}
      ]

      prioritized = CandidateScore.prioritize(candidates)

      assert Enum.at(prioritized, 0).priority_rank == 1
      assert Enum.at(prioritized, 1).priority_rank == 2
    end

    test "handles empty list" do
      assert CandidateScore.prioritize([]) == []
    end

    test "handles single candidate" do
      candidates = [
        %CandidateScore{session_id: Ecto.UUID.generate(), candidate_id: "solo", match_score: 0.75}
      ]

      [result] = CandidateScore.prioritize(candidates)
      assert result.priority_rank == 1
      assert result.candidate_id == "solo"
    end
  end

  # Helper function for extracting errors from changeset
  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
