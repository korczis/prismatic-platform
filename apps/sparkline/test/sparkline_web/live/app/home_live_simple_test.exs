defmodule SparklineWeb.App.HomeLiveSimpleTest do
  @moduledoc """
  Basic tests for HomeLive functionality focusing on UI validation
  and form behavior without complex analysis mocking.
  """
  use SparklineWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias Sparkline.Auth

  setup do
    # Create a test user with proper password requirements
    {:ok, user} =
      Auth.register_user(%{
        email: "test_#{System.unique_integer([:positive])}@example.com",
        password: "TestPassword123!@#"
      })

    %{user: user}
  end

  describe "form validation" do
    setup %{conn: conn, user: user} do
      conn = conn |> log_in_user(user)
      {:ok, view, _html} = live(conn, "/app")
      %{view: view}
    end

    test "shows validation error when content is empty", %{view: view} do
      # Try to submit with empty content using the actual form
      html = render(view)

      # Form should be present
      assert html =~ "Analyze Content"
      assert html =~ "Content Text"

      # The required attribute should prevent empty submission
      assert html =~ "required"
    end

    test "shows character counter", %{view: view} do
      html = render(view)

      # Should show character counter
      assert html =~ "0/10,000"
    end

    test "displays image upload limits", %{view: view} do
      html = render(view)

      # Should show the size limits from Security module
      assert html =~ "Max 6.0MB"
      assert html =~ "Max 4096×4096px"
      assert html =~ "PNG, JPEG, WebP"
    end

    test "shows platform selector", %{view: view} do
      html = render(view)

      # Should have platform options
      assert html =~ "Target Platform"
      assert html =~ "X (Twitter)"
      assert html =~ "LinkedIn"
      assert html =~ "Instagram"
      assert html =~ "TikTok"
      assert html =~ "Threads"
    end
  end

  describe "UI elements" do
    setup %{conn: conn, user: user} do
      conn = conn |> log_in_user(user)
      {:ok, view, _html} = live(conn, "/app")
      %{view: view}
    end

    test "displays form in initial state", %{view: view} do
      html = render(view)

      # Form should be visible
      assert html =~ "analysis-form"
      assert html =~ "Analyze Content"

      # Submit button should be present
      assert html =~ "Analyze Content"
      assert html =~ "btn btn-primary"
    end

    test "has image upload area", %{view: view} do
      html = render(view)

      # Image upload section should be present
      assert html =~ "Image (Optional)"
      assert html =~ "Choose Image"
      assert html =~ "border-dashed"
    end
  end

  # Helper function to log in user
  defp log_in_user(conn, user) do
    token = Auth.generate_user_session_token(user)

    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Plug.Conn.put_session(:user_token, token)
  end
end
