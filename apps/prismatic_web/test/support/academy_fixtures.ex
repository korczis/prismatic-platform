# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Academy test fixtures — synthetic Academy data.
defmodule PrismaticWeb.AcademyFixtures do
  @moduledoc """
  Comprehensive Academy test fixtures and data generators.

  Provides consistent test data for Academy components, LiveViews, and integration tests.
  Follows NO MERCY doctrine - complete coverage with realistic, comprehensive data.
  """

  @doc """
  Generates a complete Academy topic with all possible fields.
  """
  def topic_fixture(overrides \\ %{}) do
    defaults = %{
      slug: "test-topic-#{System.unique_integer([:positive])}",
      title: "Test Topic",
      description:
        "Comprehensive test description for Academy topic with detailed learning objectives and clear success criteria.",
      difficulty: :intermediate,
      category: :osint,
      estimated_duration: 45,
      tags: ["test", "osint", "intermediate", "learning"],
      learning_objectives: [
        "Master fundamental concepts and methodologies",
        "Develop practical skills through hands-on exercises",
        "Practice evidence-based analytical reasoning",
        "Learn to handle uncertainty and conflicting information"
      ],
      prerequisites: [],
      success_criteria: %{
        min_conflicts_identified: 3,
        confidence_threshold: 0.7,
        final_assessment_required: true,
        evidence_types_covered: 5
      },
      interconnections: %{
        labs: ["fundamental-analysis-lab", "signal-correlation-lab"],
        glossary: ["signal-intelligence", "confidence-assessment", "evidence-synthesis"],
        related_topics: ["advanced-signal-analysis", "uncertainty-management"]
      },
      status: :active,
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }

    Map.merge(defaults, overrides)
  end

  @doc """
  Generates a list of diverse Academy topics for testing.
  """
  def topic_list_fixture(count \\ 5) do
    Enum.map(1..count, fn i ->
      topic_fixture(%{
        slug: "topic-#{i}",
        title: "Topic #{i}: #{Enum.random(["OSINT", "Security", "Engineering", "AI"])} Focus",
        difficulty: Enum.random([:beginner, :intermediate, :advanced]),
        category: Enum.random([:osint, :security, :engineering, :ai, :compliance, :formal_methods]),
        estimated_duration: Enum.random([30, 45, 60, 90, 120])
      })
    end)
  end

  @doc """
  Generates Academy topic with specific difficulty level.
  """
  def topic_with_difficulty(difficulty) do
    topic_fixture(%{
      difficulty: difficulty,
      title: "#{String.capitalize(to_string(difficulty))} Level Topic",
      description: "Comprehensive #{difficulty} level learning experience with appropriate complexity and depth.",
      tags: ["#{difficulty}", "skill-building", "practical"]
    })
  end

  @doc """
  Generates Academy topic with specific category.
  """
  def topic_with_category(category) do
    category_config = category_configurations()[category] || category_configurations()[:default]

    topic_fixture(%{
      category: category,
      title: "#{category_config.display_name} Fundamentals",
      description: category_config.description,
      tags: category_config.tags,
      learning_objectives: category_config.learning_objectives
    })
  end

  @doc """
  Generates Academy topic with interconnections.
  """
  def topic_with_interconnections do
    topic_fixture(%{
      title: "Advanced Signal Analysis with Interconnections",
      interconnections: %{
        labs: [
          "signal-processing-lab",
          "correlation-analysis-lab",
          "pattern-recognition-lab"
        ],
        glossary: [
          "signal-to-noise-ratio",
          "correlation-coefficient",
          "pattern-matching",
          "statistical-significance"
        ],
        related_topics: [
          "machine-learning-fundamentals",
          "statistical-analysis-methods",
          "data-visualization-techniques"
        ]
      }
    })
  end

  @doc """
  Generates Academy user progress data.
  """
  def user_progress_fixture(topic_slugs \\ []) do
    Map.new(topic_slugs, fn slug ->
      {slug, :rand.uniform()}
    end)
  end

  @doc """
  Generates Academy session data for testing case sessions.
  """
  def session_fixture(overrides \\ %{}) do
    defaults = %{
      id: "session-#{System.unique_integer([:positive])}",
      case_slug: "test-case",
      user_id: "test-user",
      status: :active,
      evidence_collected: %{
        signal_correlation: ["source-1", "source-2"],
        confidence_assessment: [%{source: "source-1", confidence: 0.8}],
        source_reliability: [%{source: "source-1", reliability: 0.9}]
      },
      started_at: DateTime.utc_now(),
      last_activity: DateTime.utc_now(),
      completion_percentage: 0.0
    }

    Map.merge(defaults, overrides)
  end

  @doc """
  Generates Academy case data for testing case detail pages.
  """
  def case_fixture(overrides \\ %{}) do
    defaults = %{
      slug: "test-case-#{System.unique_integer([:positive])}",
      title: "Test Learning Case",
      description:
        "Comprehensive learning case designed to test analytical skills and decision-making under uncertainty.",
      difficulty: :intermediate,
      estimated_duration: 60,
      lab_type: "playbook",
      tags: ["test", "analysis", "decision-making"],
      learning_objectives: [
        "Analyze complex scenarios with incomplete information",
        "Develop structured decision-making approaches",
        "Practice evidence-based reasoning",
        "Learn to communicate findings effectively"
      ],
      prerequisites: [],
      success_criteria: %{
        min_evidence_collected: 5,
        confidence_level: 0.75,
        structured_analysis: true,
        final_recommendation: true
      },
      evidence_types: ["signal_correlation", "confidence_assessment", "source_reliability"],
      status: :active
    }

    Map.merge(defaults, overrides)
  end

  @doc """
  Generates Academy filter options for testing filter components.
  """
  def filter_options_fixture do
    %{
      categories: [:osint, :security, :engineering, :ai, :compliance, :formal_methods],
      difficulties: [:beginner, :intermediate, :advanced],
      duration_ranges: [
        %{value: "short", label: "Short (< 60 min)"},
        %{value: "medium", label: "Medium (60-120 min)"},
        %{value: "long", label: "Long (> 120 min)"}
      ],
      tags: [
        "osint",
        "security",
        "engineering",
        "ai",
        "compliance",
        "formal-methods",
        "beginner",
        "intermediate",
        "advanced",
        "practical",
        "theoretical"
      ]
    }
  end

  @doc """
  Generates Academy dashboard statistics for testing analytics.
  """
  def dashboard_stats_fixture do
    %{
      total_cases: 12,
      active_sessions: 8,
      completion_rate: 0.78,
      health_status: :healthy,
      total_users: 1247,
      learning_effectiveness: %{
        knowledge_retention: 0.85,
        skill_improvement: 7.2
      },
      user_engagement: %{
        daily_active: 89,
        weekly_active: 234,
        monthly_active: 567
      },
      case_completion_rates: %{
        "osint-signal-synthesis" => 0.82,
        "security-assessment-partial-data" => 0.75,
        "quality-velocity-tradeoffs" => 0.68
      }
    }
  end

  @doc """
  Generates Academy AI-generated content for testing learn pages.
  """
  def ai_content_fixture(type \\ "tutorial", level \\ "intermediate") do
    %{
      title: "Case Study: #{String.capitalize(type)} - #{String.capitalize(level)} Level",
      content: ai_content_text(type, level),
      metadata: %{
        word_count: :rand.uniform(800) + 200,
        section_count: :rand.uniform(5) + 3,
        level: level,
        format: type,
        generated_at: DateTime.utc_now()
      },
      learning_objectives: [
        "Understand key concepts and methodologies",
        "Apply learned techniques to practical scenarios",
        "Develop critical thinking and analytical skills"
      ],
      examples: generate_examples(type, level)
    }
  end

  @doc """
  Generates Academy interconnection data for testing navigation.
  """
  def interconnection_data_fixture do
    %{
      total_count: 156,
      recommendations: [
        %{title: "OSINT Signal Synthesis", slug: "osint-signal-synthesis", type: "topic"},
        %{title: "Social Media Intelligence", slug: "social-media-osint", type: "topic"},
        %{title: "Advanced Threat Hunting", slug: "advanced-threat-hunting", type: "topic"},
        %{title: "API Security Analysis", slug: "api-security-analysis", type: "topic"},
        %{title: "Business Logic Testing", slug: "business-logic-testing", type: "lab"}
      ],
      interconnections: %{
        "osint-signal-synthesis" => %{
          labs: ["signal-processing-lab", "correlation-lab"],
          glossary: ["signal-intelligence", "correlation"],
          related_topics: ["advanced-osint", "threat-hunting"]
        }
      }
    }
  end

  # Private helper functions

  defp category_configurations do
    %{
      osint: %{
        display_name: "OSINT",
        description: "Open Source Intelligence gathering, analysis, and synthesis techniques.",
        tags: ["osint", "intelligence", "analysis", "sources"],
        learning_objectives: [
          "Master OSINT collection methodologies",
          "Develop source verification techniques",
          "Learn intelligence analysis frameworks"
        ]
      },
      security: %{
        display_name: "Security",
        description: "Cybersecurity assessment, threat analysis, and risk management practices.",
        tags: ["security", "assessment", "threats", "risk"],
        learning_objectives: [
          "Understand security assessment methodologies",
          "Learn threat modeling techniques",
          "Develop risk analysis skills"
        ]
      },
      engineering: %{
        display_name: "Engineering",
        description: "Software engineering practices, architecture, and quality assurance.",
        tags: ["engineering", "architecture", "quality", "practices"],
        learning_objectives: [
          "Master engineering best practices",
          "Learn architecture design principles",
          "Develop quality assurance skills"
        ]
      },
      ai: %{
        display_name: "AI & ML",
        description: "Artificial Intelligence and Machine Learning concepts and applications.",
        tags: ["ai", "machine-learning", "algorithms", "modeling"],
        learning_objectives: [
          "Understand AI/ML fundamentals",
          "Learn algorithm selection and tuning",
          "Develop model evaluation skills"
        ]
      },
      compliance: %{
        display_name: "Compliance",
        description: "Regulatory compliance, audit frameworks, and governance practices.",
        tags: ["compliance", "regulations", "audit", "governance"],
        learning_objectives: [
          "Master compliance frameworks",
          "Learn audit methodologies",
          "Develop governance skills"
        ]
      },
      formal_methods: %{
        display_name: "Formal Methods",
        description: "Mathematical approaches to system specification and verification.",
        tags: ["formal-methods", "verification", "mathematics", "proofs"],
        learning_objectives: [
          "Understand formal specification techniques",
          "Learn verification methodologies",
          "Develop proof construction skills"
        ]
      },
      default: %{
        display_name: "General",
        description: "General learning topic with comprehensive coverage.",
        tags: ["general", "comprehensive", "learning"],
        learning_objectives: [
          "Develop foundational understanding",
          "Apply concepts to practical scenarios",
          "Build analytical thinking skills"
        ]
      }
    }
  end

  defp ai_content_text(type, level) do
    """
    # Academy Learning Content: #{String.capitalize(type)} (#{String.capitalize(level)})

    ## Introduction

    This comprehensive #{type} provides #{level}-level instruction on advanced topics
    with practical applications and real-world scenarios.

    ## Core Concepts

    ### Fundamental Principles
    - Key concept analysis and application
    - Methodological approaches and frameworks
    - Best practices and common pitfalls

    ### Advanced Techniques
    - Specialized methodologies for complex scenarios
    - Integration with existing systems and processes
    - Performance optimization and quality assurance

    ## Practical Applications

    ### Real-World Scenarios
    Learn how to apply these concepts in practical situations with guided examples
    and step-by-step implementation guidance.

    ### Hands-On Exercises
    Interactive exercises designed to reinforce learning and build practical skills
    through direct application of learned concepts.

    ## Assessment and Evaluation

    ### Success Criteria
    Clear metrics for measuring learning progress and skill development with
    objective assessment frameworks.

    ### Continuous Improvement
    Strategies for ongoing skill development and knowledge expansion through
    iterative learning and practice.
    """
  end

  defp generate_examples(type, level) do
    base_examples = [
      %{
        title: "Basic #{type} Example",
        description: "Fundamental example demonstrating core concepts",
        code: example_code_snippet(type, level),
        explanation: "This example shows the basic implementation approach."
      },
      %{
        title: "Advanced #{type} Pattern",
        description: "Complex scenario with multiple considerations",
        code: advanced_code_snippet(type, level),
        explanation: "This pattern handles edge cases and optimization."
      }
    ]

    if level == "advanced" do
      base_examples ++
        [
          %{
            title: "Expert-Level Integration",
            description: "Production-ready implementation with full error handling",
            code: expert_code_snippet(type),
            explanation: "This implementation includes comprehensive error handling and performance optimization."
          }
        ]
    else
      base_examples
    end
  end

  defp example_code_snippet(type, level) do
    """
    // #{String.capitalize(type)} Example - #{String.capitalize(level)} Level
    function #{type}_example() {
      const data = analyzeInput(input);
      return processResult(data);
    }
    """
  end

  defp advanced_code_snippet(type, level) do
    """
    // Advanced #{type} Pattern - #{String.capitalize(level)} Level
    async function advanced_#{type}_pattern(input, options = {}) {
      try {
        const validated = await validateInput(input);
        const processed = await processWithOptimization(validated, options);
        return {
          success: true,
          data: processed,
          metadata: generateMetadata(processed)
        };
      } catch (error) {
        return handleError(error);
      }
    }
    """
  end

  defp expert_code_snippet(type) do
    """
    // Expert #{type} Implementation with Full Error Handling
    class #{String.capitalize(type)}Processor {
      constructor(config) {
        this.config = validateConfig(config);
        this.cache = new Map();
        this.metrics = new MetricsCollector();
      }

      async process(input) {
        const startTime = performance.now();

        try {
          const result = await this.executeWithRetry(input);
          this.metrics.recordSuccess(performance.now() - startTime);
          return result;
        } catch (error) {
          this.metrics.recordError(error);
          throw new ProcessingError('Failed to process input', error);
        }
      }

      async executeWithRetry(input, attempts = 3) {
        for (let i = 0; i < attempts; i++) {
          try {
            return await this.doProcess(input);
          } catch (error) {
            if (i === attempts - 1) throw error;
            await this.delay(Math.pow(2, i) * 1000);
          }
        }
      }
    }
    """
  end
end
