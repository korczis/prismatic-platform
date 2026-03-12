defmodule PrismaticAcademy.AcademyDdIntegrationTest do
  use ExUnit.Case, async: true
  use PrismaticAcademy.DataCase

  alias PrismaticAcademy.{DdIntegration, UnifiedProgressTracker}
  alias PrismaticDd.AcademyIntegration

  describe "Academy-DD Integration Bridge" do
    setup do
      # Mock user and case data for testing
      user_id = "test_user_123"
      case_id = "test_case_456"
      topic_slug = "osint-signal-synthesis"

      {:ok, user_id: user_id, case_id: case_id, topic_slug: topic_slug}
    end

    test "get_relevant_cases/2 returns DD cases for Academy topics", %{topic_slug: topic_slug} do
      {:ok, cases} = DdIntegration.get_relevant_cases(topic_slug)

      assert is_list(cases)
      # Cases should have relevance scoring
      if length(cases) > 0 do
        first_case = List.first(cases)
        assert Map.has_key?(first_case, :relevance_score)
        assert Map.has_key?(first_case, :learning_value)
        assert is_float(first_case.relevance_score)
      end
    end

    test "get_learning_recommendations/2 returns Academy topics for DD cases", %{case_id: case_id} do
      # Mock a DD case first
      mock_dd_case()

      {:ok, recommendations} = AcademyIntegration.get_learning_recommendations(case_id)

      assert is_list(recommendations)
      # Should return structured recommendations
      if length(recommendations) > 0 do
        first_rec = List.first(recommendations)
        assert Map.has_key?(first_rec, :topic_slug)
        assert Map.has_key?(first_rec, :relevance_score)
        assert Map.has_key?(first_rec, :justification)
        assert is_binary(first_rec.topic_slug)
        assert is_float(first_rec.relevance_score)
      end
    end

    test "get_unified_progress/1 combines Academy and DD progress", %{user_id: user_id} do
      {:ok, progress} = DdIntegration.get_unified_progress(user_id)

      assert Map.has_key?(progress, :user_id)
      assert Map.has_key?(progress, :academy_progress)
      assert Map.has_key?(progress, :dd_progress)
      assert Map.has_key?(progress, :integration_score)
      assert Map.has_key?(progress, :suggested_actions)

      assert progress.user_id == user_id
      assert is_float(progress.integration_score)
      assert progress.integration_score >= 0.0 and progress.integration_score <= 1.0
      assert is_list(progress.suggested_actions)
    end

    test "start_integrated_session/4 creates cross-system sessions", %{
      user_id: user_id,
      topic_slug: topic_slug,
      case_id: case_id
    } do
      mock_academy_session()
      mock_dd_session()

      {:ok, session} = DdIntegration.start_integrated_session(user_id, topic_slug, case_id)

      assert Map.has_key?(session, :integration_session_id)
      assert Map.has_key?(session, :academy_session)
      assert Map.has_key?(session, :context)
      assert Map.has_key?(session, :session_type)

      assert session.session_type == :integrated
      assert session.context.user_id == user_id
      assert session.context.topic_slug == topic_slug
      assert session.context.case_id == case_id
      assert session.status == :active
    end

    test "analyze_skill_gaps/3 identifies learning opportunities from DD challenges", %{
      case_id: case_id,
      user_id: user_id
    } do
      mock_dd_case()
      mock_user_academy_progress()

      {:ok, analysis} = AcademyIntegration.analyze_skill_gaps(case_id, user_id)

      assert Map.has_key?(analysis, :case_id)
      assert Map.has_key?(analysis, :user_id)
      assert Map.has_key?(analysis, :identified_gaps)
      assert Map.has_key?(analysis, :recommended_topics)
      assert Map.has_key?(analysis, :priority_level)

      assert analysis.case_id == case_id
      assert analysis.user_id == user_id
      assert analysis.priority_level in [:low, :medium, :high]
      assert is_list(analysis.identified_gaps)
      assert is_list(analysis.recommended_topics)
    end

    test "create_learning_path/3 builds Academy paths for DD investigation types" do
      {:ok, path} = AcademyIntegration.create_learning_path(:person_investigation, :intermediate)

      assert Map.has_key?(path, :path_id)
      assert Map.has_key?(path, :investigation_type)
      assert Map.has_key?(path, :target_difficulty)
      assert Map.has_key?(path, :topics)
      assert Map.has_key?(path, :total_duration)
      assert Map.has_key?(path, :success_probability)

      assert path.investigation_type == :person_investigation
      assert path.target_difficulty == :intermediate
      assert is_list(path.topics)
      assert is_integer(path.total_duration)
      assert is_float(path.success_probability)
    end

    test "cross-system evidence recording works bidirectionally", %{
      user_id: user_id,
      topic_slug: topic_slug
    } do
      mock_academy_session()

      {:ok, session} = DdIntegration.start_integrated_session(user_id, topic_slug)

      # Record evidence from Academy side
      academy_evidence = %{
        type: "osint_correlation",
        confidence: 0.85,
        findings: %{domain: "suspicious.example", correlation_score: 0.8}
      }

      {:ok, insights} =
        DdIntegration.record_cross_system_evidence(
          session.integration_session_id,
          academy_evidence,
          :academy
        )

      assert Map.has_key?(insights, :academy_relevance)
      assert Map.has_key?(insights, :dd_relevance)
      assert Map.has_key?(insights, :cross_system_insights)

      # Verify evidence was stored cross-system
      assert is_float(insights.academy_relevance)
      assert is_float(insights.dd_relevance)
    end
  end

  describe "UnifiedProgressTracker Integration" do
    setup do
      {:ok, _pid} = start_supervised(UnifiedProgressTracker)
      user_id = "unified_test_user"
      {:ok, user_id: user_id}
    end

    test "get_unified_progress/2 provides comprehensive progress analysis", %{user_id: user_id} do
      {:ok, progress} =
        UnifiedProgressTracker.get_unified_progress(user_id, detail_level: :comprehensive)

      assert Map.has_key?(progress, :user_id)
      assert Map.has_key?(progress, :academy_progress)
      assert Map.has_key?(progress, :dd_progress)
      assert Map.has_key?(progress, :integration_metrics)
      assert Map.has_key?(progress, :performance_trends)
      assert Map.has_key?(progress, :bottleneck_analysis)
      assert Map.has_key?(progress, :strength_analysis)

      assert progress.user_id == user_id
      assert is_map(progress.integration_metrics)
      assert Map.has_key?(progress.integration_metrics, :overall_score)
      assert is_float(progress.integration_metrics.overall_score)
    end

    test "analyze_learning_effectiveness/2 calculates correlation metrics", %{user_id: user_id} do
      {:ok, effectiveness} = UnifiedProgressTracker.analyze_learning_effectiveness(user_id)

      assert Map.has_key?(effectiveness, :user_id)
      assert Map.has_key?(effectiveness, :correlation_score)
      assert Map.has_key?(effectiveness, :learning_velocity)
      assert Map.has_key?(effectiveness, :investigation_success_rate)
      assert Map.has_key?(effectiveness, :skill_transfer_rate)
      assert Map.has_key?(effectiveness, :improvement_trajectory)

      assert effectiveness.user_id == user_id
      assert is_float(effectiveness.correlation_score)
      assert is_float(effectiveness.learning_velocity)
      assert is_float(effectiveness.investigation_success_rate)
      assert is_float(effectiveness.skill_transfer_rate)
    end

    test "get_adaptive_recommendations/2 provides personalized suggestions", %{user_id: user_id} do
      {:ok, recommendations} =
        UnifiedProgressTracker.get_adaptive_recommendations(
          user_id,
          focus: :integration,
          limit: 3
        )

      assert is_list(recommendations)
      assert length(recommendations) <= 3

      # Check recommendation structure if any exist
      if length(recommendations) > 0 do
        rec = List.first(recommendations)
        assert Map.has_key?(rec, :type)
        assert Map.has_key?(rec, :priority)
        assert Map.has_key?(rec, :title)
        assert Map.has_key?(rec, :estimated_benefit)
        assert rec.type in [:academy_topic, :dd_case, :skill_focus, :methodology_improvement]
        assert rec.priority in [:high, :medium, :low]
      end
    end

    test "create_unified_session/2 manages cross-system sessions", %{user_id: user_id} do
      mock_academy_session()
      mock_dd_session()

      options = [
        academy_topic: "osint-signal-synthesis",
        investigation_target: "test.example.com",
        session_type: :integrated
      ]

      {:ok, session} = UnifiedProgressTracker.create_unified_session(user_id, options)

      assert Map.has_key?(session, :session_id)
      assert Map.has_key?(session, :user_id)
      assert Map.has_key?(session, :session_type)
      assert Map.has_key?(session, :started_at)
      assert Map.has_key?(session, :status)
      assert Map.has_key?(session, :cross_system_evidence)

      assert session.user_id == user_id
      assert session.session_type == :integrated
      assert session.status == :active
    end

    test "get_dashboard_analytics/0 provides platform-wide metrics" do
      {:ok, analytics} = UnifiedProgressTracker.get_dashboard_analytics()

      assert Map.has_key?(analytics, :platform_metrics)
      assert Map.has_key?(analytics, :correlation_trends)
      assert Map.has_key?(analytics, :user_engagement)
      assert Map.has_key?(analytics, :learning_effectiveness)
      assert Map.has_key?(analytics, :system_health)

      platform_metrics = analytics.platform_metrics
      assert Map.has_key?(platform_metrics, :total_sessions)
      assert Map.has_key?(platform_metrics, :active_sessions)
      assert Map.has_key?(platform_metrics, :integration_sessions)

      assert is_integer(platform_metrics.total_sessions)
      assert is_integer(platform_metrics.active_sessions)
      assert is_integer(platform_metrics.integration_sessions)
    end
  end

  describe "Topic-Case Mapping Integration" do
    test "OSINT topics map to person/domain investigations" do
      # Test that OSINT Signal Synthesis maps to relevant DD case types
      {:ok, cases} = DdIntegration.get_relevant_cases("osint-signal-synthesis")

      # Should return cases relevant to OSINT work
      relevant_types = [:person_investigation, :domain_investigation, :threat_assessment]

      if length(cases) > 0 do
        # Check that returned cases have appropriate investigation types
        case_types =
          Enum.map(cases, fn case_data ->
            DdIntegration.get_case_type(case_data)
          end)

        # At least some cases should be relevant to OSINT
        assert Enum.any?(case_types, fn type -> type in relevant_types end)
      end
    end

    test "Security topics map to threat assessment cases" do
      {:ok, cases} = DdIntegration.get_relevant_cases("advanced-threat-hunting")

      if length(cases) > 0 do
        # Threat hunting should map to security-related cases
        security_types = [:threat_assessment, :security_audit, :incident_investigation]

        case_types =
          Enum.map(cases, fn case_data ->
            DdIntegration.get_case_type(case_data)
          end)

        assert Enum.any?(case_types, fn type -> type in security_types end)
      end
    end

    test "DD investigation types suggest appropriate Academy topics" do
      mock_dd_case()

      # Test person investigation → OSINT topics
      {:ok, recommendations} = AcademyIntegration.get_learning_recommendations("test_case_456")

      if length(recommendations) > 0 do
        # Should suggest OSINT and security-related topics
        topic_categories = Enum.map(recommendations, & &1.skill_category)
        relevant_categories = [:osint_analysis, :social_network_analysis, :general_analysis]

        assert Enum.any?(topic_categories, fn cat -> cat in relevant_categories end)
      end
    end
  end

  # Mock Helper Functions
  defp mock_dd_case do
    # Mock PrismaticDd.get_case/1 to return a test case
    # This would typically use Mox or similar in a real test suite
    :ok
  end

  defp mock_academy_session do
    # Mock PrismaticAcademy.start_case_session/2
    :ok
  end

  defp mock_dd_session do
    # Mock PrismaticDd.quick_investigate/2
    :ok
  end

  defp mock_user_academy_progress do
    # Mock user's Academy progress data
    :ok
  end
end
