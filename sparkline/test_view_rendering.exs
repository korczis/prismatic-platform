#!/usr/bin/env elixir

# Test script to verify view rendering is working
# Run with: mix run test_view_rendering.exs

defmodule TestViewRendering do
  def test_controller_view_association do
    IO.puts("\n=== Testing Controller View Association ===\n")

    # Create a mock conn and analysis
    conn = %Plug.Conn{
      assigns: %{
        request_id: "test-123"
      }
    }

    analysis = %{
      id: "abc123",
      status: "completed",
      result_data: %{
        "test" => "data",
        "foo" => "bar"
      }
    }

    # Test the view directly
    IO.puts("1. Testing direct view render:")

    try do
      result =
        SparklineWeb.Api.V1.AnalysisView.render("canonical.json", %{
          analysis: analysis,
          conn: conn
        })

      IO.inspect(result, label: "Direct view result")
    rescue
      e -> IO.puts("ERROR calling view: #{inspect(e)}")
    end

    IO.puts("\n2. Testing view without conn (fallback):")

    try do
      result = SparklineWeb.Api.V1.AnalysisView.render("canonical.json", %{analysis: analysis})
      IO.inspect(result, label: "Fallback view result")
    rescue
      e -> IO.puts("ERROR calling fallback: #{inspect(e)}")
    end

    IO.puts("\n3. Testing show.json render:")

    try do
      result = SparklineWeb.Api.V1.AnalysisView.render("show.json", %{analysis: analysis})
      IO.inspect(result, label: "Show view result")
    rescue
      e -> IO.puts("ERROR calling show: #{inspect(e)}")
    end

    IO.puts("\n=== Test Complete ===\n")
  end
end

# Run the test
TestViewRendering.test_controller_view_association()
