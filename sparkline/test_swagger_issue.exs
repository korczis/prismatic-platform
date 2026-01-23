#!/usr/bin/env elixir

# Test script to verify the SwaggerUI issue hypothesis
# Run with: elixir test_swagger_issue.exs

Mix.install([
  {:plug, "~> 1.16"}
])

defmodule TestSwaggerPipeline do
  import Plug.Conn

  def test_json_only_accepts do
    # Simulate what happens in the :api pipeline
    conn = %Plug.Conn{
      req_headers: [],
      resp_headers: [],
      assigns: %{},
      private: %{}
    }

    # Apply accepts plug (like in :api pipeline)
    conn = Plug.Conn.put_private(conn, :phoenix_format, ["json"])

    IO.puts("Testing SwaggerUI with JSON-only accepts...")
    IO.puts("conn.private.phoenix_format: #{inspect(conn.private.phoenix_format)}")

    # Try to set HTML content type (like SwaggerUI does)
    try do
      conn
      |> put_resp_content_type("text/html")
      |> send_resp(200, "<html>test</html>")

      IO.puts("✓ Successfully sent HTML response")
    rescue
      e ->
        IO.puts("✗ Error when trying to send HTML: #{inspect(e)}")
    end
  end

  def test_session_access do
    IO.puts("\nTesting session access without fetch_session...")

    conn = %Plug.Conn{
      req_headers: [],
      resp_headers: [],
      assigns: %{},
      private: %{}
    }

    # Try to get session without fetching it (like SwaggerBasicAuth does)
    try do
      session_val = get_session(conn, :admin_authenticated)
      IO.puts("✓ Session value: #{inspect(session_val)}")
    rescue
      e ->
        IO.puts("✗ Error accessing session: #{inspect(e)}")
    end
  end
end

TestSwaggerPipeline.test_json_only_accepts()
TestSwaggerPipeline.test_session_access()