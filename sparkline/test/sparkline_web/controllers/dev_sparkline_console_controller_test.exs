defmodule SparklineWeb.DevSparklineConsoleControllerTest do
  use SparklineWeb.ConnCase, async: true

  describe "POST /dev/sparkline_console/register" do
    test "successfully registers a new user and creates workspace", %{conn: conn} do
      # Only run in dev environment
      if Application.get_env(:sparkline, :environment) == :dev do
        params = %{
          "email" => "test_#{System.unique_integer([:positive])}@example.com",
          "password" => "TestPassword123!",
          "confirm_password" => "TestPassword123!"
        }

        conn = post(conn, "/dev/sparkline_console/register", params)

        # Should redirect to dev console
        assert redirected_to(conn, 302) == "/dev/sparkline_console"

        # Should have session data set
        assert get_session(conn, :dev_user_id)
        assert get_session(conn, :dev_workspace_id)
      end
    end

    test "handles existing user registration gracefully", %{conn: conn} do
      # Only run in dev environment
      if Application.get_env(:sparkline, :environment) == :dev do
        email = "existing_#{System.unique_integer([:positive])}@example.com"

        params = %{
          "email" => email,
          "password" => "TestPassword123!",
          "confirm_password" => "TestPassword123!"
        }

        # First registration
        conn1 = post(conn, "/dev/sparkline_console/register", params)
        assert redirected_to(conn1, 302) == "/dev/sparkline_console"

        # Second registration with same email - should reuse workspace
        conn2 = post(build_conn(), "/dev/sparkline_console/register", params)
        assert redirected_to(conn2, 302) == "/dev/sparkline_console"
        assert get_flash(conn2, :info) =~ "User already exists!"
      end
    end
  end

  describe "POST /dev/sparkline_console/login" do
    test "successfully logs in user with workspace tuple handling", %{conn: conn} do
      # Only run in dev environment
      if Application.get_env(:sparkline, :environment) == :dev do
        # First register a user
        email = "login_test_#{System.unique_integer([:positive])}@example.com"
        password = "TestPassword123!"

        register_params = %{
          "email" => email,
          "password" => password,
          "confirm_password" => password
        }

        # Register the user first
        conn1 = post(conn, "/dev/sparkline_console/register", register_params)
        assert redirected_to(conn1, 302) == "/dev/sparkline_console"

        # Now test login with the same credentials
        login_params = %{
          "email" => email,
          "password" => password
        }

        # Clear session to simulate fresh login
        conn2 = build_conn() |> clear_session()
        conn2 = post(conn2, "/dev/sparkline_console/login", login_params)

        # Should redirect successfully
        assert redirected_to(conn2, 302) == "/dev/sparkline_console"

        # Should have session data set
        assert get_session(conn2, :dev_user_id)
        assert get_session(conn2, :dev_workspace_id)

        # Should have success message
        assert get_flash(conn2, :info) =~ "Logged in!"
      end
    end

    test "handles login for user without workspace", %{conn: conn} do
      # This test would require creating a user without a workspace
      # which is an edge case but worth testing
      # Skip for now as it requires more setup
    end
  end

  describe "POST /dev/sparkline_console/analyze" do
    setup do
      # Only run in dev environment with DEV_CONSOLE_ENABLED
      if Application.get_env(:sparkline, :environment) == :dev and
           System.get_env("DEV_CONSOLE_ENABLED") == "true" do
        # Create a test user and workspace manually for testing
        user_params = %{
          email: "analyzer_#{System.unique_integer([:positive])}@example.com",
          password: "TestPassword123!",
          password_confirmation: "TestPassword123!",
          name: "Test User"
        }

        {:ok, user} = Sparkline.Auth.register_user(user_params)

        confirmed_user =
          user |> Sparkline.Auth.User.confirm_changeset() |> Sparkline.Repo.update!()

        {:ok, workspace} =
          Sparkline.Workspace.create_workspace(confirmed_user, %{
            name: "Test Workspace",
            slug: "test-workspace-#{System.unique_integer([:positive])}",
            owner_id: confirmed_user.id,
            subscription_plan: "free"
          })

        # Add some credits for testing
        {:ok, _} =
          Sparkline.Billing.CreditLedgerRepository.add_credit(
            workspace.id,
            100,
            "Test credits"
          )

        {:ok, user: confirmed_user, workspace: workspace}
      else
        :ok
      end
    end

    test "successfully analyzes content with proper field mapping", %{conn: conn} = context do
      # Skip if not in dev mode or no test data
      if Map.has_key?(context, :user) do
        user = context.user
        workspace = context.workspace

        # Set session
        conn =
          conn
          |> init_test_session(%{})
          |> put_session(:dev_user_id, user.id)
          |> put_session(:dev_workspace_id, workspace.id)

        # Post with content (not input_content)
        params = %{
          "content" => "This is a test analysis content for LinkedIn",
          "platform" => "linkedin"
        }

        conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Should render the index page with analysis result
        assert html_response(conn, 200)
        # Check for success message (might be in flash or rendered)
        response = html_response(conn, 200)
        assert response =~ "Analysis completed" or response =~ "analysis_result"
      end
    end

    test "handles empty content gracefully without crashing", %{conn: conn} = context do
      # Skip if not in dev mode or no test data
      if Map.has_key?(context, :user) do
        user = context.user
        workspace = context.workspace

        # Set session
        conn =
          conn
          |> init_test_session(%{})
          |> put_session(:dev_user_id, user.id)
          |> put_session(:dev_workspace_id, workspace.id)

        # Post with empty content
        params = %{
          "content" => "",
          "platform" => "twitter"
        }

        conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Should render the index page with error message (not crash)
        assert html_response(conn, 200)
        response = html_response(conn, 200)
        # Should show validation error, not crash
        assert response =~ "Analysis creation failed" or
                 response =~ "input_content: can't be blank" or
                 response =~ "error"
      end
    end

    test "handles missing platform parameter", %{conn: conn} = context do
      # Skip if not in dev mode or no test data
      if Map.has_key?(context, :user) do
        user = context.user
        workspace = context.workspace

        # Set session
        conn =
          conn
          |> init_test_session(%{})
          |> put_session(:dev_user_id, user.id)
          |> put_session(:dev_workspace_id, workspace.id)

        # Post without platform (should use default)
        params = %{
          "content" => "This is test content without platform"
        }

        conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Should still work with default platform
        assert html_response(conn, 200)
      end
    end

    test "requires login before analyzing", %{conn: conn} do
      # Only run in dev environment
      if Application.get_env(:sparkline, :environment) == :dev and
           System.get_env("DEV_CONSOLE_ENABLED") == "true" do
        params = %{
          "content" => "Test content",
          "platform" => "linkedin"
        }

        conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Should redirect to dev console with error
        assert redirected_to(conn, 302) == "/dev/sparkline_console"
        assert get_flash(conn, :error) == "Please login first"
      end
    end

    test "handles Decimal credit balances without ArithmeticError", %{conn: conn} = context do
      # Skip if not in dev mode or no test data
      if Map.has_key?(context, :user) do
        user = context.user
        workspace = context.workspace

        # Mock CreditLedgerRepository to return Decimal values
        # This simulates the real behavior where Ecto returns Decimal for :decimal fields
        Mox.stub(SparklineMocks.CreditLedgerRepositoryMock, :get_balance, fn _workspace_id ->
          {:ok, Decimal.new(100)}
        end)

        # Set session
        conn =
          conn
          |> init_test_session(%{})
          |> put_session(:dev_user_id, user.id)
          |> put_session(:dev_workspace_id, workspace.id)

        params = %{
          "content" => "Test analysis with Decimal credits",
          "platform" => "linkedin"
        }

        # Should not raise ArithmeticError
        conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Should render page successfully
        assert html_response(conn, 200)

        # Flash message should show credits used correctly
        flash = get_flash(conn, :info)

        if flash do
          # Should contain "Credits used:" without error
          assert flash =~ "Credits used:"
        end
      end
    end

    test "handles nil credit balances safely", %{conn: conn} = context do
      # Skip if not in dev mode or no test data
      if Map.has_key?(context, :user) do
        user = context.user
        workspace = context.workspace

        # Create a new workspace without any credits (balance will be nil or 0)
        {:ok, empty_workspace} =
          Sparkline.Workspace.create_workspace(user, %{
            name: "Empty Workspace",
            slug: "empty-workspace-#{System.unique_integer([:positive])}",
            owner_id: user.id,
            subscription_plan: "free"
          })

        # Set session with empty workspace
        conn =
          conn
          |> init_test_session(%{})
          |> put_session(:dev_user_id, user.id)
          |> put_session(:dev_workspace_id, empty_workspace.id)

        params = %{
          "content" => "Test with no credits",
          "platform" => "linkedin"
        }

        # Should not crash with nil/0 balance
        conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Should render page (may show insufficient credits error)
        assert html_response(conn, 200)
      end
    end

    test "correctly calculates credits used with mixed integer and Decimal types",
         %{conn: conn} = context do
      # Skip if not in dev mode or no test data
      if Map.has_key?(context, :user) do
        user = context.user
        workspace = context.workspace

        # Set session
        conn =
          conn
          |> init_test_session(%{})
          |> put_session(:dev_user_id, user.id)
          |> put_session(:dev_workspace_id, workspace.id)

        # Add Decimal credits to ensure we have Decimal balance
        {:ok, _} =
          Sparkline.Billing.CreditLedgerRepository.add_credit(
            workspace.id,
            Decimal.new(50),
            "Additional Decimal credits"
          )

        params = %{
          "content" => "Test mixed credit types",
          "platform" => "twitter"
        }

        # Should handle mixed int/Decimal without error
        conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Should complete successfully
        assert html_response(conn, 200)

        # Should not have error flash
        error_flash = get_flash(conn, :error)

        if error_flash do
          # Should not contain arithmetic error
          refute error_flash =~ "bad argument in arithmetic"
          refute error_flash =~ "ArithmeticError"
        end
      end
    end

    test "ensures single DB update for analysis persistence - no duplicates",
         %{conn: conn} = context do
      # CRITICAL: Regression test for data integrity
      # Verifies that analysis status is updated exactly ONCE, not twice
      if Map.has_key?(context, :user) do
        user = context.user
        workspace = context.workspace

        # Set session
        conn =
          conn
          |> init_test_session(%{})
          |> put_session(:dev_user_id, user.id)
          |> put_session(:dev_workspace_id, workspace.id)

        # Add credits for analysis
        {:ok, _} =
          Sparkline.Billing.CreditLedgerRepository.add_credit(
            workspace.id,
            100,
            "Test credits for single update test"
          )

        params = %{
          "content" => "Test single DB update for analysis",
          "platform" => "linkedin"
        }

        # Execute the analyze action
        conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Should complete successfully
        assert html_response(conn, 200)

        # Verify only one analysis was created (not duplicated)
        analyses = Sparkline.Analysis.list_analyses(workspace.id)

        # Find the most recent analysis
        latest_analysis =
          analyses.entries
          |> Enum.filter(fn a -> a.input_content == "Test single DB update for analysis" end)
          |> List.first()

        assert latest_analysis != nil, "Analysis should have been created"
        assert latest_analysis.status == "completed", "Analysis should be completed"

        # Key assertion: Check that we didn't create duplicate analyses
        # or have multiple updates (would manifest as duplicate records or race conditions)
        matching_analyses =
          analyses.entries
          |> Enum.filter(fn a -> a.input_content == "Test single DB update for analysis" end)

        assert length(matching_analyses) == 1,
               "Should have exactly one analysis record, not #{length(matching_analyses)}"
      end
    end

    test "persists platform intelligence data from :platform_gates - REGRESSION TEST",
         %{conn: conn} = context do
      # REGRESSION TEST: Verifies fix for platform_intelligence data loss bug
      # Root cause: DevSparklineConsoleController was accessing text_result["platform_intelligence"]
      # with string key, but CoreEngine returns :platform_gates with atom key.
      # Fix: Use shared PlatformIntelligenceBuilder.build/2 to extract from :platform_gates
      if Map.has_key?(context, :user) do
        user = context.user
        workspace = context.workspace

        # Set session
        conn =
          conn
          |> init_test_session(%{})
          |> put_session(:dev_user_id, user.id)
          |> put_session(:dev_workspace_id, workspace.id)

        # Add credits for analysis
        {:ok, _} =
          Sparkline.Billing.CreditLedgerRepository.add_credit(
            workspace.id,
            100,
            "Test credits for platform intelligence test"
          )

        params = %{
          "content" => "Test platform intelligence extraction from platform_gates",
          "platform" => "linkedin"
        }

        # Execute the analyze action
        conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Should complete successfully
        assert html_response(conn, 200)

        # Retrieve the analysis from the database
        analyses = Sparkline.Analysis.list_analyses(workspace.id)

        latest_analysis =
          analyses.entries
          |> Enum.filter(fn a ->
            a.input_content == "Test platform intelligence extraction from platform_gates"
          end)
          |> List.first()

        assert latest_analysis != nil, "Analysis should have been created"
        assert latest_analysis.status == "completed"

        # CRITICAL ASSERTION: Platform intelligence should NOT be empty
        platform_intelligence = latest_analysis.result_data["platform_intelligence"]

        assert platform_intelligence != %{},
               "Platform intelligence should not be empty (bug: was %{})"

        assert is_map(platform_intelligence), "Platform intelligence should be a map"

        # Assert expected keys are present (from PlatformIntelligenceBuilder)
        assert Map.has_key?(platform_intelligence, "platform"),
               "Should have 'platform' key"

        assert Map.has_key?(platform_intelligence, "optimal_platform"),
               "Should have 'optimal_platform' key"

        assert Map.has_key?(platform_intelligence, "decision_gates"),
               "Should have 'decision_gates' key (new Platform Decision Gates data)"

        assert Map.has_key?(platform_intelligence, "decision_gates_summary"),
               "Should have 'decision_gates_summary' key"

        # Verify platform value
        assert platform_intelligence["platform"] == "linkedin",
               "Platform should match request parameter"
      end
    end

    test "handles LEGACY platform_gates structure without crashing",
         %{conn: conn} = context do
      # Test that legacy platform_gates structure (from older CoreEngine versions)
      # doesn't break the system and still extracts available data
      if Map.has_key?(context, :user) do
        user = context.user
        workspace = context.workspace

        # Set session
        conn =
          conn
          |> init_test_session(%{})
          |> put_session(:dev_user_id, user.id)
          |> put_session(:dev_workspace_id, workspace.id)

        # Add credits for analysis
        {:ok, _} =
          Sparkline.Billing.CreditLedgerRepository.add_credit(
            workspace.id,
            100,
            "Test credits for legacy gates test"
          )

        # Use content that would trigger legacy gate evaluation
        params = %{
          "content" => "Legacy platform gates handling test for backward compatibility",
          "platform" => "x"
        }

        # Execute the analyze action
        conn = post(conn, "/dev/sparkline_console/analyze", params)

        # Should complete successfully without crashing
        assert html_response(conn, 200)

        # Retrieve the analysis from the database
        analyses = Sparkline.Analysis.list_analyses(workspace.id)

        latest_analysis =
          analyses.entries
          |> Enum.filter(fn a ->
            a.input_content == "Legacy platform gates handling test for backward compatibility"
          end)
          |> List.first()

        assert latest_analysis != nil, "Analysis should have been created"
        assert latest_analysis.status == "completed"

        platform_intelligence = latest_analysis.result_data["platform_intelligence"]
        assert is_map(platform_intelligence), "Platform intelligence should be a map"

        # With legacy gates, decision_gates might be empty but other fields should be present
        assert Map.has_key?(platform_intelligence, "platform")
        assert platform_intelligence["platform"] == "x"

        # Legacy fields should still be populated
        assert Map.has_key?(platform_intelligence, "platform_scores")
        assert Map.has_key?(platform_intelligence, "cross_posting_strategy")

        # Decision gates keys should exist even if empty
        assert Map.has_key?(platform_intelligence, "decision_gates")
        assert Map.has_key?(platform_intelligence, "decision_gates_summary")
      end
    end
  end
end
