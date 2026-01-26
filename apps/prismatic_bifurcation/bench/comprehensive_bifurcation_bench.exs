# Prismatic Bifurcation Comprehensive Benchmark Suite
#
# 3NL (Three-Nested-Loops) Approach:
# - L1 (Logic): Mathematical correctness of bifurcation detection algorithms
# - L2 (Neural): Pattern recognition performance across detector types
# - L3 (Linguistic): Human-readable performance metrics and analysis
#
# Run with: mix bench.bifurcation
# Or directly: mix run apps/prismatic_bifurcation/bench/comprehensive_bifurcation_bench.exs

# =============================================================================
# Helper Modules for Self-Contained Benchmarks
# =============================================================================

defmodule BifurcationBench.DataGenerators do
  @moduledoc """
  Data generators for bifurcation benchmarks.
  Generates realistic time series data for various bifurcation types.
  """

  @doc "Generate a simple time series of given size"
  def generate_series(size) when is_integer(size) and size > 0 do
    Enum.map(1..size, fn i -> i * 0.1 + :rand.uniform() * 0.1 end)
  end

  @doc "Generate oscillating time series (for Hopf detection)"
  def generate_hopf_series(size, frequency \\ 0.5, amplitude \\ 1.0) do
    Enum.map(0..(size - 1), fn i ->
      t = i * 0.1
      amplitude * :math.sin(2 * :math.pi() * frequency * t) +
        0.1 * :rand.uniform() + 0.01 * :math.sin(4 * :math.pi() * frequency * t)
    end)
  end

  @doc "Generate saddle-node transition series"
  def generate_saddle_node_series(size) do
    mid = div(size, 2)

    Enum.map(0..(size - 1), fn i ->
      if i < mid do
        # Stable regime
        1.0 + 0.1 * :rand.uniform()
      else
        # Post-transition regime
        0.5 + 0.05 * :rand.uniform() + 0.1 * :math.exp(-0.1 * (i - mid))
      end
    end)
  end

  @doc "Generate pitchfork bifurcation series"
  def generate_pitchfork_series(size) do
    Enum.map(0..(size - 1), fn i ->
      mu = (i - div(size, 2)) / size
      x = if mu > 0, do: :math.sqrt(mu), else: 0.0
      x + 0.05 * :rand.uniform() - 0.025
    end)
  end

  @doc "Generate critical transition (crisis) series"
  def generate_crisis_series(size) do
    # Generate chaotic time series with sudden transitions
    Enum.map(0..(size - 1), fn i ->
      t = i / size
      # Logistic map near chaos
      r = 3.5 + 0.5 * t
      x = 0.5
      Enum.reduce(1..20, x, fn _, acc -> r * acc * (1 - acc) end) + 0.01 * :rand.uniform()
    end)
  end

  @doc "Generate stable series (no bifurcation)"
  def generate_stable_series(size) do
    mean = 1.0

    Enum.map(1..size, fn _i ->
      mean + 0.02 * :rand.uniform() - 0.01
    end)
  end

  @doc "Generate random detection result for testing validation"
  def random_detection_result do
    types = [:none, :hopf, :saddle_node, :pitchfork, :unknown]

    %{
      bifurcation_type: Enum.random(types),
      confidence: :rand.uniform(),
      critical_parameter: :rand.uniform() * 10,
      evidence: %{
        eigenvalue_count: :rand.uniform(5),
        gradient_norm: :rand.uniform()
      },
      weak_signals: []
    }
  end

  @doc "Generate state for State module benchmarks"
  def random_state(opts \\ []) do
    num_vars = Keyword.get(opts, :num_vars, 2)
    num_params = Keyword.get(opts, :num_params, 2)

    variables =
      Enum.map(1..num_vars, fn i ->
        {String.to_atom("x#{i}"), :rand.uniform() * 2 - 1}
      end)
      |> Map.new()

    parameters =
      Enum.map(1..num_params, fn i ->
        {String.to_atom("mu#{i}"), :rand.uniform() * 0.5}
      end)
      |> Map.new()

    PrismaticBifurcation.State.new(
      variables: variables,
      parameters: parameters
    )
  end

  @doc "Generate eigenvalues for Types module benchmarks"
  def random_eigenvalues(count) do
    Enum.map(1..count, fn _ ->
      %{real: :rand.uniform() * 2 - 1, imaginary: :rand.uniform() * 2 - 1}
    end)
  end
end

defmodule BifurcationBench.MockDetector do
  @moduledoc """
  Mock detector for benchmarking Detection module functions.
  """

  defstruct [:type, :config]

  def new(opts \\ []) do
    %__MODULE__{
      type: Keyword.get(opts, :type, :mock),
      config: Keyword.get(opts, :config, %{})
    }
  end

  def detect(_detector, time_series, _opts \\ []) do
    # Simulate detection computation
    mean = Enum.sum(time_series) / length(time_series)
    variance = Enum.reduce(time_series, 0.0, fn x, acc -> acc + (x - mean) * (x - mean) end) / length(time_series)

    confidence = min(1.0, variance * 2)

    {:ok,
     %{
       bifurcation_type: if(variance > 0.1, do: :hopf, else: :none),
       confidence: confidence,
       critical_parameter: mean,
       evidence: %{variance: variance, mean: mean},
       detector_info: %{type: :mock},
       analysis_timestamp: DateTime.utc_now(),
       weak_signals: []
     }}
  end
end

# =============================================================================
# Setup
# =============================================================================

alias BifurcationBench.{DataGenerators, MockDetector}
alias PrismaticBifurcation.{Detection, State, Types}

# Pre-generate test data of various sizes
IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Generating test data for benchmarks...")
IO.puts(String.duplicate("=", 80))

# Time series data
small_series = DataGenerators.generate_series(20)
medium_series = DataGenerators.generate_series(100)
large_series = DataGenerators.generate_series(500)
xlarge_series = DataGenerators.generate_series(1000)

# Specialized series for detector types
hopf_series_small = DataGenerators.generate_hopf_series(50)
hopf_series_medium = DataGenerators.generate_hopf_series(200)
hopf_series_large = DataGenerators.generate_hopf_series(500)

saddle_node_series = DataGenerators.generate_saddle_node_series(200)
pitchfork_series = DataGenerators.generate_pitchfork_series(200)
crisis_series = DataGenerators.generate_crisis_series(200)
stable_series = DataGenerators.generate_stable_series(200)

# State module test data
small_state = DataGenerators.random_state(num_vars: 2, num_params: 1)
medium_state = DataGenerators.random_state(num_vars: 5, num_params: 3)
large_state = DataGenerators.random_state(num_vars: 10, num_params: 5)

# Previous states for gradient computation
previous_small_state =
  PrismaticBifurcation.State.new(
    variables: %{x1: 0.5, x2: 0.3},
    parameters: %{mu1: 0.1},
    timestamp: DateTime.add(DateTime.utc_now(), -1, :second)
  )

previous_medium_state =
  PrismaticBifurcation.State.new(
    variables: %{x1: 0.5, x2: 0.3, x3: 0.2, x4: 0.1, x5: 0.0},
    parameters: %{mu1: 0.1, mu2: 0.2, mu3: 0.05},
    timestamp: DateTime.add(DateTime.utc_now(), -1, :second)
  )

# Types module test data
small_eigenvalues = DataGenerators.random_eigenvalues(2)
medium_eigenvalues = DataGenerators.random_eigenvalues(5)
large_eigenvalues = DataGenerators.random_eigenvalues(10)

# Detection results for validation
detection_results = Enum.map(1..50, fn _ -> DataGenerators.random_detection_result() end)

# Detectors
mock_detector = MockDetector.new()
hopf_detector = PrismaticBifurcation.detector(:hopf)
saddle_node_detector = PrismaticBifurcation.detector(:saddle_node)
pitchfork_detector = PrismaticBifurcation.detector(:pitchfork)
crisis_detector = PrismaticBifurcation.detector(:crisis)
codim2_detector = PrismaticBifurcation.detector(:codimension2)

IO.puts("Test data generated successfully.")

# =============================================================================
# Benchmark Suite 1: Detection.default_config/0
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 1: Detection.default_config/0")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "Detection.default_config/0" => fn ->
      Detection.default_config()
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 2: Detection.adaptive_thresholds/3
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 2: Detection.adaptive_thresholds/3")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "Detection.adaptive_thresholds/3 (small, 20 pts)" => fn ->
      Detection.adaptive_thresholds(small_series, 0.1)
    end,
    "Detection.adaptive_thresholds/3 (medium, 100 pts)" => fn ->
      Detection.adaptive_thresholds(medium_series, 0.1)
    end,
    "Detection.adaptive_thresholds/3 (large, 500 pts)" => fn ->
      Detection.adaptive_thresholds(large_series, 0.1)
    end,
    "Detection.adaptive_thresholds/3 (xlarge, 1000 pts)" => fn ->
      Detection.adaptive_thresholds(xlarge_series, 0.1)
    end,
    "Detection.adaptive_thresholds/3 (high noise)" => fn ->
      Detection.adaptive_thresholds(medium_series, 0.8)
    end,
    "Detection.adaptive_thresholds/3 (low noise)" => fn ->
      Detection.adaptive_thresholds(medium_series, 0.01)
    end,
    "Detection.adaptive_thresholds/3 (custom hysteresis)" => fn ->
      Detection.adaptive_thresholds(medium_series, 0.1, hysteresis_factor: 0.3)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 3: Detection.validate_result/1
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 3: Detection.validate_result/1")
IO.puts(String.duplicate("=", 80))

valid_result = %{
  bifurcation_type: :hopf,
  confidence: 0.85,
  critical_parameter: 1.5,
  evidence: %{eigenvalue_count: 2, gradient_norm: 0.3},
  weak_signals: []
}

invalid_result = %{
  bifurcation_type: :hopf,
  confidence: 1.5,
  evidence: %{},
  weak_signals: nil
}

Benchee.run(
  %{
    "Detection.validate_result/1 (valid result)" => fn ->
      Detection.validate_result(valid_result)
    end,
    "Detection.validate_result/1 (invalid confidence)" => fn ->
      Detection.validate_result(invalid_result)
    end,
    "Detection.validate_result/1 (batch 50 results)" => fn ->
      Enum.map(detection_results, &Detection.validate_result/1)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 4: Detection.infrastructure_health/0
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 4: Detection.infrastructure_health/0")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "Detection.infrastructure_health/0" => fn ->
      Detection.infrastructure_health()
    end,
    "Detection.infrastructure_health/0 (10 calls)" => fn ->
      Enum.each(1..10, fn _ -> Detection.infrastructure_health() end)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 5: Detection.analyze/3 with Mock Detector
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 5: Detection.analyze/3 (Mock Detector)")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "Detection.analyze/3 (small, 20 pts)" => fn ->
      Detection.analyze(mock_detector, small_series)
    end,
    "Detection.analyze/3 (medium, 100 pts)" => fn ->
      Detection.analyze(mock_detector, medium_series)
    end,
    "Detection.analyze/3 (large, 500 pts)" => fn ->
      Detection.analyze(mock_detector, large_series)
    end,
    "Detection.analyze/3 (xlarge, 1000 pts)" => fn ->
      Detection.analyze(mock_detector, xlarge_series)
    end,
    "Detection.analyze/3 (high sensitivity)" => fn ->
      Detection.analyze(mock_detector, medium_series, config: %{sensitivity: :high})
    end,
    "Detection.analyze/3 (ultra sensitivity)" => fn ->
      Detection.analyze(mock_detector, medium_series, config: %{sensitivity: :ultra})
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 6: Detection.analyze/3 with Real Detectors
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 6: Detection.analyze/3 (Real Detectors)")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "Detection.analyze/3 (Hopf, small)" => fn ->
      Detection.analyze(hopf_detector, hopf_series_small)
    end,
    "Detection.analyze/3 (Hopf, medium)" => fn ->
      Detection.analyze(hopf_detector, hopf_series_medium)
    end,
    "Detection.analyze/3 (Hopf, large)" => fn ->
      Detection.analyze(hopf_detector, hopf_series_large)
    end,
    "Detection.analyze/3 (SaddleNode)" => fn ->
      Detection.analyze(saddle_node_detector, saddle_node_series)
    end,
    "Detection.analyze/3 (Pitchfork)" => fn ->
      Detection.analyze(pitchfork_detector, pitchfork_series)
    end,
    "Detection.analyze/3 (Crisis)" => fn ->
      Detection.analyze(crisis_detector, crisis_series)
    end,
    "Detection.analyze/3 (Codimension2)" => fn ->
      Detection.analyze(codim2_detector, medium_series)
    end,
    "Detection.analyze/3 (stable, no bifurcation)" => fn ->
      Detection.analyze(hopf_detector, stable_series)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 7: Detection.multi_detect/3
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 7: Detection.multi_detect/3")
IO.puts(String.duplicate("=", 80))

two_detectors = [hopf_detector, saddle_node_detector]
three_detectors = [hopf_detector, saddle_node_detector, pitchfork_detector]
all_detectors = [hopf_detector, saddle_node_detector, pitchfork_detector, crisis_detector]

Benchee.run(
  %{
    "Detection.multi_detect/3 (2 detectors, small)" => fn ->
      Detection.multi_detect(two_detectors, small_series)
    end,
    "Detection.multi_detect/3 (2 detectors, medium)" => fn ->
      Detection.multi_detect(two_detectors, medium_series)
    end,
    "Detection.multi_detect/3 (3 detectors, medium)" => fn ->
      Detection.multi_detect(three_detectors, medium_series)
    end,
    "Detection.multi_detect/3 (4 detectors, medium)" => fn ->
      Detection.multi_detect(all_detectors, medium_series)
    end,
    "Detection.multi_detect/3 (2 detectors, large)" => fn ->
      Detection.multi_detect(two_detectors, large_series)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 8: Detection.weak_signals/2
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 8: Detection.weak_signals/2")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "Detection.weak_signals/2 (small, 20 pts)" => fn ->
      Detection.weak_signals(small_series)
    end,
    "Detection.weak_signals/2 (medium, 100 pts)" => fn ->
      Detection.weak_signals(medium_series)
    end,
    "Detection.weak_signals/2 (large, 500 pts)" => fn ->
      Detection.weak_signals(large_series)
    end,
    "Detection.weak_signals/2 (xlarge, 1000 pts)" => fn ->
      Detection.weak_signals(xlarge_series)
    end,
    "Detection.weak_signals/2 (low sensitivity)" => fn ->
      Detection.weak_signals(medium_series, sensitivity: :low)
    end,
    "Detection.weak_signals/2 (high sensitivity)" => fn ->
      Detection.weak_signals(medium_series, sensitivity: :high)
    end,
    "Detection.weak_signals/2 (ultra sensitivity)" => fn ->
      Detection.weak_signals(medium_series, sensitivity: :ultra)
    end,
    "Detection.weak_signals/2 (Hopf series)" => fn ->
      Detection.weak_signals(hopf_series_medium)
    end,
    "Detection.weak_signals/2 (Crisis series)" => fn ->
      Detection.weak_signals(crisis_series)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 9: Detection.analyze_validated/3
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 9: Detection.analyze_validated/3")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "Detection.analyze_validated/3 (small)" => fn ->
      Detection.analyze_validated(mock_detector, small_series)
    end,
    "Detection.analyze_validated/3 (medium)" => fn ->
      Detection.analyze_validated(mock_detector, medium_series)
    end,
    "Detection.analyze_validated/3 (large)" => fn ->
      Detection.analyze_validated(mock_detector, large_series)
    end,
    "Detection.analyze_validated/3 (L1 validation)" => fn ->
      Detection.analyze_validated(mock_detector, medium_series, validation_level: :l1)
    end,
    "Detection.analyze_validated/3 (L2 validation)" => fn ->
      Detection.analyze_validated(mock_detector, medium_series, validation_level: :l2)
    end,
    "Detection.analyze_validated/3 (L3 validation)" => fn ->
      Detection.analyze_validated(mock_detector, medium_series, validation_level: :l3)
    end,
    "Detection.analyze_validated/3 (no metrics)" => fn ->
      Detection.analyze_validated(mock_detector, medium_series, record_metrics: false)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 10: Detection.multi_detect_validated/3
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 10: Detection.multi_detect_validated/3")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "Detection.multi_detect_validated/3 (2 det, small)" => fn ->
      Detection.multi_detect_validated(two_detectors, small_series)
    end,
    "Detection.multi_detect_validated/3 (2 det, medium)" => fn ->
      Detection.multi_detect_validated(two_detectors, medium_series)
    end,
    "Detection.multi_detect_validated/3 (3 det, medium)" => fn ->
      Detection.multi_detect_validated(three_detectors, medium_series)
    end,
    "Detection.multi_detect_validated/3 (L1 validation)" => fn ->
      Detection.multi_detect_validated(two_detectors, medium_series, validation_level: :l1)
    end,
    "Detection.multi_detect_validated/3 (L3 validation)" => fn ->
      Detection.multi_detect_validated(two_detectors, medium_series, validation_level: :l3)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 11: Detection.stream_detect/3
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 11: Detection.stream_detect/3")
IO.puts(String.duplicate("=", 80))

stream_data_small = Stream.cycle([0.1, 0.2, 0.3, 0.4, 0.5]) |> Stream.take(100)
stream_data_medium = Stream.cycle([0.1, 0.2, 0.3, 0.4, 0.5]) |> Stream.take(500)
stream_data_large = Stream.cycle([0.1, 0.2, 0.3, 0.4, 0.5]) |> Stream.take(1000)

Benchee.run(
  %{
    "Detection.stream_detect/3 (create stream, small)" => fn ->
      Detection.stream_detect(mock_detector, stream_data_small, window_size: 20, step_size: 5)
    end,
    "Detection.stream_detect/3 (create stream, medium)" => fn ->
      Detection.stream_detect(mock_detector, stream_data_medium, window_size: 50, step_size: 10)
    end,
    "Detection.stream_detect/3 (take 5, small)" => fn ->
      Detection.stream_detect(mock_detector, stream_data_small, window_size: 20, step_size: 5)
      |> Enum.take(5)
    end,
    "Detection.stream_detect/3 (take 10, medium)" => fn ->
      Detection.stream_detect(mock_detector, stream_data_medium, window_size: 50, step_size: 10)
      |> Enum.take(10)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 12: State.new/1
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 12: State.new/1")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "State.new/1 (2 vars, 1 param)" => fn ->
      State.new(variables: %{x: 1.0, y: 0.5}, parameters: %{mu: 0.1})
    end,
    "State.new/1 (5 vars, 3 params)" => fn ->
      State.new(
        variables: %{x1: 1.0, x2: 0.5, x3: 0.3, x4: 0.2, x5: 0.1},
        parameters: %{mu1: 0.1, mu2: 0.2, mu3: 0.05}
      )
    end,
    "State.new/1 (10 vars, 5 params)" => fn ->
      vars = Enum.map(1..10, fn i -> {String.to_atom("x#{i}"), :rand.uniform()} end) |> Map.new()
      params = Enum.map(1..5, fn i -> {String.to_atom("mu#{i}"), :rand.uniform() * 0.5} end) |> Map.new()
      State.new(variables: vars, parameters: params)
    end,
    "State.new/1 (with metadata)" => fn ->
      State.new(
        variables: %{x: 1.0, y: 0.5},
        parameters: %{mu: 0.1},
        metadata: %{source: "benchmark", iteration: 1}
      )
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 13: State.validate/1
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 13: State.validate/1")
IO.puts(String.duplicate("=", 80))

valid_state = State.new(variables: %{x: 1.0, y: 0.5}, parameters: %{mu: 0.1})
invalid_state = %PrismaticBifurcation.State{variables: %{x: "not_number"}, parameters: %{mu: 0.1}}

Benchee.run(
  %{
    "State.validate/1 (small valid)" => fn ->
      State.validate(small_state)
    end,
    "State.validate/1 (medium valid)" => fn ->
      State.validate(medium_state)
    end,
    "State.validate/1 (large valid)" => fn ->
      State.validate(large_state)
    end,
    "State.validate/1 (invalid)" => fn ->
      State.validate(invalid_state)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 14: State.analyze_stability/1
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 14: State.analyze_stability/1")
IO.puts(String.duplicate("=", 80))

# Create states with different stability characteristics
stable_state = State.new(variables: %{x: -0.5, y: -0.3}, parameters: %{mu: 0.1})
unstable_state = State.new(variables: %{x: 0.5, y: 0.3}, parameters: %{mu: 0.9})

Benchee.run(
  %{
    "State.analyze_stability/1 (small, 2 vars)" => fn ->
      State.analyze_stability(small_state)
    end,
    "State.analyze_stability/1 (medium, 5 vars)" => fn ->
      State.analyze_stability(medium_state)
    end,
    "State.analyze_stability/1 (large, 10 vars)" => fn ->
      State.analyze_stability(large_state)
    end,
    "State.analyze_stability/1 (stable)" => fn ->
      State.analyze_stability(stable_state)
    end,
    "State.analyze_stability/1 (unstable)" => fn ->
      State.analyze_stability(unstable_state)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 15: State.compute_gradients/2
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 15: State.compute_gradients/2")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "State.compute_gradients/2 (small, 2 vars)" => fn ->
      State.compute_gradients(small_state, previous_small_state)
    end,
    "State.compute_gradients/2 (medium, 5 vars)" => fn ->
      State.compute_gradients(medium_state, previous_medium_state)
    end,
    "State.compute_gradients/2 (same state)" => fn ->
      # Edge case: computing gradients between identical states
      State.compute_gradients(small_state, small_state)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 16: State.near_bifurcation?/2
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 16: State.near_bifurcation?/2")
IO.puts(String.duplicate("=", 80))

# Create states with cached stability
stable_cache = %{is_stable: true, stability_margin: 0.5, eigenvalues: []}
unstable_cache = %{is_stable: false, stability_margin: 0.05, eigenvalues: [%{real: 0.05, imaginary: 0.0}]}

cached_stable = State.new(variables: %{x: 1.0}, parameters: %{mu: 0.1}, stability_cache: stable_cache)
cached_unstable = State.new(variables: %{x: 1.0}, parameters: %{mu: 0.1}, stability_cache: unstable_cache)

Benchee.run(
  %{
    "State.near_bifurcation?/2 (cached stable)" => fn ->
      State.near_bifurcation?(cached_stable)
    end,
    "State.near_bifurcation?/2 (cached unstable)" => fn ->
      State.near_bifurcation?(cached_unstable)
    end,
    "State.near_bifurcation?/2 (uncached, small)" => fn ->
      State.near_bifurcation?(small_state)
    end,
    "State.near_bifurcation?/2 (uncached, medium)" => fn ->
      State.near_bifurcation?(medium_state)
    end,
    "State.near_bifurcation?/2 (custom threshold)" => fn ->
      State.near_bifurcation?(cached_stable, threshold: 0.2)
    end,
    "State.near_bifurcation?/2 (tight threshold)" => fn ->
      State.near_bifurcation?(cached_stable, threshold: 0.01)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 17: State DIL Functions
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 17: State DIL Integration (analyze_stability_dil, compute_gradients_dil, near_bifurcation_dil?)")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "State.analyze_stability_dil/2 (small)" => fn ->
      State.analyze_stability_dil(small_state)
    end,
    "State.analyze_stability_dil/2 (medium)" => fn ->
      State.analyze_stability_dil(medium_state)
    end,
    "State.compute_gradients_dil/3 (small)" => fn ->
      State.compute_gradients_dil(small_state, previous_small_state)
    end,
    "State.compute_gradients_dil/3 (medium)" => fn ->
      State.compute_gradients_dil(medium_state, previous_medium_state)
    end,
    "State.near_bifurcation_dil?/2 (cached stable)" => fn ->
      State.near_bifurcation_dil?(cached_stable)
    end,
    "State.near_bifurcation_dil?/2 (cached unstable)" => fn ->
      State.near_bifurcation_dil?(cached_unstable)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 18: Types Module Functions
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 18: Types Module Functions")
IO.puts(String.duplicate("=", 80))

bifurcation_types = [:saddle_node, :pitchfork, :hopf, :period_doubling, :bogdanov_takens, :cusp, :none, :unknown]

Benchee.run(
  %{
    "Types.supported?/1 (all types)" => fn ->
      Enum.map(bifurcation_types, &Types.supported?/1)
    end,
    "Types.properties/1 (hopf)" => fn ->
      Types.properties(:hopf)
    end,
    "Types.properties/1 (saddle_node)" => fn ->
      Types.properties(:saddle_node)
    end,
    "Types.all_types/0" => fn ->
      Types.all_types()
    end,
    "Types.by_codimension/1 (1)" => fn ->
      Types.by_codimension(1)
    end,
    "Types.by_codimension/1 (2)" => fn ->
      Types.by_codimension(2)
    end,
    "Types.normal_form/1 (hopf)" => fn ->
      Types.normal_form(:hopf)
    end,
    "Types.detection_criteria/1 (saddle_node)" => fn ->
      Types.detection_criteria(:saddle_node)
    end,
    "Types.topological_invariants/1 (hopf)" => fn ->
      Types.topological_invariants(:hopf)
    end,
    "Types.requires_codimension2_analysis?/1" => fn ->
      Enum.map(bifurcation_types, &Types.requires_codimension2_analysis?/1)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 19: Types.classify/1
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 19: Types.classify/1")
IO.puts(String.duplicate("=", 80))

# Create classification contexts
hopf_context = %{
  eigenvalues: [%{real: 0.0, imaginary: 1.0}, %{real: 0.0, imaginary: -1.0}],
  parameters: %{},
  trajectory_data: nil,
  system_dimension: 2,
  metadata: %{}
}

saddle_node_context = %{
  eigenvalues: [%{real: 0.0, imaginary: 0.0}, %{real: -1.0, imaginary: 0.0}],
  parameters: %{},
  trajectory_data: nil,
  system_dimension: 2,
  metadata: %{}
}

generic_context = %{
  eigenvalues: small_eigenvalues,
  parameters: %{},
  trajectory_data: nil,
  system_dimension: 2,
  metadata: %{}
}

large_context = %{
  eigenvalues: large_eigenvalues,
  parameters: %{},
  trajectory_data: nil,
  system_dimension: 10,
  metadata: %{}
}

Benchee.run(
  %{
    "Types.classify/1 (Hopf pattern)" => fn ->
      Types.classify(hopf_context)
    end,
    "Types.classify/1 (SaddleNode pattern)" => fn ->
      Types.classify(saddle_node_context)
    end,
    "Types.classify/1 (generic, small)" => fn ->
      Types.classify(generic_context)
    end,
    "Types.classify/1 (generic, large)" => fn ->
      Types.classify(large_context)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 20: Types.validate_detection/2
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 20: Types.validate_detection/2")
IO.puts(String.duplicate("=", 80))

detection_data_hopf = %{
  eigenvalues: [%{real: 0.0, imaginary: 1.0}, %{real: 0.0, imaginary: -1.0}],
  frequency: 1.0,
  amplitude: 0.5,
  parameter_values: [0.1]
}

detection_data_saddle = %{
  eigenvalues: [%{real: 0.0, imaginary: 0.0}],
  parameter_values: [0.0]
}

Benchee.run(
  %{
    "Types.validate_detection/2 (hopf, valid)" => fn ->
      Types.validate_detection(:hopf, detection_data_hopf)
    end,
    "Types.validate_detection/2 (saddle_node, valid)" => fn ->
      Types.validate_detection(:saddle_node, detection_data_saddle)
    end,
    "Types.validate_detection/2 (pitchfork)" => fn ->
      Types.validate_detection(:pitchfork, %{eigenvalues: [%{real: 0.0, imaginary: 0.0}]})
    end,
    "Types.validate_detection/2 (unknown type)" => fn ->
      Types.validate_detection(:unknown, %{})
    end,
    "Types.validate_detection/2 (batch 10)" => fn ->
      Enum.map(1..10, fn _ ->
        Types.validate_detection(:hopf, detection_data_hopf)
      end)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 21: Types.verify_mathematically/2
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 21: Types.verify_mathematically/2")
IO.puts(String.duplicate("=", 80))

verification_eigenvalues = [%{real: 0.0, imaginary: 2.0}, %{real: 0.0, imaginary: -2.0}]
verification_jacobian = [[0.0, -2.0], [2.0, 0.0]]

Benchee.run(
  %{
    "Types.verify_mathematically/2 (hopf)" => fn ->
      Types.verify_mathematically(:hopf, eigenvalues: verification_eigenvalues, jacobian: verification_jacobian)
    end,
    "Types.verify_mathematically/2 (saddle_node)" => fn ->
      Types.verify_mathematically(:saddle_node, eigenvalues: [%{real: 0.0, imaginary: 0.0}])
    end,
    "Types.verify_mathematically/2 (pitchfork)" => fn ->
      Types.verify_mathematically(:pitchfork, eigenvalues: [%{real: 0.0, imaginary: 0.0}])
    end,
    "Types.verify_mathematically/2 (period_doubling)" => fn ->
      Types.verify_mathematically(:period_doubling, eigenvalues: [%{real: -1.0, imaginary: 0.0}])
    end,
    "Types.verify_mathematically/2 (bogdanov_takens)" => fn ->
      Types.verify_mathematically(:bogdanov_takens, eigenvalues: [%{real: 0.0, imaginary: 0.0}, %{real: 0.0, imaginary: 0.0}])
    end,
    "Types.verify_mathematically/2 (none)" => fn ->
      Types.verify_mathematically(:none)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 22: Types.get_normal_form/1
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 22: Types.get_normal_form/1")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "Types.get_normal_form/1 (hopf)" => fn ->
      Types.get_normal_form(:hopf)
    end,
    "Types.get_normal_form/1 (saddle_node)" => fn ->
      Types.get_normal_form(:saddle_node)
    end,
    "Types.get_normal_form/1 (pitchfork)" => fn ->
      Types.get_normal_form(:pitchfork)
    end,
    "Types.get_normal_form/1 (all types)" => fn ->
      Enum.map(bifurcation_types, &Types.get_normal_form/1)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 23: State.Complex Module
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 23: State.Complex Module")
IO.puts(String.duplicate("=", 80))

complex1 = PrismaticBifurcation.State.Complex.new(3.0, 4.0)
complex2 = PrismaticBifurcation.State.Complex.new(-1.5, 2.7)

Benchee.run(
  %{
    "State.Complex.new/2" => fn ->
      PrismaticBifurcation.State.Complex.new(:rand.uniform(), :rand.uniform())
    end,
    "State.Complex.real/1" => fn ->
      PrismaticBifurcation.State.Complex.real(complex1)
    end,
    "State.Complex.imaginary/1" => fn ->
      PrismaticBifurcation.State.Complex.imaginary(complex1)
    end,
    "State.Complex (create + access)" => fn ->
      c = PrismaticBifurcation.State.Complex.new(:rand.uniform(), :rand.uniform())
      {PrismaticBifurcation.State.Complex.real(c), PrismaticBifurcation.State.Complex.imaginary(c)}
    end,
    "State.Complex (batch 100)" => fn ->
      Enum.map(1..100, fn _ ->
        c = PrismaticBifurcation.State.Complex.new(:rand.uniform(), :rand.uniform())
        {PrismaticBifurcation.State.Complex.real(c), PrismaticBifurcation.State.Complex.imaginary(c)}
      end)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 24: UnifiedEngine Functions (if available)
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 24: UnifiedEngine Functions")
IO.puts(String.duplicate("=", 80))

alias PrismaticBifurcation.Supreme.UnifiedEngine

# Check if UnifiedEngine is started, start if needed
engine_pid =
  case Process.whereis(UnifiedEngine) do
    nil ->
      case UnifiedEngine.start_link(enable_lean4: false, enable_prolog: false, enable_nabla: false) do
        {:ok, pid} -> pid
        {:error, {:already_started, pid}} -> pid
        _ -> nil
      end

    pid ->
      pid
  end

if engine_pid do
  context = %{
    source: :benchmark,
    session_id: nil,
    frame_id: nil,
    agent_id: nil,
    conversation_stack: nil,
    epistemic_level: 0,
    confidence_threshold: 0.80,
    require_formal_verification: false,
    require_prolog_reasoning: false
  }

  Benchee.run(
    %{
      "UnifiedEngine.platform_status/1" => fn ->
        UnifiedEngine.platform_status(engine_pid)
      end,
      "UnifiedEngine.quick_analyze/3 (small)" => fn ->
        UnifiedEngine.quick_analyze(engine_pid, small_series)
      end,
      "UnifiedEngine.quick_analyze/3 (medium)" => fn ->
        UnifiedEngine.quick_analyze(engine_pid, medium_series)
      end,
      "UnifiedEngine.check_hard_stop/2" => fn ->
        UnifiedEngine.check_hard_stop(engine_pid, %{})
      end,
      "UnifiedEngine.evaluate_veto/2" => fn ->
        UnifiedEngine.evaluate_veto(engine_pid, %{confidence: 0.5})
      end,
      "UnifiedEngine.evaluate_halt/2" => fn ->
        UnifiedEngine.evaluate_halt(engine_pid, %{confidence: 0.5})
      end,
      "UnifiedEngine.trinity_gate_validate/2" => fn ->
        UnifiedEngine.trinity_gate_validate(engine_pid, %{test: "data"})
      end,
      "UnifiedEngine.analyze/3 (small, no verification)" => fn ->
        UnifiedEngine.analyze(engine_pid, small_series, context)
      end
    },
    warmup: 2,
    time: 5,
    memory_time: 2,
    formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
  )
else
  IO.puts("UnifiedEngine not available, skipping Suite 24")
end

# =============================================================================
# Benchmark Suite 25: End-to-End Pipeline Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 25: End-to-End Pipeline Performance")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "E2E: Create detector + analyze (Hopf, small)" => fn ->
      detector = PrismaticBifurcation.detector(:hopf)
      PrismaticBifurcation.detect(detector, hopf_series_small)
    end,
    "E2E: Create detector + analyze (Hopf, medium)" => fn ->
      detector = PrismaticBifurcation.detector(:hopf)
      PrismaticBifurcation.detect(detector, hopf_series_medium)
    end,
    "E2E: Multi-detector analysis (3 types)" => fn ->
      detectors = [
        PrismaticBifurcation.detector(:hopf),
        PrismaticBifurcation.detector(:saddle_node),
        PrismaticBifurcation.detector(:pitchfork)
      ]

      Detection.multi_detect(detectors, medium_series)
    end,
    "E2E: State analysis pipeline" => fn ->
      state = State.new(variables: %{x: 0.5, y: -0.3}, parameters: %{mu: 0.1})
      {:ok, stability} = State.analyze_stability(state)
      State.near_bifurcation?(state)
      stability
    end,
    "E2E: Weak signals + detection" => fn ->
      {:ok, _weak} = Detection.weak_signals(medium_series, sensitivity: :high)
      Detection.analyze(hopf_detector, medium_series)
    end,
    "E2E: Full validated detection" => fn ->
      Detection.analyze_validated(hopf_detector, hopf_series_medium, validation_level: :l2)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Complete
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Prismatic Bifurcation Comprehensive Benchmark Suite Complete")
IO.puts(String.duplicate("=", 80))
IO.puts("")
IO.puts("Benchmarked Functions:")
IO.puts("  - Detection: default_config, adaptive_thresholds, validate_result,")
IO.puts("               infrastructure_health, analyze, multi_detect, weak_signals,")
IO.puts("               analyze_validated, multi_detect_validated, stream_detect")
IO.puts("  - State:     new, validate, analyze_stability, compute_gradients,")
IO.puts("               near_bifurcation?, analyze_stability_dil, compute_gradients_dil,")
IO.puts("               near_bifurcation_dil?, Complex module")
IO.puts("  - Types:     supported?, properties, all_types, by_codimension,")
IO.puts("               normal_form, detection_criteria, topological_invariants,")
IO.puts("               classify, validate_detection, verify_mathematically,")
IO.puts("               get_normal_form, requires_codimension2_analysis?")
IO.puts("  - UnifiedEngine: analyze, quick_analyze, platform_status, evaluate_veto,")
IO.puts("                   evaluate_halt, trinity_gate_validate, check_hard_stop")
IO.puts("")
IO.puts("Total: 25 benchmark suites covering all public bifurcation functions")
IO.puts(String.duplicate("=", 80))
