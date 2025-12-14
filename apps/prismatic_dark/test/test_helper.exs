# Test Helper for PrismaticDark Educational Platform
#
# **EDUCATIONAL PURPOSE ONLY - ALL TESTS ARE FOR SYNTHETIC DATA**
#
# This test helper ensures all tests run with proper ethical constraints
# and synthetic data validation.

# Ensure ethical constraints are validated before any tests run
case PrismaticDark.Ethics.validate_all_constraints() do
  :ok ->
    IO.puts("✅ Ethical constraints validated - proceeding with tests")

  {:error, :ethical_violation, reason} ->
    IO.puts("❌ ETHICAL VIOLATION: #{reason}")
    IO.puts("🚨 Tests cannot proceed - ethical safeguards active")
    System.halt(1)
end

# Configure test environment
Application.put_env(:prismatic_dark, :environment, :test)
Application.put_env(:prismatic_dark, :ethical_mode, :strict)
Application.put_env(:prismatic_dark, :synthetic_only, true)

# Start test supervision tree
{:ok, _} = Application.ensure_all_started(:prismatic_dark)

# Configure ExUnit with comprehensive coverage
ExUnit.configure(
  capture_log: true,
  exclude: [:skip],
  include: [:unit, :integration, :property],
  formatters: [ExUnit.CLIFormatter, ExUnit.JSONFormatter],
  colors: [
    success: :green,
    invalid: :yellow,
    skipped: :cyan,
    failure: :red
  ]
)

# Start ExUnit
ExUnit.start()

# Test utilities module
defmodule PrismaticDark.TestUtils do
  @moduledoc """
  Utilities for PrismaticDark testing with ethical constraints.

  **EDUCATIONAL PURPOSE ONLY - ALL TEST DATA IS SYNTHETIC**
  """

  import ExUnit.Assertions

  @synthetic_marker "[SYNTHETIC-EDUCATIONAL-DATA]"

  @doc """
  Validates that all test data contains synthetic markers.
  """
  def validate_synthetic_data(data) when is_map(data) do
    synthetic_marker_present =
      data
      |> Map.values()
      |> Enum.any?(&String.contains?(to_string(&1), @synthetic_marker))

    if synthetic_marker_present do
      {:ok, data}
    else
      {:error, "Test data must contain synthetic markers"}
    end
  end

  @doc """
  Creates synthetic test person with educational markers.
  """
  def create_test_person(opts \\ []) do
    %{
      id: Keyword.get(opts, :id, "test-person-#{:rand.uniform(1000)}"),
      name: "#{@synthetic_marker} Test Person #{:rand.uniform(100)}",
      email: "test#{:rand.uniform(1000)}@educational-simulation.example",
      educational_purpose: true,
      privacy_implications: ["Test data for educational simulation"],
      countermeasures: ["Data is synthetic and watermarked"]
    }
  end

  @doc """
  Creates synthetic test communication data.
  """
  def create_test_communication(opts \\ []) do
    %{
      id: Keyword.get(opts, :id, "test-comm-#{:rand.uniform(1000)}"),
      content: "#{@synthetic_marker} Educational test message #{:rand.uniform(100)}",
      timestamp: DateTime.utc_now(),
      participants: Keyword.get(opts, :participants, ["test-1", "test-2"]),
      educational_purpose: true,
      synthetic_marker: @synthetic_marker
    }
  end

  @doc """
  Sets up isolated test environment with ethical constraints.
  """
  def setup_test_environment do
    # Ensure isolation is active
    PrismaticDark.Sandbox.set_isolation_level(:strict)

    # Validate ethical constraints
    case PrismaticDark.Ethics.validate_all_constraints() do
      :ok -> :ok
      {:error, reason} -> raise "Test environment setup failed: #{reason}"
    end
  end

  @doc """
  Tears down test environment safely.
  """
  def teardown_test_environment do
    # Reset isolation to strict
    PrismaticDark.Sandbox.set_isolation_level(:strict)

    :ok
  end

  @doc """
  Asserts that data contains proper educational markers.
  """
  def assert_educational_data(data) do
    assert Map.has_key?(data, :educational_purpose) or
           Map.has_key?(data, :synthetic_marker) or
           (is_binary(data) and String.contains?(data, @synthetic_marker)),
           "Data must contain educational markers"
  end

  @doc """
  Asserts that ethical constraints are satisfied.
  """
  def assert_ethical_compliance do
    case PrismaticDark.Ethics.validate_all_constraints() do
      :ok -> :ok
      {:error, :ethical_violation, reason} ->
        flunk("Ethical constraint violation: #{reason}")
    end
  end
end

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

# Compile support modules (must be done after defining utility modules they depend on)
Code.compile_file("test/support/conn_case.ex")
