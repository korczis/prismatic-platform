# Example demonstrating CandidateScorer functionality
# Run with: mix run apps/prismatic_visitor_intelligence/examples/candidate_scorer_example.exs

alias PrismaticVisitorIntelligence.CandidateScorer

# Example 1: Score candidates batch with role inference
IO.puts("\n=== Example 1: Score Candidate Batch ===\n")

role_inference = %{
  "primary_role" => %{
    "role_key" => "cto_vp_engineering",
    "confidence" => 0.85
  },
  "secondary_roles" => [
    %{"role_key" => "engineering_manager", "confidence" => 0.65}
  ]
}

candidates = [
  %{
    title: "Chief Technology Officer",
    email: "cto@techcompany.com",
    name: "John Smith",
    metadata: %{
      "seniority" => "executive",
      "is_current_role" => true
    }
  },
  %{
    title: "VP of Engineering",
    email: "vp.eng@techcompany.com",
    name: "Jane Doe",
    metadata: %{
      "seniority" => "vp",
      "is_current_role" => true
    }
  },
  %{
    title: "Engineering Manager",
    email: "eng.manager@techcompany.com",
    name: "Bob Johnson",
    metadata: %{
      "seniority" => "manager",
      "is_current_role" => true
    }
  },
  %{
    title: "Senior Software Engineer",
    email: "senior.dev@techcompany.com",
    name: "Alice Brown",
    metadata: %{
      "seniority" => "senior",
      "is_current_role" => false,
      "employment_end_date" => DateTime.utc_now() |> DateTime.add(-120, :day) |> DateTime.to_iso8601()
    }
  },
  %{
    title: "Product Manager",
    email: "pm@techcompany.com",
    name: "Charlie Wilson",
    metadata: %{
      "seniority" => "manager",
      "is_current_role" => true
    }
  }
]

scored = CandidateScorer.score_candidate_batch(candidates, role_inference)

IO.puts("Scored Candidates (sorted by match_score):")
IO.puts("==========================================")

Enum.each(scored, fn candidate ->
  score_components = %{
    role_match: case candidate.title do
      "Chief Technology Officer" -> 1.0
      "VP of Engineering" -> 1.0
      "Engineering Manager" -> 0.7
      "Senior Software Engineer" -> 0.0
      "Product Manager" -> 0.0
    end,
    seniority: case candidate.metadata["seniority"] do
      "executive" -> 1.0
      "vp" -> 0.8
      "manager" -> 0.6
      "senior" -> 0.4
      _ -> 0.3
    end,
    current_role: (if candidate.metadata["is_current_role"], do: 1.0, else: 0.5)
  }

  IO.puts("\n#{candidate.name} - #{candidate.title}")
  IO.puts("  Email: #{candidate.email}")
  IO.puts("  Match Score: #{Float.round(candidate.match_score, 2)}")
  IO.puts("  Score Breakdown:")
  IO.puts("    - Role Match (50%): #{Float.round(score_components.role_match * 100, 0)}%")
  IO.puts("    - Seniority (30%): #{Float.round(score_components.seniority * 100, 0)}%")
  IO.puts("    - Current Role (20%): #{Float.round(score_components.current_role * 100, 0)}%")
end)

# Example 2: Demonstrate scoring formula calculation
IO.puts("\n\n=== Example 2: Scoring Formula Demonstration ===\n")

example_candidate = %{
  title: "VP of Engineering",
  seniority: "vp",
  is_current: true
}

role_match_score = 1.0  # Exact match with CTO/VP Engineering role
seniority_score = 0.8   # VP/Director level
current_role_bonus = 1.0 # Currently employed

match_score = (role_match_score * 0.5) + (seniority_score * 0.3) + (current_role_bonus * 0.2)

IO.puts("Candidate: VP of Engineering")
IO.puts("============================")
IO.puts("Formula: match_score = role_match × 0.5 + seniority × 0.3 + current_role × 0.2")
IO.puts("")
IO.puts("Components:")
IO.puts("  Role Match:    #{role_match_score} × 0.5 = #{Float.round(role_match_score * 0.5, 2)}")
IO.puts("  Seniority:     #{seniority_score} × 0.3 = #{Float.round(seniority_score * 0.3, 2)}")
IO.puts("  Current Role:  #{current_role_bonus} × 0.2 = #{Float.round(current_role_bonus * 0.2, 2)}")
IO.puts("  ----------------------------------------")
IO.puts("  Final Score:   #{Float.round(match_score, 2)}")

# Example 3: Show different scoring scenarios
IO.puts("\n\n=== Example 3: Scoring Scenarios ===\n")

scenarios = [
  %{
    title: "CEO",
    inferred_role: "ceo_president",
    role_match: 1.0,
    seniority: 1.0,
    current: 1.0,
    expected_score: 1.0
  },
  %{
    title: "CTO",
    inferred_role: "cto_vp_engineering",
    role_match: 1.0,
    seniority: 1.0,
    current: 1.0,
    expected_score: 1.0
  },
  %{
    title: "Engineering Manager",
    inferred_role: "cto_vp_engineering",
    role_match: 0.7,  # Related match
    seniority: 0.6,
    current: 1.0,
    expected_score: 0.67
  },
  %{
    title: "Software Engineer",
    inferred_role: "cto_vp_engineering",
    role_match: 0.5,  # Department match
    seniority: 0.4,
    current: 1.0,
    expected_score: 0.57
  },
  %{
    title: "Sales Manager",
    inferred_role: "cto_vp_engineering",
    role_match: 0.0,  # No match
    seniority: 0.6,
    current: 1.0,
    expected_score: 0.38
  },
  %{
    title: "Former CTO (left 3 months ago)",
    inferred_role: "cto_vp_engineering",
    role_match: 1.0,
    seniority: 1.0,
    current: 0.5,  # Left <6 months
    expected_score: 0.9
  },
  %{
    title: "Former CTO (left 1 year ago)",
    inferred_role: "cto_vp_engineering",
    role_match: 1.0,
    seniority: 1.0,
    current: 0.0,  # Left >6 months
    expected_score: 0.8
  }
]

IO.puts("Scoring Scenarios (Inferred Role: CTO/VP Engineering)")
IO.puts("=====================================================")

Enum.each(scenarios, fn scenario ->
  score = (scenario.role_match * 0.5) + (scenario.seniority * 0.3) + (scenario.current * 0.2)

  IO.puts("\n#{scenario.title}")
  IO.puts("  Role Match: #{Float.round(scenario.role_match * 100, 0)}% | " <>
          "Seniority: #{Float.round(scenario.seniority * 100, 0)}% | " <>
          "Current: #{Float.round(scenario.current * 100, 0)}%")
  IO.puts("  → Match Score: #{Float.round(score, 2)}")
end)

IO.puts("\n\n=== Summary ===\n")
IO.puts("The CandidateScorer module:")
IO.puts("• Scores candidates against inferred visitor roles")
IO.puts("• Prioritizes exact role matches (1.0) over related (0.7) and department (0.5) matches")
IO.puts("• Values seniority: C-Suite (1.0) > VP/Director (0.8) > Manager (0.6) > IC (0.3)")
IO.puts("• Prefers currently employed candidates over former employees")
IO.puts("• Returns top 3-10 candidates sorted by match_score")
IO.puts("• Performance target: <50ms per company")
IO.puts("\nThis enables HAWKEYE to generate intelligent candidate shortlists")
IO.puts("based on behavioral analysis and role inference.\n")