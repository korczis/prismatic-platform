# Test configuration for PrismaticSignals
ExUnit.start()

# Configure async testing
ExUnit.configure(exclude: [:integration, :slow], timeout: 10_000)

# Test data generation
defmodule PrismaticSignals.TestSignals do
  @moduledoc """
  Test signal generators for comprehensive testing.

  Provides synthetic signals for validating DWT decomposition,
  weak signal detection, and turbulence computation.
  """

  @doc "Generate step signal: baseline then sudden level change"
  def step_signal(length \\ 128, step_position \\ 64, baseline \\ 0.0, step_height \\ 1.0) do
    Enum.map(0..(length - 1), fn i ->
      if i < step_position, do: baseline, else: baseline + step_height
    end)
  end

  @doc "Generate impulse signal: single spike in noise"
  def impulse_signal(length \\ 128, impulse_position \\ 64, amplitude \\ 5.0, noise_level \\ 0.1) do
    Enum.map(0..(length - 1), fn i ->
      noise = noise_level * (:rand.normal() - 0.5)

      if i == impulse_position do
        amplitude + noise
      else
        noise
      end
    end)
  end

  @doc "Generate burst signal: short sequence of elevated activity"
  def burst_signal(length \\ 128, burst_start \\ 60, burst_length \\ 8, burst_amplitude \\ 2.0, noise_level \\ 0.1) do
    Enum.map(0..(length - 1), fn i ->
      noise = noise_level * (:rand.normal() - 0.5)

      if i >= burst_start and i < burst_start + burst_length do
        burst_amplitude + noise
      else
        noise
      end
    end)
  end

  @doc "Generate drift signal: gradual trend change"
  def drift_signal(length \\ 128, drift_start \\ 40, drift_rate \\ 0.01, noise_level \\ 0.1) do
    Enum.map(0..(length - 1), fn i ->
      noise = noise_level * (:rand.normal() - 0.5)
      trend = if i >= drift_start, do: (i - drift_start) * drift_rate, else: 0.0
      trend + noise
    end)
  end

  @doc "Generate white noise signal"
  def noise_signal(length \\ 128, amplitude \\ 1.0) do
    Enum.map(0..(length - 1), fn _i ->
      amplitude * (:rand.normal() - 0.5)
    end)
  end

  @doc "Generate sine wave signal"
  def sine_signal(length \\ 128, frequency \\ 0.1, amplitude \\ 1.0, phase \\ 0.0) do
    Enum.map(0..(length - 1), fn i ->
      amplitude * :math.sin(2 * :math.pi() * frequency * i + phase)
    end)
  end

  @doc "Generate multi-scale composite signal with events at different scales"
  def composite_signal(length \\ 256) do
    # Base trend
    base = drift_signal(length, 50, 0.005, 0.05)

    # Medium-scale burst
    medium_burst = burst_signal(length, 100, 20, 0.8, 0.0)

    # High-frequency impulses
    impulse1 = impulse_signal(length, 80, 1.5, 0.0)
    impulse2 = impulse_signal(length, 180, 1.2, 0.0)

    # Combine all components
    Enum.zip([base, medium_burst, impulse1, impulse2])
    |> Enum.map(fn {b, mb, i1, i2} -> b + mb + i1 + i2 end)
  end
end

# Test factories using ExMachina
defmodule PrismaticSignals.Factory do
  @moduledoc """
  Factory for generating test data structures.
  """

  use ExMachina

  alias PrismaticSignals.Types

  def sample_factory do
    %{
      channel_id: :test_channel,
      timestamp: System.system_time(:millisecond),
      value: :rand.uniform() * 10.0,
      metadata: %{}
    }
  end

  def weak_signal_factory do
    now = DateTime.utc_now()

    %{
      context_id: "test_context",
      channel_id: :confidence,
      t0: System.system_time(:millisecond) - 1000,
      t1: System.system_time(:millisecond),
      scales: [2, 3, 4],
      strength: 0.5 + :rand.uniform() * 0.4,
      evidence: %{
        peaks: :rand.uniform(5),
        persistence: :rand.uniform(),
        consensus: :rand.uniform(),
        scale_band: {2, 4},
        entropy: :rand.uniform() * 2.0
      },
      detected_at: now
    }
  end

  def turbulence_factory do
    level_map = %{0 => :low, 1 => :medium, 2 => :high, 3 => :critical}
    level = level_map[:rand.uniform(4) - 1]

    value = case level do
      :low -> :rand.uniform() * 0.3
      :medium -> 0.3 + :rand.uniform() * 0.3
      :high -> 0.6 + :rand.uniform() * 0.2
      :critical -> 0.8 + :rand.uniform() * 0.2
    end

    %{
      value: value,
      level: level,
      components: %{
        detail_energy: value * 0.4,
        entropy: value * 0.3,
        variance: value * 0.2,
        flip_rate: value * 0.1
      },
      computed_at: DateTime.utc_now()
    }
  end

  def config_factory do
    Types.default_config()
  end
end

# Test utilities
defmodule PrismaticSignals.TestUtils do
  @moduledoc """
  Utilities for testing PrismaticSignals.
  """

  @doc "Assert that values are approximately equal within tolerance"
  def assert_approx_equal(actual, expected, tolerance \\ 1.0e-6) do
    diff = abs(actual - expected)
    assert diff <= tolerance, "Expected #{actual} to be within #{tolerance} of #{expected}, but difference was #{diff}"
  end

  @doc "Assert that all values in list are approximately equal"
  def assert_lists_approx_equal(actual_list, expected_list, tolerance \\ 1.0e-6) do
    assert length(actual_list) == length(expected_list),
      "Lists have different lengths: #{length(actual_list)} vs #{length(expected_list)}"

    Enum.zip(actual_list, expected_list)
    |> Enum.with_index()
    |> Enum.each(fn {{actual, expected}, index} ->
      assert_approx_equal(actual, expected, tolerance)
    rescue
      e ->
        reraise "At index #{index}: #{Exception.message(e)}", __STACKTRACE__
    end)
  end

  @doc "Wait for async operations to complete"
  def wait_for_async(timeout \\ 1000) do
    Process.sleep(timeout)
  end

  @doc "Start supervised test context"
  def start_test_context(context_id, config \\ nil) do
    config = config || PrismaticSignals.Types.default_config()

    case PrismaticSignals.start_context(context_id, config) do
      {:ok, pid} -> {:ok, pid}
      {:error, {:already_started, pid}} -> {:ok, pid}
      error -> error
    end
  end

  @doc "Stop and clean test context"
  def stop_test_context(context_id) do
    PrismaticSignals.stop_context(context_id)
    wait_for_async(100)
  end
end
