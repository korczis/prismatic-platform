ExUnit.start()

# Configure test environment
Application.put_env(:logger, :level, :warning)

# Start required applications for testing
{:ok, _} = Application.ensure_all_started(:phoenix_pubsub)

# Test configuration
defmodule PrismaticTranscendenceEngine.TestConfig do
  @moduledoc """
  Test configuration and helpers for the transcendence engine.
  """

  def test_integration_spec do
    %{
      name: "Test Integration",
      type: :ai_bridge,
      provider: "test_provider",
      capabilities: [:test_capability]
    }
  end

  def test_capability_spec do
    %{
      name: "Test Capability",
      type: :agent_type,
      description: "A test capability for testing",
      confidence: 0.85
    }
  end

  def test_evolution_spec do
    %{
      name: "Test Evolution",
      type: :performance_optimization,
      parameters: %{target: "test_component"}
    }
  end

  def test_modification do
    %{
      id: "TEST_MOD_001",
      type: :capability_generation,
      spec: test_capability_spec(),
      timestamp: DateTime.utc_now()
    }
  end
end