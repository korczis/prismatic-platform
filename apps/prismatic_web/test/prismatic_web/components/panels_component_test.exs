defmodule PrismaticWeb.Components.PanelsComponentTest do
  @moduledoc """
  Unit tests for the InferredRolesPanel and CandidateShortlistPanel components.
  Tests component rendering in isolation without full LiveView setup.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Components.CandidateShortlistPanel
  alias PrismaticWeb.Components.InferredRolesPanel

  describe "InferredRolesPanel component" do
    test "renders with empty inferred roles" do
      assigns = %{
        inferred_roles: %{},
        session_id: "test_123"
      }

      html = render_component(&InferredRolesPanel.inferred_roles_panel/1, assigns)

      assert html =~ "Inferred Roles"
      assert html =~ "No role inference available"
      assert html =~ "Insufficient behavioral data"
    end

    test "renders with primary role and confidence scores" do
      assigns = %{
        inferred_roles: %{
          roles: [
            %{
              name: "Sales Manager",
              confidence: 0.75,
              evidence: ["Viewed /pricing 3 times", "Downloaded case study"],
              indicators: ["High pricing interest", "Case study engagement"]
            }
          ]
        },
        session_id: "test_123"
      }

      html = render_component(&InferredRolesPanel.inferred_roles_panel/1, assigns)

      assert html =~ "Sales Manager"
      assert html =~ "75% confidence"
      assert html =~ "High"
      assert html =~ "Viewed /pricing 3 times"
      assert html =~ "Downloaded case study"
      assert html =~ "High pricing interest"
    end

    test "shows proper color coding for confidence levels" do
      # High confidence (>70%)
      assigns_high = %{
        inferred_roles: %{
          roles: [%{name: "CEO", confidence: 0.8}]
        },
        session_id: "test_123"
      }

      html_high = render_component(&InferredRolesPanel.inferred_roles_panel/1, assigns_high)
      assert html_high =~ "text-green-600"
      assert html_high =~ "80% confidence"

      # Medium confidence (50-70%)
      assigns_medium = %{
        inferred_roles: %{
          roles: [%{name: "Manager", confidence: 0.6}]
        },
        session_id: "test_123"
      }

      html_medium = render_component(&InferredRolesPanel.inferred_roles_panel/1, assigns_medium)
      assert html_medium =~ "text-yellow-600"
      assert html_medium =~ "60% confidence"

      # Low confidence (<50%)
      assigns_low = %{
        inferred_roles: %{
          roles: [%{name: "Unknown", confidence: 0.3}]
        },
        session_id: "test_123"
      }

      html_low = render_component(&InferredRolesPanel.inferred_roles_panel/1, assigns_low)
      assert html_low =~ "text-orange-600"
      assert html_low =~ "30% confidence"
    end

    test "displays probabilistic disclaimer" do
      assigns = %{
        inferred_roles: %{roles: [%{name: "Test", confidence: 0.5}]},
        session_id: "test_123"
      }

      html = render_component(&InferredRolesPanel.inferred_roles_panel/1, assigns)

      assert html =~ "PROBABILISTIC INFERENCE"
      assert html =~ "behavioral pattern hypotheses"
      assert html =~ "Cannot identify specific individuals"
    end
  end

  describe "CandidateShortlistPanel component" do
    test "renders with empty candidates list" do
      assigns = %{
        candidates: [],
        session_id: "test_123",
        max_display: 5
      }

      html = render_component(&CandidateShortlistPanel.candidate_shortlist_panel/1, assigns)

      assert html =~ "Candidate Shortlist"
      assert html =~ "No candidate matches available"
      assert html =~ "Insufficient data for behavioral matching"
    end

    test "renders candidates with match scores" do
      assigns = %{
        candidates: [
          %{
            name: "John Doe",
            title: "VP Sales",
            company: "Example Corp",
            match_score: 0.85,
            match_reasons: ["Viewed pricing", "Downloaded whitepaper"],
            linkedin_url: "https://linkedin.com/in/johndoe",
            status: "active"
          },
          %{
            name: "Jane Smith",
            title: "Sales Director",
            company: "Test Inc",
            match_score: 0.62,
            linkedin_url: nil,
            status: "engaged"
          }
        ],
        session_id: "test_123",
        max_display: 10
      }

      html = render_component(&CandidateShortlistPanel.candidate_shortlist_panel/1, assigns)

      assert html =~ "John Doe"
      assert html =~ "VP Sales"
      assert html =~ "85%"
      assert html =~ "View LinkedIn"

      assert html =~ "Jane Smith"
      assert html =~ "Sales Director"
      assert html =~ "62%"
      assert html =~ "LinkedIn Unavailable"
    end

    test "sorts candidates by match score" do
      assigns = %{
        candidates: [
          %{name: "Low Match", match_score: 0.3},
          %{name: "High Match", match_score: 0.9},
          %{name: "Mid Match", match_score: 0.6}
        ],
        session_id: "test_123",
        max_display: 10
      }

      html = render_component(&CandidateShortlistPanel.candidate_shortlist_panel/1, assigns)

      # Check that High Match appears before Mid Match, and Mid before Low
      high_pos = html |> String.split("High Match") |> List.first() |> String.length()
      mid_pos = html |> String.split("Mid Match") |> List.first() |> String.length()
      low_pos = html |> String.split("Low Match") |> List.first() |> String.length()

      assert high_pos < mid_pos
      assert mid_pos < low_pos
    end

    test "shows rank badges for top 3 candidates" do
      assigns = %{
        candidates: [
          %{name: "First", match_score: 0.9},
          %{name: "Second", match_score: 0.8},
          %{name: "Third", match_score: 0.7},
          %{name: "Fourth", match_score: 0.6}
        ],
        session_id: "test_123",
        max_display: 10
      }

      html = render_component(&CandidateShortlistPanel.candidate_shortlist_panel/1, assigns)

      assert html =~ "#1"
      assert html =~ "#2"
      assert html =~ "#3"
      assert html =~ "#4"
    end

    test "displays prominent probabilistic disclaimer" do
      assigns = %{
        candidates: [%{name: "Test", match_score: 0.5}],
        session_id: "test_123",
        max_display: 5
      }

      html = render_component(&CandidateShortlistPanel.candidate_shortlist_panel/1, assigns)

      assert html =~ "PROBABILISTIC INFERENCE (not confirmed visitor)"
      assert html =~ "Cannot identify actual visitors"
      assert html =~ "Use for outreach prioritization only"
      assert html =~ "HYPOTHETICAL MATCHES"
    end

    test "shows low confidence warning for scores below 50%" do
      assigns = %{
        candidates: [
          %{name: "Low Match", match_score: 0.35}
        ],
        session_id: "test_123",
        max_display: 5
      }

      html = render_component(&CandidateShortlistPanel.candidate_shortlist_panel/1, assigns)

      assert html =~ "35%"
      assert html =~ "Low confidence match"
      assert html =~ "behavioral patterns weakly correlate"
    end

    test "limits display to max_display parameter" do
      candidates =
        Enum.map(1..20, fn i ->
          %{name: "Candidate #{i}", match_score: 1.0 - i * 0.04}
        end)

      assigns = %{
        candidates: candidates,
        session_id: "test_123",
        max_display: 5
      }

      html = render_component(&CandidateShortlistPanel.candidate_shortlist_panel/1, assigns)

      # Should only show first 5 candidates
      assert html =~ "Candidate 1"
      assert html =~ "Candidate 5"
      refute html =~ "Candidate 6"
      refute html =~ "Candidate 20"
      assert html =~ "Top 5 matches"
    end
  end

  describe "Panel rendering performance" do
    test "renders both panels quickly with large datasets" do
      # Create large dataset
      roles = %{
        primary_role: %{
          name: "Primary",
          confidence: 0.8,
          evidence: Enum.map(1..20, &"Evidence #{&1}"),
          indicators: Enum.map(1..20, &"Indicator #{&1}")
        },
        secondary_roles:
          Enum.map(1..10, fn i ->
            %{name: "Role #{i}", confidence: 0.5 + i * 0.02}
          end)
      }

      candidates =
        Enum.map(1..50, fn i ->
          %{
            name: "Candidate #{i}",
            title: "Title #{i}",
            match_score: 1.0 - i * 0.01,
            match_reasons: ["Reason 1", "Reason 2", "Reason 3"]
          }
        end)

      start_time = System.monotonic_time(:millisecond)

      # Render InferredRolesPanel
      _roles_html =
        render_component(&InferredRolesPanel.inferred_roles_panel/1, %{
          inferred_roles: roles,
          session_id: "test_perf"
        })

      # Render CandidateShortlistPanel
      _candidates_html =
        render_component(&CandidateShortlistPanel.candidate_shortlist_panel/1, %{
          candidates: candidates,
          session_id: "test_perf",
          max_display: 10
        })

      end_time = System.monotonic_time(:millisecond)
      render_time = end_time - start_time

      assert render_time < 100, "Panels took #{render_time}ms to render, should be < 100ms"
    end
  end
end
