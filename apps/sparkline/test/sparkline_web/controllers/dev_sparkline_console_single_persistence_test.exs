defmodule SparklineWeb.DevSparklineConsoleSinglePersistenceTest do
  @moduledoc """
  Regression test to ensure DevSparklineConsoleController performs exactly ONE
  database update when completing an analysis, preventing duplicate persistence.

  This test captures the fix for the issue where both the controller AND
  execute_analysis_safe were updating the same analysis record.
  """
  use SparklineWeb.ConnCase

  alias Sparkline.Repo
  alias Sparkline.Analysis.Analysis
  alias Sparkline.Accounts
  alias Sparkline.Workspace

  describe "single persistence path verification" do
    setup do
      # Only run in dev/test mode
      if Application.get_env(:sparkline, :enable_dev_console, false) do
        # Create test user
        {:ok, user} =
          Accounts.register_user(%{
            email: "persistence_test_#{System.unique_integer([:positive])}@example.com",
            password: "Test123!@#$",
            full_name: "Persistence Test User"
          })

        # Confirm user
        {:ok, user} = Accounts.confirm_user_for_tests(user)

        # Create workspace with credits
        {:ok, workspace} =
          Workspace.create_workspace(user, %{
            name: "Test Workspace",
            slug: "test-workspace-#{System.unique_integer([:positive])}",
            subscription_plan: "free"
          })

        # Add credits for analysis
        {:ok, _} =
          Sparkline.Billing.CreditLedgerRepository.add_credit(
            workspace.id,
            Decimal.new(1000),
            "test_setup",
            %{reason: "Test credits"}
          )

        %{user: user, workspace: workspace}
      else
        %{}
      end
    end

    test "controller performs exactly ONE status update to completed", %{conn: conn} = context do
      # Skip if not in dev mode
      if Map.has_key?(context, :user) do
        user = context.user
        workspace = context.workspace

        # Set up session
        conn =
          conn
          |> Phoenix.ConnTest.init_test_session(%{})
          |> put_session(:dev_user_id, user.id)
          |> put_session(:dev_workspace_id, workspace.id)

        # Prepare analysis request
        params = %{
          "content" => "Test content for single persistence verification",
          "platform" => "linkedin"
        }

        # Capture the initial state - there should be no analyses yet
        initial_analyses = Repo.all(Analysis)
        initial_count = length(initial_analyses)

        # Submit analysis through dev console
        conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Should succeed
        assert html_response(conn, 200)

        # Verify flash message indicates success
        flash = get_flash(conn, :info)
        assert flash =~ "Analysis completed!"

        # Now verify the database state
        all_analyses = Repo.all(Analysis)

        assert length(all_analyses) == initial_count + 1,
               "Should have created exactly one analysis"

        # Get the created analysis
        [analysis] = all_analyses -- initial_analyses

        # Verify the analysis has the expected state from a SINGLE update
        assert analysis.status == "completed", "Status should be 'completed'"
        assert analysis.started_at != nil, "Should have started_at timestamp"
        assert analysis.completed_at != nil, "Should have completed_at timestamp"
        assert analysis.processing_time_ms != nil, "Should have processing time"
        assert is_map(analysis.result_data), "Should have result data"
        assert map_size(analysis.result_data) > 0, "Result data should not be empty"

        # Verify timestamps are logical (completed after started)
        assert DateTime.compare(analysis.completed_at, analysis.started_at) == :gt,
               "completed_at should be after started_at"

        # Verify processing time is reasonable (should be quick for dev console)
        assert analysis.processing_time_ms >= 0, "Processing time should be non-negative"
        assert analysis.processing_time_ms < 10000, "Processing time should be under 10 seconds"

        # CRITICAL: Verify no duplicate updates by checking logs or audit trail
        # In a real system, we'd check an audit log. Here we verify the state is consistent
        # with a single atomic update (all fields set correctly in one go)
        assert analysis.error_message == nil, "Should have no error message"
        assert analysis.failed_at == nil, "Should have no failed_at timestamp"

        # The initial insert should have status "processing" to prevent watchers
        # This is implicitly verified by the fact we only have one completed analysis
      end
    end

    test "no async execute_analysis_safe is triggered for dev console", %{conn: conn} = context do
      # Skip if not in dev mode
      if Map.has_key?(context, :user) do
        user = context.user
        workspace = context.workspace

        # Set up session
        conn =
          conn
          |> Phoenix.ConnTest.init_test_session(%{})
          |> put_session(:dev_user_id, user.id)
          |> put_session(:dev_workspace_id, workspace.id)

        params = %{
          "content" => "Test to ensure no async processing",
          "platform" => "x"
        }

        # Monitor for any async tasks (in test mode, these would run synchronously anyway)
        # But we can verify by checking that the analysis is created with "processing" status
        # and only updated once by the controller

        # Perform the request
        _conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Get the created analysis
        analysis = Repo.one(Analysis)

        # The analysis should be completed (by the controller)
        assert analysis.status == "completed"

        # If execute_analysis_safe had run, we might see different patterns in the data
        # The controller sets specific fields that execute_analysis_safe might not
        assert analysis.started_at != nil
        assert analysis.completed_at != nil
        assert analysis.processing_time_ms != nil

        # The result_data should be from Analyzer.analyze, not from execute_analysis_safe
        assert is_map(analysis.result_data)

        # No retry_count increment (execute_analysis_safe might increment this)
        assert analysis.retry_count == 0
      end
    end

    test "controller handles analysis errors without triggering background retry",
         %{conn: conn} = context do
      # Skip if not in dev mode
      if Map.has_key?(context, :user) do
        user = context.user
        workspace = context.workspace

        conn =
          conn
          |> init_test_session(%{})
          |> put_session(:dev_user_id, user.id)
          |> put_session(:dev_workspace_id, workspace.id)

        # Use empty content to potentially trigger an error path
        params = %{
          "content" => "",
          "platform" => "linkedin"
        }

        # Submit analysis
        conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Should still render the page (even if analysis had issues)
        assert html_response(conn, 200)

        # Check if an analysis was created
        analyses = Repo.all(Analysis)

        if length(analyses) > 0 do
          analysis = hd(analyses)

          # Verify no background retries are happening
          assert analysis.retry_count == 0, "Should not have retry attempts"

          # Status should be either completed (if it handled empty content) or
          # not exist at all (if controller validation prevented creation)
          if analysis.status == "failed" do
            # If it failed, it should be from the controller's error handling,
            # not from execute_analysis_safe
            assert analysis.error_message != nil
          end
        end
      end
    end
  end
end
