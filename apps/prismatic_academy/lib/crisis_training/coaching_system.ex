defmodule CrisisTraining.CoachingSystem do
  @moduledoc """
  Real-time coaching and feedback system for communication improvement in crisis scenarios.

  Features:
  - Real-time feedback based on speech and language analysis
  - Technique suggestions for specific communication challenges
  - Performance-based coaching recommendations
  - Personalized improvement plans based on user history
  - Progressive skill development tracking

  ## Coaching Categories

  1. **Immediate Feedback** - Real-time suggestions during conversation
  2. **Technique Coaching** - Specific communication techniques
  3. **Performance Analysis** - Post-session comprehensive feedback
  4. **Skill Development** - Long-term improvement recommendations
  5. **Scenario-Specific** - Context-aware coaching for different crisis types

  ## Usage

      # Generate real-time feedback during conversation
      feedback = CoachingSystem.generate_real_time_feedback(speech_analysis, context)

      # Generate comprehensive recommendations after session
      recommendations = CoachingSystem.generate_recommendations(performance_metrics, conversation_history)

      # Get personalized coaching plan
      plan = CoachingSystem.generate_improvement_plan(user_id, performance_history)
  """

  require Logger

  @type coaching_feedback :: %{
          immediate_feedback: [immediate_suggestion()],
          technique_suggestions: [technique_suggestion()],
          confidence_building: [confidence_message()],
          practice_exercises: [practice_exercise()]
        }

  @type immediate_suggestion :: %{
          type: String.t(),
          message: String.t(),
          icon: String.t(),
          priority: :low | :medium | :high | :critical,
          technique: String.t()
        }

  @type technique_suggestion :: %{
          category: String.t(),
          technique_name: String.t(),
          description: String.t(),
          implementation: String.t(),
          expected_outcome: String.t(),
          difficulty: :beginner | :intermediate | :advanced
        }

  @type confidence_message :: %{
          message: String.t(),
          affirmation: String.t(),
          evidence: String.t(),
          encouragement: String.t()
        }

  @type practice_exercise :: %{
          title: String.t(),
          description: String.t(),
          duration: integer(),
          repetitions: integer(),
          success_criteria: [String.t()],
          resources: [String.t()]
        }

  @type performance_recommendation :: %{
          category: String.t(),
          priority: :low | :medium | :high | :critical,
          title: String.t(),
          description: String.t(),
          action_items: [String.t()],
          practice_exercises: [String.t()],
          expected_improvement: String.t(),
          timeline: String.t(),
          success_metrics: [String.t()]
        }

  # Real-time Coaching API

  @doc """
  Generate real-time feedback during active conversation.

  This provides immediate, actionable suggestions that can be applied
  in the current conversation turn.
  """
  def generate_real_time_feedback(speech_analysis, context \\ %{}) do
    %{
      immediate_feedback: generate_immediate_feedback(speech_analysis, context),
      technique_suggestions: generate_technique_suggestions(speech_analysis, context),
      confidence_building: generate_confidence_messages(speech_analysis),
      # Real-time doesn't include exercises
      practice_exercises: []
    }
  end

  @doc """
  Generate comprehensive coaching recommendations after session completion.

  Provides detailed analysis and improvement suggestions based on
  overall performance and conversation patterns.
  """
  def generate_recommendations(performance_metrics, conversation_history \\ []) do
    [
      analyze_communication_effectiveness(performance_metrics, conversation_history),
      analyze_emotional_management(performance_metrics, conversation_history),
      analyze_negotiation_skills(performance_metrics, conversation_history),
      analyze_leadership_presence(performance_metrics, conversation_history),
      analyze_stress_management(performance_metrics, conversation_history)
    ]
    |> List.flatten()
    # Remove nil results
    |> Enum.filter(& &1)
    |> prioritize_recommendations()
    # Limit to top 5 recommendations
    |> Enum.take(5)
  end

  @doc """
  Generate personalized improvement plan based on user history.
  """
  def generate_improvement_plan(user_id, performance_history) do
    # Analyze patterns across sessions
    patterns = analyze_performance_patterns(performance_history)

    # Identify priority development areas
    development_areas = identify_development_areas(patterns)

    # Create structured improvement plan
    %{
      user_id: user_id,
      plan_created: DateTime.utc_now(),
      development_areas: development_areas,
      short_term_goals: generate_short_term_goals(patterns),
      long_term_goals: generate_long_term_goals(patterns),
      practice_schedule: create_practice_schedule(development_areas),
      milestone_checkpoints: create_milestone_checkpoints(development_areas)
    }
  end

  # Immediate Feedback Generation

  defp generate_immediate_feedback(speech_analysis, context) do
    feedback = []

    # Stress management feedback
    feedback =
      if speech_analysis.stress_level > 0.7 do
        [
          %{
            type: :stress_management,
            message: "Take a deep breath. Your stress level is elevated.",
            icon: "🫁",
            priority: :high,
            technique: "4-7-8 breathing technique"
          }
          | feedback
        ]
      else
        feedback
      end

    # Speaking pace feedback
    feedback =
      if speech_analysis.speaking_rate > 180 do
        [
          %{
            type: :pacing,
            message: "Slow down your speaking pace for better understanding.",
            icon: "⏱️",
            priority: :medium,
            technique: "Pause between key points"
          }
          | feedback
        ]
      else
        feedback
      end

    # Empathy feedback based on character state
    feedback =
      case context do
        %{character_state: %{stress_level: char_stress}} when char_stress > 0.8 ->
          if speech_analysis.language_markers.empathy < 0.5 do
            [
              %{
                type: :empathy,
                message: "The other person is highly stressed. Show more empathy.",
                icon: "🤝",
                priority: :high,
                technique: "Use 'I can see that...' or 'That must be difficult'"
              }
              | feedback
            ]
          else
            feedback
          end

        _ ->
          feedback
      end

    # Volume/clarity feedback
    feedback =
      if speech_analysis.volume_level < 0.3 do
        [
          %{
            type: :voice_presence,
            message: "Speak with more authority and presence.",
            icon: "📢",
            priority: :medium,
            technique: "Project your voice from your diaphragm"
          }
          | feedback
        ]
      else
        feedback
      end

    # Assertiveness feedback
    feedback =
      if speech_analysis.language_markers.assertiveness < 0.3 do
        [
          %{
            type: :assertiveness,
            message: "Be more direct about your needs and expectations.",
            icon: "💪",
            priority: :medium,
            technique: "Use 'I need...' statements"
          }
          | feedback
        ]
      else
        feedback
      end

    # Clarity feedback
    feedback =
      if speech_analysis.language_markers.clarity < 0.5 do
        [
          %{
            type: :clarity,
            message: "Your message could be clearer and more concise.",
            icon: "🎯",
            priority: :medium,
            technique: "Use shorter sentences and specific examples"
          }
          | feedback
        ]
      else
        feedback
      end

    feedback
  end

  defp generate_technique_suggestions(speech_analysis, context) do
    suggestions = []

    # De-escalation techniques
    suggestions =
      if should_suggest_deescalation?(speech_analysis, context) do
        [
          %{
            category: "De-escalation",
            technique_name: "Active Listening",
            description: "Reflect back what you hear to show understanding",
            implementation: "Use phrases like 'What I'm hearing is...' or 'It sounds like...'",
            expected_outcome: "Reduced tension and increased cooperation",
            difficulty: :beginner
          }
          | suggestions
        ]
      else
        suggestions
      end

    # Rapport building techniques
    suggestions =
      if speech_analysis.language_markers.empathy < 0.5 do
        [
          %{
            category: "Rapport Building",
            technique_name: "Mirroring Language",
            description: "Match the emotional tone and key phrases of the other person",
            implementation: "Use similar vocabulary and acknowledge their feelings",
            expected_outcome: "Increased trust and connection",
            difficulty: :intermediate
          }
          | suggestions
        ]
      else
        suggestions
      end

    # Information gathering techniques
    suggestions =
      if should_suggest_information_gathering?(speech_analysis) do
        [
          %{
            category: "Information Gathering",
            technique_name: "Open-ended Questions",
            description: "Ask questions that encourage detailed responses",
            implementation: "Use 'What', 'How', and 'Tell me about...' questions",
            expected_outcome: "Better understanding of motivations and needs",
            difficulty: :beginner
          }
          | suggestions
        ]
      else
        suggestions
      end

    # Authority establishment techniques
    suggestions =
      if speech_analysis.language_markers.assertiveness > 0.8 do
        [
          %{
            category: "Authority Management",
            technique_name: "Collaborative Authority",
            description: "Balance authority with collaboration",
            implementation: "Use 'We need to...' instead of 'You must...'",
            expected_outcome: "Maintained authority without resistance",
            difficulty: :advanced
          }
          | suggestions
        ]
      else
        suggestions
      end

    suggestions
  end

  defp generate_confidence_messages(speech_analysis) do
    messages = []

    # Positive reinforcement for good empathy
    messages =
      if speech_analysis.language_markers.empathy > 0.7 do
        [
          %{
            message: "Excellent empathy demonstrated!",
            affirmation: "You're showing genuine understanding and care.",
            evidence:
              "Your empathy score of #{round(speech_analysis.language_markers.empathy * 100)}% is well above average.",
            encouragement: "This builds trust and opens communication channels."
          }
          | messages
        ]
      else
        messages
      end

    # Positive reinforcement for clarity
    messages =
      if speech_analysis.language_markers.clarity > 0.8 do
        [
          %{
            message: "Great communication clarity!",
            affirmation: "Your message is clear and easy to understand.",
            evidence:
              "Your clarity score of #{round(speech_analysis.language_markers.clarity * 100)}% is excellent.",
            encouragement: "Clear communication reduces confusion and builds confidence."
          }
          | messages
        ]
      else
        messages
      end

    # Stress management acknowledgment
    messages =
      if speech_analysis.stress_level < 0.4 do
        [
          %{
            message: "Impressive stress management!",
            affirmation: "You're maintaining composure under pressure.",
            evidence:
              "Your stress level of #{round(speech_analysis.stress_level * 100)}% shows excellent control.",
            encouragement: "This calm presence helps others feel more secure."
          }
          | messages
        ]
      else
        messages
      end

    messages
  end

  # Performance Analysis Functions

  defp analyze_communication_effectiveness(metrics, _conversation_history) do
    effectiveness = metrics.communication_effectiveness || 0.5

    cond do
      effectiveness < 0.5 ->
        %{
          category: "Communication Effectiveness",
          priority: :high,
          title: "Improve Overall Communication Impact",
          description:
            "Your communication effectiveness is below optimal for crisis situations. Focus on clarity, empathy, and assertiveness balance.",
          action_items: [
            "Practice the CLEAR framework (Concise, Logical, Empathetic, Assertive, Respectful)",
            "Record yourself practicing and analyze for filler words and unclear statements",
            "Work on active listening skills with reflection techniques"
          ],
          practice_exercises: [
            "Daily 10-minute communication drills with feedback",
            "Practice conversations with emotional scenarios",
            "Record and review your communication patterns"
          ],
          expected_improvement: "25-40% increase in communication effectiveness within 3 weeks",
          timeline: "3-4 weeks with daily practice",
          success_metrics: [
            "Communication effectiveness score > 0.7",
            "Reduced filler words by 50%",
            "Increased empathy scores in practice scenarios"
          ]
        }

      effectiveness < 0.7 ->
        %{
          category: "Communication Effectiveness",
          priority: :medium,
          title: "Fine-tune Communication Skills",
          description:
            "Your communication is good but can be optimized for high-pressure situations.",
          action_items: [
            "Focus on advanced rapport-building techniques",
            "Practice handling interruptions and emotional outbursts",
            "Develop signature phrases for different scenario types"
          ],
          practice_exercises: [
            "Role-play increasingly difficult scenarios",
            "Practice with time pressure constraints",
            "Work on maintaining effectiveness when stressed"
          ],
          expected_improvement: "15-25% improvement in challenging scenarios",
          timeline: "2-3 weeks",
          success_metrics: [
            "Communication effectiveness score > 0.8",
            "Consistent performance across different stress levels"
          ]
        }

      true ->
        # No recommendation needed for high effectiveness
        nil
    end
  end

  defp analyze_emotional_management(metrics, _conversation_history) do
    emotional_control = Map.get(metrics, :emotional_control, 0.5)
    stress_management = metrics.stress_management || 0.5

    combined_score = (emotional_control + stress_management) / 2

    cond do
      combined_score < 0.4 ->
        %{
          category: "Emotional Management",
          priority: :critical,
          title: "Critical Emotional Regulation Improvement Needed",
          description:
            "High stress and emotional reactivity are significantly impacting your effectiveness.",
          action_items: [
            "Implement daily stress management routines",
            "Practice mindfulness and breathing techniques",
            "Develop pre-scenario mental preparation protocols",
            "Learn to recognize early stress warning signs"
          ],
          practice_exercises: [
            "Daily 15-minute mindfulness meditation",
            "Progressive muscle relaxation training",
            "Stress inoculation with graduated exposure",
            "Biofeedback training sessions"
          ],
          expected_improvement: "50% reduction in stress impact on performance",
          timeline: "4-6 weeks with consistent practice",
          success_metrics: [
            "Stress management score > 0.6",
            "Emotional control score > 0.6",
            "Stable performance across high-stress scenarios"
          ]
        }

      combined_score < 0.6 ->
        %{
          category: "Emotional Management",
          priority: :high,
          title: "Strengthen Emotional Resilience",
          description: "Build stronger emotional regulation skills for crisis situations.",
          action_items: [
            "Practice the STOP technique (Stop, Take a breath, Observe, Proceed)",
            "Develop personal anchor phrases for stressful moments",
            "Work on emotional granularity - naming specific emotions"
          ],
          practice_exercises: [
            "Daily emotion journaling",
            "Controlled breathing exercises",
            "Scenario-based stress exposure training"
          ],
          expected_improvement: "30% improvement in emotional stability",
          timeline: "3-4 weeks",
          success_metrics: [
            "Combined emotional management score > 0.7",
            "Reduced emotional volatility during scenarios"
          ]
        }

      true ->
        nil
    end
  end

  defp analyze_negotiation_skills(metrics, conversation_history) do
    # Analyze specific negotiation capabilities
    de_escalation = Map.get(metrics, :de_escalation_success, 0.5)
    trust_building = metrics.trust_building || 0.5
    information_extraction = Map.get(metrics, :information_extraction, 0.5)

    avg_negotiation_score = (de_escalation + trust_building + information_extraction) / 3

    # Look for specific patterns in conversation history
    escalation_incidents = count_escalation_incidents(conversation_history)

    cond do
      avg_negotiation_score < 0.5 or escalation_incidents > 2 ->
        %{
          category: "Negotiation Skills",
          priority: :high,
          title: "Develop Core Negotiation Competencies",
          description: "Fundamental negotiation skills need development for crisis scenarios.",
          action_items: [
            "Learn the principled negotiation framework (Getting to Yes)",
            "Practice separating people from problems",
            "Develop skills in finding underlying interests vs. positions",
            "Master basic de-escalation techniques"
          ],
          practice_exercises: [
            "Daily negotiation role-plays with increasing complexity",
            "Practice identifying and articulating underlying interests",
            "De-escalation technique drills",
            "Trust-building conversation practice"
          ],
          expected_improvement: "40% improvement in negotiation effectiveness",
          timeline: "4-6 weeks",
          success_metrics: [
            "All negotiation sub-scores > 0.6",
            "Reduce escalation incidents by 75%",
            "Successful de-escalation in 80% of scenarios"
          ]
        }

      avg_negotiation_score < 0.7 ->
        %{
          category: "Negotiation Skills",
          priority: :medium,
          title: "Advanced Negotiation Technique Development",
          description: "Build on solid foundation with advanced negotiation strategies.",
          action_items: [
            "Master advanced questioning techniques",
            "Develop skills in reframing and perspective-taking",
            "Practice handling emotional manipulation and deception",
            "Learn to create win-win solutions under pressure"
          ],
          practice_exercises: [
            "Complex multi-party negotiation simulations",
            "Practice with deceptive or manipulative characters",
            "Time-pressured negotiation scenarios"
          ],
          expected_improvement: "25% improvement in complex negotiations",
          timeline: "3-4 weeks",
          success_metrics: [
            "Negotiation score > 0.8 in challenging scenarios",
            "Successful handling of deceptive tactics"
          ]
        }

      true ->
        nil
    end
  end

  defp analyze_leadership_presence(metrics, conversation_history) do
    assertiveness = Map.get(metrics, :assertiveness_level, 0.5)
    confidence = Map.get(metrics, :confidence, 0.5)
    authority = calculate_perceived_authority(conversation_history)

    leadership_score = (assertiveness + confidence + authority) / 3

    cond do
      leadership_score < 0.5 ->
        %{
          category: "Leadership Presence",
          priority: :medium,
          title: "Develop Command Presence",
          description:
            "Strengthen your ability to take charge and lead during crisis situations.",
          action_items: [
            "Practice authoritative body language and voice projection",
            "Develop clear, decisive communication patterns",
            "Learn to give directions without being aggressive",
            "Build confidence in your expertise and judgment"
          ],
          practice_exercises: [
            "Command presence drills with posture and voice work",
            "Practice giving clear, concise instructions",
            "Assertiveness training with escalating scenarios",
            "Leadership scenario simulations"
          ],
          expected_improvement: "35% improvement in perceived authority",
          timeline: "3-5 weeks",
          success_metrics: [
            "Leadership presence score > 0.7",
            "Increased compliance with directions",
            "More confident decision-making under pressure"
          ]
        }

      leadership_score < 0.7 ->
        %{
          category: "Leadership Presence",
          priority: :low,
          title: "Refine Leadership Style",
          description: "Fine-tune your leadership approach for maximum effectiveness.",
          action_items: [
            "Balance authority with empathy",
            "Develop adaptive leadership for different personality types",
            "Practice leading through influence rather than position"
          ],
          practice_exercises: [
            "Multi-character leadership scenarios",
            "Practice leading resistant or skeptical individuals"
          ],
          expected_improvement: "15% improvement in leadership adaptability",
          timeline: "2-3 weeks",
          success_metrics: ["Consistent leadership effectiveness across scenarios"]
        }

      true ->
        nil
    end
  end

  defp analyze_stress_management(metrics, _conversation_history) do
    stress_management = metrics.stress_management || 0.5

    if stress_management < 0.6 do
      %{
        category: "Stress Management",
        priority: :high,
        title: "Develop Stress Resilience",
        description:
          "High stress levels are impacting your performance and decision-making quality.",
        action_items: [
          "Implement pre-scenario stress inoculation routines",
          "Develop in-the-moment stress management techniques",
          "Build physical fitness to improve stress tolerance",
          "Practice cognitive reframing of stressful situations"
        ],
        practice_exercises: [
          "Daily stress exposure with graduated intensity",
          "Box breathing and other tactical breathing techniques",
          "Visualization and mental rehearsal exercises",
          "Physical fitness training for stress resilience"
        ],
        expected_improvement: "40% improvement in stress tolerance",
        timeline: "4-6 weeks",
        success_metrics: [
          "Stress management score > 0.7",
          "Stable performance under high pressure",
          "Faster recovery from stressful events"
        ]
      }
    else
      nil
    end
  end

  # Helper Functions

  defp should_suggest_deescalation?(speech_analysis, context) do
    case context do
      %{character_state: %{stress_level: char_stress}} when char_stress > 0.7 ->
        speech_analysis.language_markers.empathy < 0.6

      _ ->
        false
    end
  end

  defp should_suggest_information_gathering?(speech_analysis) do
    # Suggest if not asking enough questions
    question_indicators = Map.get(speech_analysis, :question_count, 0)
    question_indicators < 2 and speech_analysis.language_markers.assertiveness > 0.6
  end

  defp count_escalation_incidents(conversation_history) do
    Enum.count(conversation_history, fn turn ->
      Map.get(turn, :speaker) == :character and
        (turn[:analysis][:response_type] == :escalation or
           turn[:analysis][:emotional_tone] in ["angry_threatening", "defensive_angry"])
    end)
  end

  defp calculate_perceived_authority(conversation_history) do
    # Analyze conversation for authority indicators
    user_turns = Enum.filter(conversation_history, &(&1[:speaker] == :user))

    if length(user_turns) > 0 do
      authority_scores =
        Enum.map(user_turns, fn turn ->
          analysis = Map.get(turn, :analysis, %{})
          markers = Map.get(analysis, :language_markers, %{})

          # Higher assertiveness and confidence indicate authority
          (Map.get(markers, :assertiveness, 0.5)) * 0.7 + (Map.get(markers, :confidence, 0.5)) * 0.3
        end)

      Enum.sum(authority_scores) / length(authority_scores)
    else
      # Default middle value
      0.5
    end
  end

  defp prioritize_recommendations(recommendations) do
    # Sort by priority: critical > high > medium > low
    priority_order = %{critical: 0, high: 1, medium: 2, low: 3}

    Enum.sort_by(recommendations, fn rec ->
      {priority_order[rec.priority] || 99, rec.category}
    end)
  end

  defp analyze_performance_patterns(performance_history) do
    # Analyze trends across multiple sessions
    %{
      improvement_trends: calculate_improvement_trends(performance_history),
      consistent_strengths: identify_consistent_strengths(performance_history),
      persistent_challenges: identify_persistent_challenges(performance_history),
      session_count: length(performance_history),
      average_scores: calculate_average_scores(performance_history)
    }
  end

  defp identify_development_areas(patterns) do
    # Identify areas needing focus based on patterns
    challenges = patterns.persistent_challenges

    Enum.map(challenges, fn {area, _trend} ->
      %{
        skill_area: area,
        priority: calculate_development_priority(area, patterns),
        current_level: patterns.average_scores[area] || 0.5,
        target_level: 0.8,
        development_approach: suggest_development_approach(area, patterns)
      }
    end)
  end

  defp generate_short_term_goals(_patterns) do
    # 2-4 week goals based on immediate needs
    [
      "Improve weakest performing skill area by 25%",
      "Achieve consistent performance (variance < 0.15) in all scenarios",
      "Complete 15 practice sessions with progressive difficulty"
    ]
  end

  defp generate_long_term_goals(_patterns) do
    # 2-3 month goals for overall development
    [
      "Achieve expert level (>0.8) in all core competency areas",
      "Mentor other trainees in your strongest skill areas",
      "Handle advanced multi-party conflict scenarios confidently"
    ]
  end

  defp create_practice_schedule(development_areas) do
    # Create weekly practice schedule based on development priorities
    _high_priority_areas = Enum.filter(development_areas, &(&1.priority == :high))

    %{
      weekly_sessions: 5,
      # minutes
      session_duration: 30,
      focus_distribution: %{
        high_priority_skills: 0.6,
        medium_priority_skills: 0.3,
        maintenance_practice: 0.1
      },
      progression_plan: "Increase difficulty by 10% each week"
    }
  end

  defp create_milestone_checkpoints(development_areas) do
    # Create checkpoints to measure progress
    Enum.map(development_areas, fn area ->
      %{
        skill_area: area.skill_area,
        checkpoints: [
          %{week: 2, target: area.current_level + 0.15, assessment: "Basic improvement"},
          %{week: 4, target: area.current_level + 0.25, assessment: "Solid progress"},
          %{week: 6, target: area.target_level, assessment: "Target achievement"}
        ]
      }
    end)
  end

  # Additional helper functions for pattern analysis

  defp calculate_improvement_trends(history) do
    if length(history) < 2 do
      %{}
    else
      # Calculate trends for each metric
      metrics = [
        :communication_effectiveness,
        :empathy_score,
        :stress_management,
        :trust_building
      ]

      Enum.reduce(metrics, %{}, fn metric, acc ->
        values = Enum.map(history, &Map.get(&1, metric, 0.5))
        trend = calculate_linear_trend(values)
        Map.put(acc, metric, trend)
      end)
    end
  end

  defp identify_consistent_strengths(history) do
    # Find metrics that are consistently high (>0.7)
    metrics = [:communication_effectiveness, :empathy_score, :stress_management, :trust_building]

    Enum.filter(metrics, fn metric ->
      values = Enum.map(history, &Map.get(&1, metric, 0.5))
      Enum.all?(values, &(&1 > 0.7))
    end)
  end

  defp identify_persistent_challenges(history) do
    # Find metrics that are consistently low or not improving
    metrics = [:communication_effectiveness, :empathy_score, :stress_management, :trust_building]

    Enum.filter(metrics, fn metric ->
      values = Enum.map(history, &Map.get(&1, metric, 0.5))
      avg_value = Enum.sum(values) / length(values)
      trend = calculate_linear_trend(values)

      # Low average or no improvement
      avg_value < 0.6 or trend < 0.05
    end)
    |> Enum.map(fn metric ->
      values = Enum.map(history, &Map.get(&1, metric, 0.5))
      {metric, calculate_linear_trend(values)}
    end)
  end

  defp calculate_average_scores(history) do
    if length(history) == 0 do
      %{}
    else
      metrics = [
        :communication_effectiveness,
        :empathy_score,
        :stress_management,
        :trust_building
      ]

      Enum.reduce(metrics, %{}, fn metric, acc ->
        values = Enum.map(history, &Map.get(&1, metric, 0.5))
        avg = Enum.sum(values) / length(values)
        Map.put(acc, metric, avg)
      end)
    end
  end

  defp calculate_linear_trend(values) when length(values) < 2, do: 0.0

  defp calculate_linear_trend(values) do
    n = length(values)
    x_values = Enum.to_list(1..n)

    # Simple linear regression slope calculation
    x_mean = Enum.sum(x_values) / n
    y_mean = Enum.sum(values) / n

    numerator =
      Enum.zip(x_values, values)
      |> Enum.reduce(0, fn {x, y}, acc ->
        acc + (x - x_mean) * (y - y_mean)
      end)

    denominator =
      Enum.reduce(x_values, 0, fn x, acc ->
        acc + (x - x_mean) * (x - x_mean)
      end)

    if denominator == 0, do: 0.0, else: numerator / denominator
  end

  defp calculate_development_priority(area, patterns) do
    avg_score = patterns.average_scores[area] || 0.5
    trend = patterns.improvement_trends[area] || 0.0

    cond do
      avg_score < 0.4 -> :critical
      avg_score < 0.6 and trend < 0.05 -> :high
      avg_score < 0.7 -> :medium
      true -> :low
    end
  end

  defp suggest_development_approach(area, patterns) do
    case area do
      :communication_effectiveness ->
        if patterns.average_scores[area] < 0.5 do
          :foundational_skills
        else
          :advanced_techniques
        end

      :empathy_score ->
        :experiential_learning

      :stress_management ->
        :behavioral_training

      :trust_building ->
        :scenario_practice

      _ ->
        :general_practice
    end
  end
end
