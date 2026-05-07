# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Academy factory — synthetic Academy entities for tests.
defmodule PrismaticAcademy.Factory do
  @moduledoc """
  Factory for creating Academy test entities.

  Follows NO MERCY doctrine: creates real entities, not mocks.
  All entities are functionally complete and follow Academy schemas.
  """

  @doc """
  Creates a valid Academy user for testing.
  """
  def build_user(attrs \\ %{}) do
    defaults = %{
      id: "user_#{:rand.uniform(1_000_000)}",
      name: "Test User",
      email: "test#{:rand.uniform(1000)}@example.com",
      role: :learner,
      created_at: DateTime.utc_now(),
      preferences: %{
        difficulty_preference: :intermediate,
        learning_style: :interactive,
        notification_settings: %{
          email: true,
          progress_updates: true
        }
      }
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Creates a valid Academy case configuration for testing.
  """
  def build_case_config(attrs \\ %{}) do
    slug = Map.get(attrs, :slug, "test-case-#{:rand.uniform(1000)}")

    defaults = %{
      slug: slug,
      title: "Test Case #{slug}",
      description: "A comprehensive test case for Academy functionality validation",
      category: :intelligence,
      difficulty: :intermediate,
      estimated_duration: 60,
      lab_type: "playbook",
      learning_objectives: [
        "Master test-driven learning approaches",
        "Develop systematic evidence collection skills",
        "Practice uncertainty quantification methods",
        "Learn iterative confidence refinement techniques"
      ],
      evidence_types: [
        "signal_correlation",
        "confidence_assessment",
        "source_reliability",
        "decision_justification"
      ],
      success_criteria: %{
        evidence_collected: 4,
        minimum_confidence: 0.75,
        completion_time_minutes: 60,
        quality_score: 8.0
      },
      interconnections: %{
        labs: [
          "#{slug}-discovery-lab",
          "#{slug}-analysis-lab",
          "#{slug}-synthesis-lab"
        ],
        glossary: [
          "#{slug}-terminology",
          "evidence-based-analysis",
          "confidence-tracking",
          "decision-making"
        ],
        related_topics: [
          "advanced-#{slug}",
          "#{slug}-applications"
        ],
        prerequisites: [
          "basic-#{slug}",
          "foundational-concepts"
        ]
      },
      content_sections: [
        "introduction",
        "methodology",
        "hands_on_practice",
        "advanced_techniques",
        "synthesis_and_conclusions"
      ]
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Creates a valid Academy session for testing.
  """
  def build_session(attrs \\ %{}) do
    user_id = Map.get(attrs, :user_id, "user_#{:rand.uniform(1000)}")
    case_slug = Map.get(attrs, :case_slug, "test-case")

    defaults = %{
      session_id: "academy_#{:rand.uniform(1_000_000)}",
      user_id: user_id,
      case_slug: case_slug,
      status: :active,
      started_at: DateTime.utc_now(),
      progress: %{
        current_section: "introduction",
        completion_percentage: 0.0,
        evidence_collected: 0,
        confidence_evolution: []
      },
      metadata: %{
        user_agent: "Academy-Test-Suite/1.0",
        ip_address: "127.0.0.1",
        session_context: %{
          test_mode: true,
          automated: true
        }
      }
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Creates valid evidence data for Academy sessions.
  """
  def build_evidence(attrs \\ %{}) do
    evidence_type = Map.get(attrs, :type, "signal_correlation")

    defaults = %{
      "type" => evidence_type,
      # 0.5-1.0 range
      "confidence" => 0.5 + :rand.uniform() * 0.5,
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "source" => "test_#{evidence_type}_source",
      "findings" => %{
        "primary_signal" => "test_signal_#{:rand.uniform(100)}",
        "supporting_data" => [
          "data_point_1",
          "data_point_2",
          "data_point_3"
        ],
        "reliability_score" => :rand.uniform(10),
        "cross_validation" => %{
          "method" => "automated_testing",
          "sources_checked" => 3,
          "consistency_score" => 0.8 + :rand.uniform() * 0.2
        }
      },
      "metadata" => %{
        "collection_method" => "automated_test_generation",
        "quality_indicators" => %{
          "completeness" => 0.9,
          "accuracy" => 0.85,
          "timeliness" => 0.95
        },
        "test_context" => %{
          "test_suite" => "academy_comprehensive",
          "test_case" => evidence_type
        }
      }
    }

    # Convert atom keys to string keys for evidence data
    evidence_attrs =
      attrs
      |> Enum.map(fn
        {k, v} when is_atom(k) -> {Atom.to_string(k), v}
        {k, v} -> {k, v}
      end)
      |> Enum.into(%{})

    Map.merge(defaults, evidence_attrs)
  end

  @doc """
  Creates completion data for Academy sessions.
  """
  def build_completion(attrs \\ %{}) do
    defaults = %{
      # 0.8-1.0 range
      final_confidence: 0.8 + :rand.uniform() * 0.2,
      # 4-10 evidence items
      evidence_count: 4 + :rand.uniform(6),
      # 30-120 minutes
      completion_time_minutes: 30 + :rand.uniform(90),
      decision_rationale:
        "Test completion: Systematic analysis completed with #{4 + :rand.uniform(6)} pieces of evidence",
      learning_outcomes: [
        "Successfully applied evidence-based reasoning",
        "Demonstrated confidence calibration skills",
        "Integrated multiple information sources",
        "Delivered actionable intelligence assessment"
      ],
      quality_assessment: %{
        evidence_quality: 0.85,
        reasoning_clarity: 0.9,
        confidence_calibration: 0.8,
        overall_score: 8.5
      },
      recommendations: [
        "Continue practicing with higher complexity cases",
        "Focus on advanced uncertainty quantification",
        "Explore cross-domain evidence correlation"
      ]
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Creates Academy progress data for testing.
  """
  def build_progress(attrs \\ %{}) do
    defaults = %{
      user_id: "user_#{:rand.uniform(1000)}",
      case_slug: "test-case",
      progress_percentage: :rand.uniform() * 100,
      evidence_collected: :rand.uniform(10),
      confidence_evolution: [
        %{timestamp: DateTime.utc_now() |> DateTime.add(-3600, :second), confidence: 0.3},
        %{timestamp: DateTime.utc_now() |> DateTime.add(-1800, :second), confidence: 0.6},
        %{timestamp: DateTime.utc_now(), confidence: 0.85}
      ],
      learning_milestones: [
        %{
          milestone: "first_evidence_collected",
          achieved_at: DateTime.utc_now() |> DateTime.add(-3000, :second),
          confidence_at_achievement: 0.4
        },
        %{
          milestone: "synthesis_completed",
          achieved_at: DateTime.utc_now() |> DateTime.add(-900, :second),
          confidence_at_achievement: 0.8
        }
      ],
      time_spent_minutes: 30 + :rand.uniform(90)
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Creates Academy analytics data for testing.
  """
  def build_analytics(attrs \\ %{}) do
    defaults = %{
      total_users: 100 + :rand.uniform(1000),
      total_sessions: 500 + :rand.uniform(5000),
      # 0.6-0.9 range
      completion_rate: 0.6 + :rand.uniform() * 0.3,
      # 1-3 hours
      average_session_time: 3600 + :rand.uniform(7200),
      # 0.7-0.9 range
      average_confidence: 0.7 + :rand.uniform() * 0.2,
      cases_by_completion_rate: %{
        "osint-signal-synthesis" => 0.75 + :rand.uniform() * 0.2,
        "security-assessment-partial-data" => 0.68 + :rand.uniform() * 0.25,
        "quality-velocity-tradeoffs" => 0.62 + :rand.uniform() * 0.3
      },
      learning_effectiveness: %{
        knowledge_retention_rate: 0.8 + :rand.uniform() * 0.15,
        skill_improvement_score: 6.0 + :rand.uniform() * 3.0,
        confidence_growth_rate: 0.05 + :rand.uniform() * 0.15
      }
    }

    Map.merge(defaults, attrs)
  end

  @doc """
  Creates a sequence of evidence items for testing evidence evolution.
  """
  def build_evidence_sequence(count \\ 5, base_attrs \\ %{}) do
    1..count
    |> Enum.map(fn i ->
      # Evidence confidence tends to increase over time
      confidence = 0.3 + i / count * 0.6 + :rand.uniform() * 0.1

      build_evidence(
        Map.merge(base_attrs, %{
          "type" => "sequence_evidence_#{i}",
          "confidence" => min(confidence, 1.0),
          "timestamp" =>
            DateTime.utc_now()
            |> DateTime.add(-300 * (count - i), :second)
            |> DateTime.to_iso8601(),
          "findings" =>
            Map.merge(
              Map.get(base_attrs, "findings", %{}),
              %{"sequence_position" => i, "total_in_sequence" => count}
            )
        })
      )
    end)
  end
end
