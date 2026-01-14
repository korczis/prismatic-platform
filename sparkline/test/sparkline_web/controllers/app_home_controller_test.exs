defmodule SparklineWeb.AppHomeControllerTest do
  use SparklineWeb.ConnCase

  setup do
    # Create a logged-in user session
    user = %{id: "user_123", email: "test@example.com"}

    conn =
      build_conn()
      |> init_test_session(%{})
      |> put_session(:user_token, "valid_token")
      |> assign(:current_user, user)

    {:ok, conn: conn, user: user}
  end

  describe "index" do
    test "requires authentication" do
      # Create a fresh connection without auth
      conn = build_conn()
      conn = get(conn, "/app")
      assert redirected_to(conn) == "/auth/log-in"
    end

    test "renders form when authenticated", %{conn: conn} do
      conn = get(conn, "/app")

      assert html_response(conn, 200) =~ "Content Analysis"
      assert html_response(conn, 200) =~ "Content Text"
      assert html_response(conn, 200) =~ "Target Platform"
      assert html_response(conn, 200) =~ "Upload Image File"
      assert html_response(conn, 200) =~ "Image URL"
    end

    test "displays analysis result from session", %{conn: conn} do
      analysis_result = %{
        "verdict" => "Post with confidence",
        "explanation" => "High engagement potential",
        "confidence" => 0.85,
        "viral_potential" => 0.65,
        "recommendations" => ["Add hashtags", "Post during peak hours"]
      }

      conn =
        conn
        |> put_session(:analysis_result, analysis_result)
        |> get("/app")

      assert html_response(conn, 200) =~ "Analysis Result"
      assert html_response(conn, 200) =~ "Post with confidence"
      assert html_response(conn, 200) =~ "High engagement potential"
      assert html_response(conn, 200) =~ "85%"
      assert html_response(conn, 200) =~ "65%"
      assert html_response(conn, 200) =~ "Add hashtags"
      assert html_response(conn, 200) =~ "Post during peak hours"
    end

    test "clears analysis result from session after display", %{conn: conn} do
      analysis_result = %{
        "verdict" => "Post with confidence",
        "explanation" => "High engagement potential",
        "confidence" => 0.85,
        "viral_potential" => 0.65
      }

      conn =
        conn
        |> put_session(:analysis_result, analysis_result)
        |> get("/app")

      # Result should be displayed
      assert html_response(conn, 200) =~ "Analysis Result"

      # Session should be cleared
      assert get_session(conn, :analysis_result) == nil
    end
  end

  describe "clear" do
    test "clears session and redirects", %{conn: conn} do
      conn =
        conn
        |> put_session(:analysis_result, %{"some" => "data"})
        |> post("/app/clear")

      assert redirected_to(conn) == "/app"
      assert get_session(conn, :analysis_result) == nil
    end
  end
end
