defmodule SparklineWeb.SparklineAnalyzeStrictModeTest do
  use SparklineWeb.ConnCase
  import Phoenix.ConnTest

  describe "strict mode error handling (VISION_NO_MOCK=1)" do
    setup do
      # Save original env vars
      original_no_mock = System.get_env("VISION_NO_MOCK")
      original_provider = System.get_env("VISION_PROVIDER")
      original_anthropic_key = System.get_env("ANTHROPIC_API_KEY")
      original_openai_key = System.get_env("OPENAI_API_KEY")

      on_exit(fn ->
        # Restore original env vars
        restore_env("VISION_NO_MOCK", original_no_mock)
        restore_env("VISION_PROVIDER", original_provider)
        restore_env("ANTHROPIC_API_KEY", original_anthropic_key)
        restore_env("OPENAI_API_KEY", original_openai_key)
      end)

      :ok
    end

    test "returns 503 with vision_provider_required when no keys in strict mode", %{conn: conn} do
      System.put_env("VISION_NO_MOCK", "1")
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")

      request_body = %{
        "image_url" => "https://example.com/test.png",
        "platform" => "instagram"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", Jason.encode!(request_body))

      assert %{
               "error" => %{
                 "code" => "vision_provider_required",
                 "message" => "No vision provider available",
                 "details" => details
               }
             } = json_response(conn, 503)

      assert details =~ "strict mode enabled"
    end

    test "returns 503 with anthropic_api_key_missing when explicit provider lacks key", %{
      conn: conn
    } do
      System.put_env("VISION_NO_MOCK", "1")
      System.put_env("VISION_PROVIDER", "anthropic")
      System.delete_env("ANTHROPIC_API_KEY")

      request_body = %{
        "image_url" => "https://example.com/test.png",
        "platform" => "instagram"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", Jason.encode!(request_body))

      assert %{
               "error" => %{
                 "code" => "anthropic_api_key_missing",
                 "message" => "Anthropic API key not configured",
                 "details" => details
               }
             } = json_response(conn, 503)

      assert details =~ "ANTHROPIC_API_KEY"
      assert details =~ "strict mode enabled"
    end

    test "returns 503 with openai_api_key_missing when OpenAI provider lacks key", %{conn: conn} do
      System.put_env("VISION_NO_MOCK", "1")
      System.put_env("VISION_PROVIDER", "openai")
      System.delete_env("OPENAI_API_KEY")

      request_body = %{
        "image_url" => "https://example.com/test.png",
        "platform" => "instagram"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", Jason.encode!(request_body))

      assert %{
               "error" => %{
                 "code" => "openai_api_key_missing",
                 "message" => "OpenAI API key not configured",
                 "details" => details
               }
             } = json_response(conn, 503)

      assert details =~ "OPENAI_API_KEY"
      assert details =~ "strict mode enabled"
    end

    test "text-only requests work in strict mode (no vision needed)", %{conn: conn} do
      System.put_env("VISION_NO_MOCK", "1")
      System.delete_env("ANTHROPIC_API_KEY")
      System.delete_env("OPENAI_API_KEY")

      request_body = %{
        "content" => "This is a text-only post that doesn't need vision analysis",
        "platform" => "linkedin"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", Jason.encode!(request_body))

      # Should succeed because no vision is needed
      assert %{"result" => result} = json_response(conn, 200)
      assert is_map(result)
    end
  end

  describe "non-strict mode behavior (default)" do
    setup do
      # Save original env vars
      original_no_mock = System.get_env("VISION_NO_MOCK")
      original_anthropic_key = System.get_env("ANTHROPIC_API_KEY")

      on_exit(fn ->
        restore_env("VISION_NO_MOCK", original_no_mock)
        restore_env("ANTHROPIC_API_KEY", original_anthropic_key)
      end)

      # Ensure strict mode is OFF
      System.delete_env("VISION_NO_MOCK")
      System.delete_env("ANTHROPIC_API_KEY")
      :ok
    end

    test "falls back to mock gracefully when no API keys", %{conn: conn} do
      request_body = %{
        "image_url" => "https://example.com/test.png",
        "platform" => "instagram"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", Jason.encode!(request_body))

      # Should succeed with mock provider
      assert %{"result" => result} = json_response(conn, 200)
      assert is_map(result)
    end
  end

  # Helper to restore env vars
  defp restore_env(_key, nil), do: :ok
  defp restore_env(key, value), do: System.put_env(key, value)
end
