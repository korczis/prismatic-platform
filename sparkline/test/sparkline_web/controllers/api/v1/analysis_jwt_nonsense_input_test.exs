defmodule SparklineWeb.Api.V1.AnalysisJwtNonsenseInputTest do
  @moduledoc """
  Test that the JWT analyze endpoint properly rejects nonsense input
  with HTTP 400 Bad Request instead of returning fake analysis.

  This test addresses the issue where "blhbhlbkb" and similar nonsense
  input was returning HTTP 200 OK with fake analysis results.
  """
  use SparklineWeb.ConnCase, async: false

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  alias Sparkline.Auth

  @analyze_path "/api/v1/analyze_jwt"

  setup do
    # Create user and workspace
    user = user_fixture()
    workspace = workspace_fixture(user)

    # Create workspace membership for the user
    {:ok, _membership} = Sparkline.Workspace.create_membership(workspace, user, "owner")

    # Add credits to the workspace for testing
    {:ok, _} =
      Sparkline.Billing.CreditLedgerRepository.add_credit(
        workspace.id,
        10,
        "Test setup credits"
      )

    # Generate JWT token for user
    {:ok, token, _claims} = Auth.Guardian.encode_and_sign(user)

    {:ok, user: user, workspace: workspace, token: token}
  end

  describe "nonsense input handling" do
    test "rejects obvious nonsense input with HTTP 400", %{
      workspace: workspace,
      token: token
    } do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_path, %{
          "content" => "blhbhlbkb",
          "platform" => "x"
        })

      # Should return HTTP 400 Bad Request, not 200 OK
      assert %{"error" => error} = json_response(conn, 400)
      assert error["code"] == "invalid_content"
      assert error["message"] =~ "too short"
      assert error["details"]["suggestion"] =~ "descriptive content"
    end

    test "rejects keyboard mashing with HTTP 400", %{
      workspace: workspace,
      token: token
    } do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_path, %{
          "content" => "asdfasdfasdf",
          "platform" => "x"
        })

      # Should return HTTP 400 Bad Request
      assert %{"error" => error} = json_response(conn, 400)
      assert error["code"] == "invalid_content"
      assert error["details"]["suggestion"] =~ "real content"
    end

    test "rejects repeated sequence keyboard mashing with HTTP 400", %{
      workspace: workspace,
      token: token
    } do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_path, %{
          "content" => "asfdasfasfasf",
          "platform" => "x"
        })

      # Should return HTTP 400 Bad Request for repeated sequences
      assert %{"error" => error} = json_response(conn, 400)
      assert error["code"] == "invalid_content"
      assert error["details"]["suggestion"] =~ "real content"
    end

    test "accepts valid content with HTTP 200", %{
      workspace: workspace,
      token: token
    } do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post(@analyze_path, %{
          "content" => "This is a real sentence for analysis",
          "platform" => "x"
        })

      # Should return HTTP 200 OK with real analysis
      assert %{"analysis" => analysis} = json_response(conn, 200)

      assert analysis["decision"] in [
               "post",
               "review",
               "no-post",
               "needs_revision",
               "do_not_post"
             ]

      # Should NOT have epistemic_status of "nonsense_input"
      refute analysis["epistemic_status"] == "nonsense_input"
    end
  end
end
