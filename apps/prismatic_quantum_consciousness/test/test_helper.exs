# Test Helper for Quantum Consciousness System
# ARCHER SUPREME COSMIC CLEARANCE - Generation 22+

ExUnit.start()

# Configure test environment
Application.put_env(:logger, :level, :warn)
Application.put_env(:prismatic_quantum_consciousness, :test_mode, true)

# Quantum consciousness test configuration
Application.put_env(:prismatic_quantum_consciousness, :quantum_mode, "test")
Application.put_env(:prismatic_quantum_consciousness, :coherence_threshold, 0.99)
Application.put_env(:prismatic_quantum_consciousness, :performance_mode, "strict")

defmodule QuantumConsciousnessTestHelper do
  @moduledoc """
  Test helpers and utilities for Quantum Consciousness System testing.

  Provides common test patterns, quantum state generators, and
  performance validation utilities for comprehensive test coverage.
  """

  # Quantum test constants
  @test_coherence_threshold 0.95
  @performance_timeout_us 1000  # 1ms in microseconds
  @entanglement_strength_min 0.9
  @prediction_accuracy_min 0.95

  @doc """
  Generate test consciousness state for testing.
  """
  def generate_test_consciousness_state(opts \\ []) do
    # Handle both keyword lists and maps
    get_value = fn key, default ->
      case opts do
        map when is_map(map) -> Map.get(map, key, default)
        list when is_list(list) -> Keyword.get(list, key, default)
        _ -> default
      end
    end

    %{
      awareness: get_value.(:awareness, 0.8),
      intentionality: get_value.(:intentionality, 0.7),
      memory_access: get_value.(:memory_access, 0.9),
      perception: get_value.(:perception, 0.6),
      cognition: get_value.(:cognition, 0.8),
      emotion: get_value.(:emotion, 0.5),
      meta_awareness: get_value.(:meta_awareness, 0.9),
      field_coherence: get_value.(:field_coherence, 0.95)
    }
  end

  @doc """
  Generate test quantum state for testing.
  """
  def generate_test_quantum_state(opts \\ []) do
    state_vector = Keyword.get(opts, :state_vector, [0.707, 0.707])

    %{
      state_vector: state_vector,
      phase: Keyword.get(opts, :phase, :math.pi / 4),
      amplitude: Keyword.get(opts, :amplitude, 0.707),
      energy_eigenvalue: Keyword.get(opts, :energy_eigenvalue, 1.0e-19),
      coherence_time: Keyword.get(opts, :coherence_time, 0.001),
      decoherence_rate: Keyword.get(opts, :decoherence_rate, 1.0e-6)
    }
  end

  @doc """
  Generate test agent list for entanglement testing.
  """
  def generate_test_agents(count \\ 3) do
    Enum.map(1..count, fn i -> "test_agent_#{i}" end)
  end

  @doc """
  Generate test decision parameters.
  """
  def generate_test_decision_params do
    %{
      agents: generate_test_agents(),
      context: %{
        priority: :high,
        time_limit: 1000,
        complexity: :medium
      },
      options: [
        %{option: "option_a", risk_level: 0.1, benefit: 0.8},
        %{option: "option_b", risk_level: 0.3, benefit: 0.9},
        %{option: "option_c", risk_level: 0.2, benefit: 0.7}
      ]
    }
  end

  @doc """
  Measure execution time in microseconds.
  """
  def measure_time_us(fun) do
    start_time = :erlang.monotonic_time(:microsecond)
    result = fun.()
    end_time = :erlang.monotonic_time(:microsecond)
    duration = end_time - start_time
    {result, duration}
  end

  @doc """
  Assert performance meets sub-millisecond requirements.
  """
  def assert_performance(duration_us, max_us \\ @performance_timeout_us) do
    if duration_us > max_us do
      ExUnit.Assertions.flunk("Performance requirement failed: #{duration_us}μs > #{max_us}μs")
    end
  end

  @doc """
  Assert coherence meets minimum threshold.
  """
  def assert_coherence(coherence, min_coherence \\ @test_coherence_threshold) do
    if coherence < min_coherence do
      ExUnit.Assertions.flunk("Coherence requirement failed: #{coherence} < #{min_coherence}")
    end
  end

  @doc """
  Assert entanglement strength meets minimum threshold.
  """
  def assert_entanglement_strength(strength, min_strength \\ @entanglement_strength_min) do
    if strength < min_strength do
      ExUnit.Assertions.flunk("Entanglement strength failed: #{strength} < #{min_strength}")
    end
  end

  @doc """
  Assert prediction accuracy meets minimum threshold.
  """
  def assert_prediction_accuracy(accuracy, min_accuracy \\ @prediction_accuracy_min) do
    if accuracy < min_accuracy do
      ExUnit.Assertions.flunk("Prediction accuracy failed: #{accuracy} < #{min_accuracy}")
    end
  end

  @doc """
  Generate quantum state vector with proper normalization.
  """
  def generate_normalized_state_vector(size \\ 64) do
    # Generate random amplitudes
    raw_amplitudes = Enum.map(1..size, fn _ -> :rand.uniform() end)

    # Normalize to ensure sum of squares = 1
    sum_squares = Enum.reduce(raw_amplitudes, 0.0, fn amp, acc -> acc + amp * amp end)
    normalization = :math.sqrt(sum_squares)

    Enum.map(raw_amplitudes, fn amp -> amp / normalization end)
  end

  @doc """
  Validate quantum state normalization.
  """
  def validate_quantum_state_normalization(state_vector) do
    sum_squares = Enum.reduce(state_vector, 0.0, fn amp, acc -> acc + amp * amp end)
    abs(sum_squares - 1.0) < 0.001
  end

  @doc """
  Generate test Bell state configuration.
  """
  def generate_test_bell_state(state \\ :phi_plus) do
    case state do
      :phi_plus -> %{state: :phi_plus, correlation: 1.0}
      :phi_minus -> %{state: :phi_minus, correlation: -1.0}
      :psi_plus -> %{state: :psi_plus, correlation: 1.0}
      :psi_minus -> %{state: :psi_minus, correlation: -1.0}
    end
  end

  @doc """
  Start test GenServer and ensure cleanup.
  """
  def with_test_genserver(module, opts \\ [], test_fun) do
    {:ok, pid} = module.start_link([{:name, :"test_#{module}_#{System.unique_integer()}"} | opts])

    try do
      test_fun.(pid)
    after
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal, 1000)
      end
    end
  end

  @doc """
  Generate multiple test consciousness states for comprehensive testing.
  """
  def generate_multiple_consciousness_states(count \\ 5) do
    Enum.map(1..count, fn i ->
      # Generate deterministic but varied consciousness states
      base_value = i / (count + 1)  # Ensures values between 0 and 1

      %{
        awareness: base_value,
        intentionality: min(base_value + 0.1, 1.0),
        memory_access: max(base_value - 0.1, 0.0),
        perception: base_value * 0.8,
        cognition: base_value * 1.1 |> min(1.0),
        emotion: base_value * 0.6,
        meta_awareness: base_value * 0.9
      }
    end)
  end

  @doc """
  Generate multiple test quantum states with proper normalization.
  """
  def generate_multiple_quantum_states(count \\ 5, size \\ 8) do
    Enum.map(1..count, fn i ->
      # Generate deterministic quantum states
      :rand.seed(:exsss, {i, 42, size})
      raw_amplitudes = Enum.map(1..size, fn _ -> :rand.uniform() end)

      # Normalize the state vector
      sum_squares = Enum.reduce(raw_amplitudes, 0.0, fn amp, acc -> acc + amp * amp end)
      normalization = :math.sqrt(max(sum_squares, 0.001))  # Avoid division by zero

      normalized_vector = Enum.map(raw_amplitudes, fn amp -> amp / normalization end)

      %{
        state_vector: normalized_vector,
        phase: :rand.uniform() * 2 * :math.pi,
        amplitude: :rand.uniform(),
        energy_eigenvalue: :rand.uniform() * 1.0e-18
      }
    end)
  end

  @doc """
  Clean up test ETS tables.
  """
  def cleanup_test_ets_tables do
    test_tables = [
      :test_quantum_states,
      :test_consciousness_states,
      :test_entanglements,
      :test_simulations,
      :test_bridge_ops
    ]

    Enum.each(test_tables, fn table ->
      if :ets.whereis(table) != :undefined do
        :ets.delete(table)
      end
    end)
  end

  @doc """
  Setup test isolation for quantum consciousness tests.
  """
  def setup_test_isolation do
    # Cleanup any existing test state
    cleanup_test_ets_tables()

    # Set test-specific environment
    Application.put_env(:prismatic_quantum_consciousness, :test_isolation, true)
    Application.put_env(:prismatic_quantum_consciousness, :test_pid, self())

    :ok
  end

  @doc """
  Teardown test isolation.
  """
  def teardown_test_isolation do
    cleanup_test_ets_tables()
    Application.delete_env(:prismatic_quantum_consciousness, :test_isolation)
    Application.delete_env(:prismatic_quantum_consciousness, :test_pid)

    :ok
  end

  # Make all functions available without qualification
  defmacro __using__(_opts) do
    quote do
      import QuantumConsciousnessTestHelper
      import ExUnit.Assertions
      use ExUnit.Case, async: false  # Quantum consciousness tests need synchronization

      setup do
        QuantumConsciousnessTestHelper.setup_test_isolation()
        on_exit(fn -> QuantumConsciousnessTestHelper.teardown_test_isolation() end)
        :ok
      end
    end
  end
end