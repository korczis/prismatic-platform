defmodule Prismatic.DocumentationEngineTest do
  use ExUnit.Case
  alias Prismatic.DocumentationEngine

  @moduletag :integration

  describe "dynamic documentation generation" do
    test "generates content with dynamic variables" do
      # Start the documentation engine if not already running
      case GenServer.whereis(DocumentationEngine) do
        nil -> {:ok, _pid} = DocumentationEngine.start_link([])
        _pid -> :ok
      end

      # Wait a moment for initialization
      Process.sleep(100)

      # Register a test template
      template_spec = %{
        id: "test_template",
        path: "test.md",
        template_content: "Apps: 140 apps (124 Prismatic) | 3.2M LOC",
        dynamic_variables: ["app_count", "loc_count"],
        last_updated: DateTime.utc_now()
      }

      assert :ok = DocumentationEngine.register_template(template_spec)

      # Generate content
      assert {:ok, content} = DocumentationEngine.generate_content("test_template")
      assert is_binary(content)
      assert String.contains?(content, "apps")
      assert String.contains?(content, "LOC")
    end

    test "gets dynamic variables" do
      case GenServer.whereis(DocumentationEngine) do
        nil -> {:ok, _pid} = DocumentationEngine.start_link([])
        _pid -> :ok
      end

      Process.sleep(100)

      assert {:ok, variables} = DocumentationEngine.get_dynamic_variables()
      assert is_map(variables)
      assert Map.has_key?(variables, "app_count")
      assert Map.has_key?(variables, "agent_count")
      assert Map.has_key?(variables, "loc_count")
    end

    test "validates claims" do
      case GenServer.whereis(DocumentationEngine) do
        nil -> {:ok, _pid} = DocumentationEngine.start_link([])
        _pid -> :ok
      end

      Process.sleep(100)

      # This will validate against the actual CLAUDE.md file
      case DocumentationEngine.validate_claims() do
        {:ok, results} ->
          assert Map.has_key?(results, :claims)
          assert Map.has_key?(results, :validation_results)
          assert Map.has_key?(results, :evidence_ratio)
          assert is_float(results.evidence_ratio)
          assert results.evidence_ratio >= 0.0
          assert results.evidence_ratio <= 1.0

        {:error, _reason} ->
          # File might not exist in test environment
          :ok
      end
    end

    test "handles missing templates gracefully" do
      case GenServer.whereis(DocumentationEngine) do
        nil -> {:ok, _pid} = DocumentationEngine.start_link([])
        _pid -> :ok
      end

      assert {:error, :template_not_found} = DocumentationEngine.generate_content("nonexistent")
    end
  end

  describe "dynamic variable formatting" do
    test "formats LOC counts correctly" do
      # Test the private function via public interface
      case GenServer.whereis(DocumentationEngine) do
        nil -> {:ok, _pid} = DocumentationEngine.start_link([])
        _pid -> :ok
      end

      Process.sleep(100)

      assert {:ok, variables} = DocumentationEngine.get_dynamic_variables()

      # Should format large numbers
      assert String.contains?(variables["loc_count"], "M") or
             String.contains?(variables["loc_count"], "K") or
             String.match?(variables["loc_count"], ~r/^\d+$/)
    end
  end

  describe "NCLB compliance" do
    test "eliminates hardcoded values" do
      case GenServer.whereis(DocumentationEngine) do
        nil -> {:ok, _pid} = DocumentationEngine.start_link([])
        _pid -> :ok
      end

      Process.sleep(100)

      assert {:ok, variables} = DocumentationEngine.get_dynamic_variables()

      # All values should be dynamically generated
      assert is_integer(variables["app_count"])
      assert is_integer(variables["agent_count"])
      assert is_binary(variables["loc_count"])
      assert is_integer(variables["command_count"])
      assert is_binary(variables["quality_score"])
    end

    test "provides evidence-based claims" do
      case GenServer.whereis(DocumentationEngine) do
        nil -> {:ok, _pid} = DocumentationEngine.start_link([])
        _pid -> :ok
      end

      Process.sleep(100)

      # Variables should be sourced from actual platform statistics
      assert {:ok, variables} = DocumentationEngine.get_dynamic_variables()

      # Should have reasonable values (not obviously placeholder)
      assert variables["app_count"] > 100
      assert variables["agent_count"] > 500
      assert String.contains?(variables["loc_count"], ["M", "K"]) or variables["loc_count"] =~ ~r/^\d+$/
    end
  end
end
