# Test Helper for PrismaticDark Educational Platform
#
# **EDUCATIONAL PURPOSE ONLY - ALL TESTS ARE FOR SYNTHETIC DATA**
#
# This test helper ensures all tests run with proper ethical constraints
# and synthetic data validation.

# Configure test environment FIRST (before application starts)
Application.put_env(:prismatic_dark, :environment, :test)
Application.put_env(:prismatic_dark, :environment_type, :synthetic_educational)
Application.put_env(:prismatic_dark, :ethical_mode, :strict)
Application.put_env(:prismatic_dark, :synthetic_only, true)

# Start test supervision tree
{:ok, _} = Application.ensure_all_started(:prismatic_dark)

# Ensure ethical constraints are validated before any tests run
case PrismaticDark.Ethics.validate_all_constraints() do
  :ok ->
    IO.puts("✅ Ethical constraints validated - proceeding with tests")

  {:error, reason} when is_binary(reason) ->
    IO.puts("⚠️  Ethical validation warning: #{reason}")
    IO.puts("Proceeding with tests in educational mode")

  other ->
    IO.puts("⚠️  Unexpected validation result: #{inspect(other)}")
    IO.puts("Proceeding with tests in educational mode")
end

# Configure ExUnit with comprehensive coverage
ExUnit.configure(
  capture_log: true,
  exclude: [:skip],
  formatters: [ExUnit.CLIFormatter],
  colors: [
    success: :green,
    invalid: :yellow,
    skipped: :cyan,
    failure: :red
  ]
)

# Start ExUnit
ExUnit.start()

# Note: PrismaticDark.TestUtils is defined in test/support/test_utils.ex
# and is loaded automatically by ExUnit through elixirc_paths configuration

# Property testing helpers
defmodule PrismaticDark.PropertyTestHelpers do
  @moduledoc """
  Property testing generators for PrismaticDark.

  **EDUCATIONAL PURPOSE ONLY - ALL GENERATORS CREATE SYNTHETIC DATA**
  """

  @synthetic_marker "[SYNTHETIC-EDUCATIONAL-DATA]"

  @doc """
  Generate a synthetic person for testing.
  """
  def synthetic_person_generator do
    id = :rand.uniform(10000)
    name = "Test Person #{id}"
    age = :rand.uniform(62) + 18

    %{
      id: "test-#{id}",
      name: "#{@synthetic_marker} #{name}",
      age: age,
      educational_purpose: true,
      synthetic_marker: @synthetic_marker,
      privacy_implications: ["Synthetic data for testing"],
      countermeasures: ["Data is artificial and watermarked"]
    }
  end

  @doc """
  Generate synthetic communication data for testing.
  """
  def synthetic_communication_generator do
    id = :rand.uniform(10000)
    content = "Test message #{id}"
    participants = ["user_#{:rand.uniform(100)}", "user_#{:rand.uniform(100)}"]

    %{
      id: "comm-#{id}",
      content: "#{@synthetic_marker} #{content}",
      participants: Enum.map(participants, &"#{@synthetic_marker} #{&1}"),
      timestamp: DateTime.utc_now(),
      educational_purpose: true,
      synthetic_marker: @synthetic_marker
    }
  end

  @doc """
  Generate a random scenario type.
  """
  def scenario_type_generator do
    Enum.random([
      :osint_investigation,
      :entity_resolution,
      :communication_analysis,
      :financial_tracking,
      :social_network_analysis,
      :geospatial_analysis
    ])
  end

  @doc """
  Generate a random difficulty level.
  """
  def difficulty_level_generator do
    Enum.random([:beginner, :intermediate, :advanced, :expert])
  end

  @doc """
  Generate a random data size.
  """
  def data_size_generator do
    Enum.random([:small, :medium, :large, :custom])
  end
end

# Note: Support modules are loaded automatically by ExUnit
