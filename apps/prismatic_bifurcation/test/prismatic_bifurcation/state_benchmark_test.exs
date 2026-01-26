defmodule PrismaticBifurcation.StateBenchmarkTest do
  @moduledoc """
  Benchee performance tests for PrismaticBifurcation.State module.

  Measures performance characteristics across different state sizes,
  complexity levels, and operation types.
  """
  use ExUnit.Case, async: false  # Benchmarks should not run concurrently

  alias PrismaticBifurcation.State

  # Test data generators for different complexity levels
  defp generate_variables(size) do
    1..size
    |> Enum.map(fn i -> {String.to_atom("x#{i}"), :rand.uniform() * 10.0 - 5.0} end)
    |> Map.new()
  end

  defp generate_parameters(size) do
    1..size
    |> Enum.map(fn i -> {String.to_atom("param#{i}"), :rand.uniform() * 2.0 - 1.0} end)
    |> Map.new()
  end

  defp generate_state(var_count, param_count) do
    State.new(
      variables: generate_variables(var_count),
      parameters: generate_parameters(param_count)
    )
  end

  defp generate_metadata(complexity) do
    case complexity do
      :simple -> %{}
      :medium -> %{source: "benchmark", version: "1.0", complexity: :medium}
      :complex -> %{
        source: "benchmark",
        version: "1.0",
        complexity: :complex,
        additional_data: Enum.map(1..10, fn i -> {"key#{i}", "value#{i}"} end) |> Map.new(),
        nested: %{
          level1: %{level2: %{data: "deep_value"}},
          array: [1, 2, 3, 4, 5]
        }
      }
    end
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark new/1 across different state sizes" do
    Benchee.run(
      %{
        "2D system (minimal)" => fn ->
          State.new(variables: %{x: 1.0, y: 2.0}, parameters: %{mu: 0.1})
        end,
        "5D system (small)" => fn ->
          State.new(variables: generate_variables(5), parameters: generate_parameters(2))
        end,
        "10D system (medium)" => fn ->
          State.new(variables: generate_variables(10), parameters: generate_parameters(5))
        end,
        "25D system (large)" => fn ->
          State.new(variables: generate_variables(25), parameters: generate_parameters(10))
        end,
        "50D system (very large)" => fn ->
          State.new(variables: generate_variables(50), parameters: generate_parameters(20))
        end
      },
      title: "State.new/1 Performance by State Size",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/state_new_by_size.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 45_000
  test "benchmark new/1 with different metadata complexity" do
    base_vars = generate_variables(5)
    base_params = generate_parameters(3)

    Benchee.run(
      %{
        "No metadata" => fn ->
          State.new(variables: base_vars, parameters: base_params)
        end,
        "Simple metadata" => fn ->
          State.new(variables: base_vars, parameters: base_params, metadata: generate_metadata(:simple))
        end,
        "Medium metadata" => fn ->
          State.new(variables: base_vars, parameters: base_params, metadata: generate_metadata(:medium))
        end,
        "Complex metadata" => fn ->
          State.new(variables: base_vars, parameters: base_params, metadata: generate_metadata(:complex))
        end
      },
      title: "State.new/1 Performance by Metadata Complexity",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/state_new_by_metadata.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark validate/1 across different state sizes" do
    states = %{
      "2D system" => generate_state(2, 1),
      "5D system" => generate_state(5, 3),
      "10D system" => generate_state(10, 5),
      "25D system" => generate_state(25, 10),
      "50D system" => generate_state(50, 20)
    }

    benchmark_data = for {name, state} <- states do
      {name, fn -> State.validate(state) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "State.validate/1 Performance by State Size",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/state_validate_by_size.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 90_000
  test "benchmark analyze_stability/1 cached vs uncached" do
    # Create states with and without stability cache
    base_state = generate_state(10, 5)

    cached_state = State.new(
      variables: base_state.variables,
      parameters: base_state.parameters,
      stability_cache: %{
        is_stable: true,
        stability_margin: 0.25,
        eigenvalues: [],
        lyapunov_exponents: [],
        dominant_eigenvalue: %State.Complex{real: -0.25, imaginary: 0.0}
      }
    )

    Benchee.run(
      %{
        "Uncached 2D" => fn -> State.analyze_stability(generate_state(2, 1)) end,
        "Cached 2D" => fn ->
          cached_2d = State.new(
            variables: generate_variables(2),
            parameters: generate_parameters(1),
            stability_cache: %{
              is_stable: true, stability_margin: 0.5, eigenvalues: [],
              lyapunov_exponents: [], dominant_eigenvalue: %State.Complex{real: -0.5, imaginary: 0.0}
            }
          )
          State.analyze_stability(cached_2d)
        end,
        "Uncached 10D" => fn -> State.analyze_stability(base_state) end,
        "Cached 10D" => fn -> State.analyze_stability(cached_state) end,
        "Uncached 25D" => fn -> State.analyze_stability(generate_state(25, 10)) end
      },
      title: "State.analyze_stability/1 Performance - Cached vs Uncached",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/state_stability_caching.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark compute_gradients/2 across different time deltas" do
    base_vars = generate_variables(10)
    base_params = generate_parameters(5)
    base_time = DateTime.from_naive!(~N[2023-01-01 12:00:00], "Etc/UTC")

    # Create states with different time deltas
    current_state = State.new(
      variables: base_vars,
      parameters: base_params,
      timestamp: base_time
    )

    time_deltas = [
      {"1 millisecond", DateTime.add(base_time, -1, :millisecond)},
      {"10 milliseconds", DateTime.add(base_time, -10, :millisecond)},
      {"100 milliseconds", DateTime.add(base_time, -100, :millisecond)},
      {"1 second", DateTime.add(base_time, -1, :second)},
      {"1 minute", DateTime.add(base_time, -60, :second)},
      {"1 hour", DateTime.add(base_time, -3600, :second)}
    ]

    benchmark_data = for {name, prev_time} <- time_deltas do
      previous_state = State.new(
        variables: generate_variables(10), # Slightly different values
        parameters: generate_parameters(5),
        timestamp: prev_time
      )
      {name, fn -> State.compute_gradients(current_state, previous_state) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "State.compute_gradients/2 Performance by Time Delta",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/state_gradients_by_time.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 75_000
  test "benchmark compute_gradients/2 by state size" do
    base_time = DateTime.from_naive!(~N[2023-01-01 12:00:00], "Etc/UTC")
    prev_time = DateTime.add(base_time, -1, :second)

    state_sizes = [
      {"2D system", 2, 1},
      {"5D system", 5, 3},
      {"10D system", 10, 5},
      {"25D system", 25, 10},
      {"50D system", 50, 20}
    ]

    benchmark_data = for {name, var_count, param_count} <- state_sizes do
      current = State.new(
        variables: generate_variables(var_count),
        parameters: generate_parameters(param_count),
        timestamp: base_time
      )

      previous = State.new(
        variables: generate_variables(var_count),
        parameters: generate_parameters(param_count),
        timestamp: prev_time
      )

      {name, fn -> State.compute_gradients(current, previous) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "State.compute_gradients/2 Performance by State Size",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/state_gradients_by_size.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "benchmark near_bifurcation?/2 with different thresholds and cache states" do
    # Create states with various stability characteristics
    stable_state = State.new(
      variables: %{x: 1.0, y: 2.0},
      parameters: %{mu: 0.1},
      stability_cache: %{
        is_stable: true,
        stability_margin: 0.5,
        eigenvalues: [%State.Complex{real: -0.5, imaginary: 0.0}],
        lyapunov_exponents: [-0.1, -0.2],
        dominant_eigenvalue: %State.Complex{real: -0.5, imaginary: 0.0}
      }
    )

    near_unstable_state = State.new(
      variables: %{x: 1.0, y: 2.0},
      parameters: %{mu: 0.1},
      stability_cache: %{
        is_stable: true,
        stability_margin: 0.05,
        eigenvalues: [%State.Complex{real: -0.05, imaginary: 0.0}],
        lyapunov_exponents: [-0.01, -0.02],
        dominant_eigenvalue: %State.Complex{real: -0.05, imaginary: 0.0}
      }
    )

    unstable_state = State.new(
      variables: %{x: 1.0, y: 2.0},
      parameters: %{mu: 0.1},
      stability_cache: %{
        is_stable: false,
        stability_margin: 0.1,
        eigenvalues: [%State.Complex{real: 0.1, imaginary: 0.5}],
        lyapunov_exponents: [0.05, -0.1],
        dominant_eigenvalue: %State.Complex{real: 0.1, imaginary: 0.5}
      }
    )

    Benchee.run(
      %{
        "Stable state (default threshold)" => fn -> State.near_bifurcation?(stable_state) end,
        "Stable state (tight threshold)" => fn -> State.near_bifurcation?(stable_state, threshold: 0.01) end,
        "Near unstable (default threshold)" => fn -> State.near_bifurcation?(near_unstable_state) end,
        "Near unstable (loose threshold)" => fn -> State.near_bifurcation?(near_unstable_state, threshold: 0.2) end,
        "Unstable state (default threshold)" => fn -> State.near_bifurcation?(unstable_state) end,
        "Unstable state (tight threshold)" => fn -> State.near_bifurcation?(unstable_state, threshold: 0.01) end
      },
      title: "State.near_bifurcation?/2 Performance by Stability and Threshold",
      time: 3,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/state_bifurcation_detection.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 45_000
  test "benchmark near_bifurcation?/2 with uncached analysis" do
    # Test performance when stability analysis needs to be computed
    uncached_states = [
      {"2D uncached", generate_state(2, 1)},
      {"5D uncached", generate_state(5, 3)},
      {"10D uncached", generate_state(10, 5)}
    ]

    benchmark_data = for {name, state} <- uncached_states do
      {name, fn -> State.near_bifurcation?(state) end}
    end

    Benchee.run(
      Map.new(benchmark_data),
      title: "State.near_bifurcation?/2 Performance with Uncached Stability Analysis",
      time: 4,
      memory_time: 2,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/state_bifurcation_uncached.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 60_000
  test "memory usage patterns for large state operations" do
    large_state_50d = generate_state(50, 25)
    large_state_100d = generate_state(100, 50)

    prev_time = DateTime.add(DateTime.utc_now(), -1, :second)
    large_prev_50d = State.new(
      variables: generate_variables(50),
      parameters: generate_parameters(25),
      timestamp: prev_time
    )

    Benchee.run(
      %{
        "new/1 - 50D state" => fn -> generate_state(50, 25) end,
        "new/1 - 100D state" => fn -> generate_state(100, 50) end,
        "validate/1 - 50D state" => fn -> State.validate(large_state_50d) end,
        "validate/1 - 100D state" => fn -> State.validate(large_state_100d) end,
        "analyze_stability/1 - 50D" => fn -> State.analyze_stability(large_state_50d) end,
        "compute_gradients/2 - 50D" => fn ->
          State.compute_gradients(large_state_50d, large_prev_50d)
        end
      },
      title: "Memory Usage for Large State Operations",
      time: 5,
      memory_time: 3,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/state_memory_usage.html"
      }
    )
  end

  @tag :benchmark
  @tag timeout: 45_000
  test "Complex module operations benchmark" do
    alias State.Complex

    # Generate test complex numbers
    complex_numbers = Enum.map(1..1000, fn i ->
      Complex.new(:rand.uniform() * 10 - 5, :rand.uniform() * 10 - 5)
    end)

    single_complex = Complex.new(3.14, -2.71)

    Benchee.run(
      %{
        "Complex.new/2" => fn -> Complex.new(:rand.uniform(), :rand.uniform()) end,
        "Complex.real/1" => fn -> Complex.real(single_complex) end,
        "Complex.imaginary/1" => fn -> Complex.imaginary(single_complex) end,
        "Extract real from 1000 numbers" => fn ->
          Enum.map(complex_numbers, &Complex.real/1)
        end,
        "Extract imaginary from 1000 numbers" => fn ->
          Enum.map(complex_numbers, &Complex.imaginary/1)
        end
      },
      title: "Complex Module Operations Performance",
      time: 2,
      memory_time: 1,
      formatters: [
        Benchee.Formatters.HTML,
        Benchee.Formatters.Console
      ],
      html: %{
        file: "test/benchmarks/state_complex_operations.html"
      }
    )
  end

  # Ensure benchmark output directory exists
  setup_all do
    File.mkdir_p!("test/benchmarks")
    :ok
  end
end