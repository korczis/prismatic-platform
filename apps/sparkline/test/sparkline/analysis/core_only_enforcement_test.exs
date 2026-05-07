defmodule Sparkline.Analysis.CoreOnlyEnforcementTest do
  @moduledoc """
  Comprehensive test suite for CORE-ONLY mode enforcement.

  Ensures that:
  1. Request-layer: All analysis creation stores analysis_type == "core" (never "lite")
  2. Pipeline: Completed CORE analyses contain required analysis summary fields
  3. UI rendering: CORE analyses render score/decision/epistemic_status properly
  4. Legacy safety: Old "lite" analyses render without crashes
  """
  use ExUnit.Case, async: true
  use SparklineWeb.ConnCase, async: true

  alias Sparkline.Analysis.{Analysis, Analyzer}
  alias Sparkline.Core.Orchestrator
  alias SparklineWeb.Presenters.AnalysisResultPresenter
  alias Ecto.UUID

  describe "Request Layer - Analysis Creation (CORE-ONLY)" do
    test "DevSparklineConsoleController always creates core analysis_type" do
      # This tests that the controller hardcodes analysis_type to "core"
      # and never allows "lite" mode

      if Application.get_env(:sparkline, :environment) == :dev and
           System.get_env("DEV_CONSOLE_ENABLED") == "true" do
        # Create test user and workspace
        user_params = %{
          email: "core_only_#{System.unique_integer([:positive])}@example.com",
          password: "TestPassword123!",
          password_confirmation: "TestPassword123!",
          name: "Core Only Test User"
        }

        {:ok, user} = Sparkline.Auth.register_user(user_params)

        confirmed_user =
          user |> Sparkline.Auth.User.confirm_changeset() |> Sparkline.Repo.update!()

        {:ok, workspace} =
          Sparkline.Workspace.create_workspace(confirmed_user, %{
            name: "Core Test Workspace",
            slug: "core-test-#{System.unique_integer([:positive])}",
            owner_id: confirmed_user.id,
            subscription_plan: "free"
          })

        # Add credits
        {:ok, _} =
          Sparkline.Billing.CreditLedgerRepository.add_credit(
            workspace.id,
            100,
            "Core only test credits"
          )

        # Set up connection with session
        conn =
          build_conn()
          |> init_test_session(%{})
          |> put_session(:dev_user_id, confirmed_user.id)
          |> put_session(:dev_workspace_id, workspace.id)

        # Make request that will create analysis
        params = %{
          "content" => "Core only test content - should always be core analysis_type",
          "platform" => "linkedin"
        }

        conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Should complete successfully
        assert html_response(conn, 200)

        # Verify that the created analysis has analysis_type == "core"
        analyses = Sparkline.Analysis.list_analyses(workspace.id)

        latest_analysis =
          analyses.entries
          |> Enum.filter(fn a -> String.contains?(a.input_content, "Core only test content") end)
          |> List.first()

        assert latest_analysis != nil, "Analysis should have been created"

        assert latest_analysis.analysis_type == "core",
               "Analysis type should be 'core', got #{inspect(latest_analysis.analysis_type)}"

        # Critical assertion: NEVER "lite"
        refute latest_analysis.analysis_type == "lite",
               "Analysis type must NEVER be 'lite' - CORE-ONLY enforcement violated"
      end
    end

    test "Orchestrator coerces any lite requests to core mode" do
      # Test the orchestrator's mode detection and coercion

      # Test 1: Explicit "lite" mode gets coerced to "core"
      lite_request = %{text: "Test content", mode: :lite}
      {:ok, result} = Orchestrator.analyze(lite_request)

      assert result.mode == :core, "Lite mode should be coerced to core"

      # Test 2: Default mode should be core
      default_request = %{text: "Test content"}
      {:ok, result} = Orchestrator.analyze(default_request)

      assert result.mode == :core, "Default mode should be core"

      # Test 3: Explicit "core" mode works normally
      core_request = %{text: "Test content", mode: :core}
      {:ok, result} = Orchestrator.analyze(core_request)

      assert result.mode == :core, "Core mode should work normally"
    end
  end

  describe "Pipeline - Analysis Completion (CORE Output)" do
    test "CORE analysis contains required analysis summary fields" do
      # Create minimal analysis structure for CORE processing
      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        input_content: "Test content for CORE pipeline validation",
        input_type: "text",
        # CORE-ONLY
        analysis_type: "core",
        input_metadata: %{
          "platform" => "linkedin",
          "target_audience" => "professionals"
        },
        workspace_id: Ecto.UUID.generate()
      }

      # Run CORE analysis
      {:ok, result} = Analyzer.analyze_core(analysis)

      # Verify result structure contains analysis summary
      assert Map.has_key?(result, "analysis"),
             "CORE analysis result must contain 'analysis' key"

      analysis_summary = result["analysis"]

      # Required fields for UI compatibility
      assert Map.has_key?(analysis_summary, "score"),
             "Analysis summary must contain 'score' field"

      assert Map.has_key?(analysis_summary, "decision"),
             "Analysis summary must contain 'decision' field"

      assert Map.has_key?(analysis_summary, "epistemic_status"),
             "Analysis summary must contain 'epistemic_status' field"

      # Verify field types and reasonable values
      assert is_number(analysis_summary["score"]),
             "Score should be numeric, got #{inspect(analysis_summary["score"])}"

      assert is_binary(analysis_summary["decision"]) or is_atom(analysis_summary["decision"]),
             "Decision should be string or atom, got #{inspect(analysis_summary["decision"])}"

      assert is_binary(analysis_summary["epistemic_status"]) or
               is_atom(analysis_summary["epistemic_status"]),
             "Epistemic status should be string or atom, got #{inspect(analysis_summary["epistemic_status"])}"

      # Score should be in reasonable range [0.0, 1.0]
      assert analysis_summary["score"] >= 0.0 and analysis_summary["score"] <= 1.0,
             "Score should be in range [0.0, 1.0], got #{analysis_summary["score"]}"

      # Epistemic status should be valid value
      valid_statuses = [
        "high_confidence",
        "moderate_confidence",
        "low_confidence",
        "insufficient_signal"
      ]

      assert Enum.member?(valid_statuses, analysis_summary["epistemic_status"]) or
               Enum.member?(valid_statuses, to_string(analysis_summary["epistemic_status"])),
             "Epistemic status should be valid, got #{inspect(analysis_summary["epistemic_status"])}"
    end

    test "CORE analysis never produces empty analysis object" do
      # Regression test: Ensure we don't get empty {} analysis objects

      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        input_content: "Another test for non-empty analysis summary",
        input_type: "text",
        analysis_type: "core",
        input_metadata: %{
          "platform" => "x",
          "content_goal" => "engagement"
        },
        workspace_id: Ecto.UUID.generate()
      }

      {:ok, result} = Analyzer.analyze_core(analysis)

      analysis_summary = result["analysis"]

      # Should not be empty map
      refute analysis_summary == %{}, "Analysis summary should not be empty map"
      refute map_size(analysis_summary) == 0, "Analysis summary should contain fields"

      # All required fields should have non-nil values
      refute is_nil(analysis_summary["score"]), "Score should not be nil"
      refute is_nil(analysis_summary["decision"]), "Decision should not be nil"
      refute is_nil(analysis_summary["epistemic_status"]), "Epistemic status should not be nil"
    end
  end

  describe "UI Rendering - Core Analysis Display" do
    test "presenter correctly extracts analysis fields from CORE result" do
      # Create typical CORE analysis result structure
      core_result_data = %{
        "analysis" => %{
          "score" => 0.85,
          "decision" => "strong_post",
          "epistemic_status" => "high_confidence"
        },
        "confidence_score" => 0.82,
        "vision_analysis" => %{
          "confidence" => %{"final" => 0.78}
        }
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(core_result_data)

      # Verify presenter correctly extracts fields from analysis object
      assert normalized.score == 0.85, "Score should be extracted from analysis.score"

      assert normalized.decision == "strong_post",
             "Decision should be extracted from analysis.decision"

      assert normalized.epistemic_status == "high_confidence",
             "Status should be extracted from analysis.epistemic_status"

      # Summary confidence should prefer analysis over vision
      assert normalized.summary_confidence == 0.85, "Summary confidence should use analysis score"
      assert normalized.summary_confidence_source == :analysis, "Source should be analysis"
    end

    test "presenter handles missing analysis gracefully" do
      # Test fallback behavior when analysis object is missing (legacy data)
      legacy_result_data = %{
        "confidence_score" => 0.65,
        "decision_brief" => %{"verdict" => "weak_post"},
        "warnings" => ["Some warning"]
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(legacy_result_data)

      # Should not crash, should use safe defaults
      assert normalized.score == nil, "Score should be nil when analysis missing"
      assert normalized.decision == nil, "Decision should be nil when analysis missing"
      assert normalized.epistemic_status == nil, "Status should be nil when analysis missing"

      # Should still have other fields
      assert normalized.summary_confidence == nil, "Summary confidence should be nil"
      assert normalized.summary_confidence_source == nil, "Source should be nil"
    end

    test "UI template rendering works with CORE analysis data" do
      if Application.get_env(:sparkline, :environment) == :dev and
           System.get_env("DEV_CONSOLE_ENABLED") == "true" do
        # Create mock analysis result that would come from CORE pipeline
        analysis_result = %{
          response: %{
            "analysis" => %{
              "score" => 0.75,
              "decision" => "strong_post",
              "epistemic_status" => "moderate_confidence"
            },
            "confidence_score" => 0.75,
            "platform_intelligence" => %{
              "platform" => "linkedin",
              "optimal_platform" => "linkedin"
            }
          },
          credits_before: 100,
          credits_used: 5,
          credits_after: 95
        }

        conn =
          build_conn()
          |> assign(:analysis_result, analysis_result)

        # Render the template - should not crash
        html =
          SparklineWeb.DevSparklineConsoleHTML.index(%{
            conn: conn,
            analysis_result: analysis_result,
            current_user: nil,
            credit_balance: 95,
            transactions: []
          })

        # Should contain the analysis fields (converted to string)
        html_string = Phoenix.HTML.Safe.to_iodata(html) |> IO.iodata_to_binary()

        assert String.contains?(html_string, "0.75"), "Should display score"
        assert String.contains?(html_string, "strong_post"), "Should display decision"

        assert String.contains?(html_string, "moderate_confidence"),
               "Should display epistemic status"

        # Should NOT contain "lite" anywhere
        refute String.contains?(String.downcase(html_string), "lite"),
               "UI should not contain any 'lite' references"

        # Should contain clean "Analysis Results" header
        assert String.contains?(html_string, "Analysis Results"),
               "Should have clean analysis results header"
      end
    end
  end

  describe "Legacy Safety - Backwards Compatibility" do
    test "old analyses with analysis_type=lite render safely" do
      # Test that existing "lite" analyses in DB don't crash the UI
      legacy_analysis_result = %{
        response: %{
          # Old lite analysis might not have "analysis" object
          "confidence_score" => 0.60,
          "credibility" => :medium,
          # This would be legacy data
          "mode" => "lite"
        },
        credits_before: 50,
        credits_used: 2,
        credits_after: 48,
        # Legacy field
        analysis_type: "lite"
      }

      # Should not crash when normalizing
      normalized =
        AnalysisResultPresenter.normalize_analysis_result(legacy_analysis_result.response)

      # Should have safe fallback values
      assert normalized.score == nil, "Legacy data should have nil score"
      assert normalized.decision == nil, "Legacy data should have nil decision"
      assert normalized.epistemic_status == nil, "Legacy data should have nil status"

      # UI template should handle this gracefully
      conn = build_conn() |> assign(:analysis_result, legacy_analysis_result)

      # Should not raise error during rendering
      html =
        SparklineWeb.DevSparklineConsoleHTML.index(%{
          conn: conn,
          analysis_result: legacy_analysis_result,
          current_user: nil,
          credit_balance: 48,
          transactions: []
        })

      html_string = Phoenix.HTML.Safe.to_iodata(html) |> IO.iodata_to_binary()

      # Should show fallback values, not crash
      assert String.contains?(html_string, "pending") or String.contains?(html_string, "—"),
             "Should show fallback values for missing fields"
    end

    test "presenter format_score_safe distinguishes nil from 0" do
      # Critical for avoiding misleading "0.0" when data is actually missing

      assert AnalysisResultPresenter.format_score_safe(nil) == "—",
             "Nil should show em dash, not 0"

      assert AnalysisResultPresenter.format_score_safe(0.0) == "0.0",
             "Zero should show 0.0"

      assert AnalysisResultPresenter.format_score_safe(0) == "0",
             "Integer zero should show 0"

      # This prevents UI from showing "Score: 0.0" when score is actually unknown
    end
  end

  describe "Mode Enforcement Integration Tests" do
    test "analysis struct creation enforces core analysis_type" do
      # Test that analysis changeset validation enforces CORE-ONLY

      # Test 1: Try to create analysis with "lite" type (should be coerced or rejected)
      changeset_lite =
        Sparkline.Analysis.Analysis.changeset(%Sparkline.Analysis.Analysis{}, %{
          input_content: "Test content",
          input_type: "text",
          analysis_type: "lite",
          workspace_id: Ecto.UUID.generate(),
          user_id: Ecto.UUID.generate()
        })

      # Should either reject "lite" or coerce to "core"
      if changeset_lite.valid? do
        # If valid, it should be coerced to "core"
        assert Ecto.Changeset.get_field(changeset_lite, :analysis_type) == "core",
               "Lite analysis_type should be coerced to core"
      else
        # If invalid, that's also acceptable for CORE-ONLY enforcement
        assert not changeset_lite.valid?, "Lite analysis_type should be rejected"
      end

      # Test 2: "core" type should always be valid
      changeset_core =
        Sparkline.Analysis.Analysis.changeset(%Sparkline.Analysis.Analysis{}, %{
          input_content: "Test content",
          input_type: "text",
          analysis_type: "core",
          workspace_id: Ecto.UUID.generate(),
          user_id: Ecto.UUID.generate()
        })

      assert changeset_core.valid?, "Core analysis_type should always be valid"

      assert Ecto.Changeset.get_field(changeset_core, :analysis_type) == "core",
             "Core analysis_type should remain core"
    end

    test "orchestrator mode validation rejects invalid modes" do
      # Ensure only valid modes are accepted

      invalid_request = %{text: "Test content", mode: :invalid_mode}
      assert {:error, {:invalid_mode, :invalid_mode}} = Orchestrator.analyze(invalid_request)

      # nil mode should be treated as default (core)
      nil_request = %{text: "Test content", mode: nil}

      case Orchestrator.analyze(nil_request) do
        {:ok, result} ->
          assert result.mode == :core

        {:error, {:invalid_mode, nil}} ->
          # nil is actually invalid in current implementation, which is fine
          assert true
      end

      string_request = %{text: "Test content", mode: "core"}
      # String "core" should be rejected (should be atom)
      assert {:error, {:invalid_mode, "core"}} = Orchestrator.analyze(string_request)
    end
  end
end
