defmodule SparklineWeb.AppAnalyzeControllerBasicTest do
  use SparklineWeb.ConnCase, async: false

  describe "POST /app/analyze" do
    test "requires authentication", %{conn: conn} do
      conn =
        post(conn, "/app/analyze", %{
          "content" => "Test content",
          "platform" => "x"
        })

      assert redirected_to(conn) == "/auth/log-in"
      assert get_flash(conn, :error) == "You must be logged in to access this page"
    end

    test "redirects to app page after submission with authentication", %{conn: conn} do
      # Create a logged-in user session
      user = %{id: "user_123", email: "test@example.com"}

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, "valid_token")
        |> assign(:current_user, user)

      conn =
        post(conn, "/app/analyze", %{
          "content" => "Great content for social media",
          "platform" => "x"
        })

      assert redirected_to(conn) == "/app"
    end

    test "handles empty content validation", %{conn: conn} do
      user = %{id: "user_123", email: "test@example.com"}

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, "valid_token")
        |> assign(:current_user, user)

      conn =
        post(conn, "/app/analyze", %{
          "content" => "",
          "platform" => "x"
        })

      assert redirected_to(conn) == "/app"
      assert get_flash(conn, :error) == "Content is required and must be non-empty"
    end

    test "accepts file upload parameter", %{conn: conn} do
      user = %{id: "user_123", email: "test@example.com"}

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, "valid_token")
        |> assign(:current_user, user)

      upload = %Plug.Upload{
        path: "test/fixtures/test.jpg",
        content_type: "image/jpeg",
        filename: "test.jpg"
      }

      # Create a temporary test file
      File.mkdir_p!("test/fixtures")
      File.write!("test/fixtures/test.jpg", "fake_image")

      conn =
        post(conn, "/app/analyze", %{
          "content" => "Test with image",
          "platform" => "x",
          "image" => upload
        })

      assert redirected_to(conn) == "/app"

      # Cleanup
      File.rm!("test/fixtures/test.jpg")
    end

    test "handles both image URL and file upload parameters", %{conn: conn} do
      user = %{id: "user_123", email: "test@example.com"}

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, "valid_token")
        |> assign(:current_user, user)

      upload = %Plug.Upload{
        path: "test/fixtures/priority.jpg",
        content_type: "image/jpeg",
        filename: "priority.jpg"
      }

      # Create a temporary test file
      File.mkdir_p!("test/fixtures")
      File.write!("test/fixtures/priority.jpg", "priority_image")

      conn =
        post(conn, "/app/analyze", %{
          "content" => "Test with both image options",
          "platform" => "instagram",
          "image" => upload,
          "image_url" => "https://example.com/ignored.jpg"
        })

      assert redirected_to(conn) == "/app"

      # Cleanup
      File.rm!("test/fixtures/priority.jpg")
    end

    test "rejects unsupported file types", %{conn: conn} do
      user = %{id: "user_123", email: "test@example.com"}

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, "valid_token")
        |> assign(:current_user, user)

      upload = %Plug.Upload{
        path: "test/fixtures/invalid.gif",
        content_type: "image/gif",
        filename: "invalid.gif"
      }

      conn =
        post(conn, "/app/analyze", %{
          "content" => "Test with invalid image type",
          "platform" => "x",
          "image" => upload
        })

      assert redirected_to(conn) == "/app"
      assert get_flash(conn, :error) == "Only PNG, JPEG, and WebP images are supported"
    end
  end
end
