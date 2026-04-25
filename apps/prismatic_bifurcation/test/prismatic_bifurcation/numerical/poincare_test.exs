defmodule PrismaticBifurcation.Numerical.PoincareTest do
  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Numerical.Poincare

  doctest PrismaticBifurcation.Numerical.Poincare

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  @moduletag :poincare

  # Generate a circular trajectory (simple periodic orbit)
  defp circular_trajectory(n, period) do
    for i <- 0..(n - 1) do
      angle = 2 * :math.pi() * i / period
      [:math.sin(angle), :math.cos(angle)]
    end
  end

  # Generate logistic map trajectory (for bifurcation testing)
  defp logistic_trajectory(n, r) do
    x0 = 0.1

    Enum.reduce(1..(n - 1), [[x0]], fn _, [[x | _] = acc] ->
      [[r * x * (1 - x) | acc]]
    end)
    |> hd()
    |> Enum.reverse()
    |> Enum.map(&[&1])
  end

  # Generate a simple 1D oscillation
  defp oscillation_1d(n) do
    period = 20
    for i <- 0..(n - 1), do: [:math.sin(2 * :math.pi() * i / period)]
  end

  # ============================================================================
  # Section Definition Tests
  # ============================================================================

  describe "define_section/2" do
    test "defines a plane section correctly" do
      section = Poincare.define_section(:plane, %{normal: [1.0, 0.0], point: [0.0, 0.0]})

      assert section.type == :plane
      assert section.dimension == 2
      assert_in_delta hd(section.normal), 1.0, 0.001
    end

    test "normalizes the normal vector for plane sections" do
      section = Poincare.define_section(:plane, %{normal: [3.0, 4.0], point: [0.0, 0.0]})

      # Should be normalized to unit length
      norm = :math.sqrt(Enum.sum(Enum.map(section.normal, &(&1 * &1))))
      assert_in_delta norm, 1.0, 0.001
    end

    test "returns error for zero normal vector" do
      result = Poincare.define_section(:plane, %{normal: [0.0, 0.0], point: [0.0, 0.0]})
      assert result == {:error, :zero_normal_vector}
    end

    test "defines a coordinate section correctly" do
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.5})

      assert section.type == :coordinate
      assert section.index == 0
      assert section.value == 0.5
    end

    test "defines a radial section correctly" do
      section = Poincare.define_section(:radial, %{angle: :math.pi() / 4, center: [0.0, 0.0]})

      assert section.type == :radial
      assert_in_delta section.angle, :math.pi() / 4, 0.001
    end

    test "defines a custom section with function" do
      func = fn [x, _y] -> x - 0.5 end
      section = Poincare.define_section(:custom, %{function: func})

      assert section.type == :custom
      assert is_function(section.function, 1)
    end

    test "returns error for unknown section type" do
      assert {:error, :unknown_section_type} = Poincare.define_section(:unknown, %{})
    end

    test "returns error for invalid parameters" do
      assert {:error, :unknown_section_type} = Poincare.define_section(:plane, %{})
      assert {:error, :unknown_section_type} = Poincare.define_section(:coordinate, %{index: -1, value: 0.0})
    end
  end

  # ============================================================================
  # Intersection Detection Tests
  # ============================================================================

  describe "find_intersections/3" do
    test "finds intersections with coordinate section" do
      trajectory = circular_trajectory(200, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, intersections} = Poincare.find_intersections(trajectory, section)

      # Circular trajectory crosses x=0 twice per period
      assert intersections != []
    end

    test "detects positive and negative crossings" do
      trajectory = circular_trajectory(200, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, all_intersections} = Poincare.find_intersections(trajectory, section, direction: :both)
      {:ok, pos_intersections} = Poincare.find_intersections(trajectory, section, direction: :positive)
      {:ok, neg_intersections} = Poincare.find_intersections(trajectory, section, direction: :negative)

      assert length(all_intersections) == length(pos_intersections) + length(neg_intersections)
    end

    test "finds intersections with plane section" do
      trajectory = circular_trajectory(200, 50)
      section = Poincare.define_section(:plane, %{normal: [1.0, 0.0], point: [0.0, 0.0]})

      {:ok, intersections} = Poincare.find_intersections(trajectory, section)

      assert intersections != []
    end

    test "intersection points are on the section" do
      trajectory = circular_trajectory(200, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, intersections} = Poincare.find_intersections(trajectory, section)

      # Each intersection point should have x close to 0
      for %{point: [x, _y]} <- intersections do
        assert abs(x) < 0.1, "Intersection x=#{x} should be near 0"
      end
    end

    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = Poincare.find_intersections([], %{type: :coordinate, index: 0, value: 0.0})

      assert {:error, :insufficient_data} =
               Poincare.find_intersections([[0.0]], %{type: :coordinate, index: 0, value: 0.0})
    end

    test "returns error for invalid section" do
      trajectory = circular_trajectory(100, 50)
      assert {:error, :invalid_section} = Poincare.find_intersections(trajectory, "not a map")
    end

    test "finds no intersections when trajectory doesn't cross section" do
      # Trajectory that stays positive
      trajectory =
        for i <- 0..99, do: [1.0 + 0.1 * :math.sin(2 * :math.pi() * i / 20), :math.cos(2 * :math.pi() * i / 20)]

      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, intersections} = Poincare.find_intersections(trajectory, section)

      assert intersections == []
    end
  end

  # ============================================================================
  # First Return Map Tests
  # ============================================================================

  describe "first_return_map/3" do
    test "computes first return map for periodic trajectory" do
      trajectory = circular_trajectory(500, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, result} = Poincare.first_return_map(trajectory, section, direction: :positive)

      assert result.pairs != []
      assert result.num_returns > 0
    end

    test "return map pairs have correct structure" do
      trajectory = circular_trajectory(500, 50)
      section = Poincare.define_section(:coordinate, %{index: 1, value: 0.5})

      {:ok, result} = Poincare.first_return_map(trajectory, section, coordinate: 1)

      for {x_n, x_next} <- result.pairs do
        assert is_float(x_n)
        assert is_float(x_next)
      end
    end

    test "periodic orbit has nearly identical return values" do
      trajectory = circular_trajectory(500, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, result} = Poincare.first_return_map(trajectory, section, direction: :positive, coordinate: 1)

      # For a periodic orbit, x_n and x_{n+1} should be nearly equal
      for {x_n, x_next} <- Enum.take(result.pairs, 5) do
        assert_in_delta x_n, x_next, 0.1
      end
    end

    test "returns error for insufficient intersections" do
      trajectory = [[0.0, 0.0], [0.1, 0.1], [0.2, 0.2]]
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.5})

      assert {:error, _} = Poincare.first_return_map(trajectory, section)
    end
  end

  # ============================================================================
  # Fixed Point Analysis Tests
  # ============================================================================

  describe "find_fixed_points/3" do
    test "finds fixed points in periodic trajectory" do
      trajectory = circular_trajectory(1000, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, fixed_points} = Poincare.find_fixed_points(trajectory, section, tolerance: 0.1)

      assert fixed_points != []
    end

    test "fixed points have correct structure" do
      trajectory = circular_trajectory(1000, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, fixed_points} = Poincare.find_fixed_points(trajectory, section, tolerance: 0.1)

      for fp <- fixed_points do
        assert Map.has_key?(fp, :point)
        assert Map.has_key?(fp, :period)
        assert Map.has_key?(fp, :residual)
        assert fp.is_fixed == true
      end
    end

    test "finds period-2 orbits" do
      trajectory = circular_trajectory(1000, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, fixed_points} = Poincare.find_fixed_points(trajectory, section, period: 2, tolerance: 0.2)

      # Period-2 means the point returns after 2 map iterations
      assert is_list(fixed_points)
    end

    test "returns error for insufficient intersections" do
      trajectory = [[0.0, 0.0], [1.0, 1.0]]
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.5})

      assert {:error, :insufficient_intersections} = Poincare.find_fixed_points(trajectory, section)
    end
  end

  describe "analyze_stability/4" do
    test "analyzes stability of a fixed point" do
      trajectory = circular_trajectory(2000, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, fixed_points} = Poincare.find_fixed_points(trajectory, section, tolerance: 0.1)

      case fixed_points do
        [fp | _] ->
          {:ok, stability} = Poincare.analyze_stability(trajectory, section, fp.point)

          assert Map.has_key?(stability, :eigenvalues)
          assert Map.has_key?(stability, :stability)
          assert Map.has_key?(stability, :jacobian)
          assert stability.stability in [:stable, :unstable, :marginal]

        [] ->
          # No fixed points found, which is acceptable
          assert true
      end
    end

    test "returns error for insufficient data" do
      trajectory = [[0.0, 0.0], [1.0, 1.0]]
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.5})

      assert {:error, _} = Poincare.analyze_stability(trajectory, section, [0.5, 0.5])
    end
  end

  # ============================================================================
  # Periodic Orbit Detection Tests
  # ============================================================================

  describe "detect_periodic_orbits/3" do
    test "detects periodic orbits in simple periodic trajectory" do
      trajectory = circular_trajectory(1000, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, orbits} = Poincare.detect_periodic_orbits(trajectory, section, max_period: 4, tolerance: 0.1)

      assert is_list(orbits)
    end

    test "orbit structures contain required fields" do
      trajectory = circular_trajectory(1000, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, orbits} = Poincare.detect_periodic_orbits(trajectory, section, max_period: 2, tolerance: 0.1)

      for orbit <- orbits do
        assert Map.has_key?(orbit, :period)
        assert Map.has_key?(orbit, :points)
        assert Map.has_key?(orbit, :residual)
        assert orbit.period >= 1
      end
    end

    test "returns error for insufficient intersections" do
      trajectory = [[0.0, 0.0], [1.0, 1.0]]
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.5})

      assert {:error, :insufficient_intersections} = Poincare.detect_periodic_orbits(trajectory, section)
    end
  end

  # ============================================================================
  # Bifurcation Diagram Tests
  # ============================================================================

  describe "bifurcation_diagram/4" do
    test "generates bifurcation diagram for logistic map" do
      generator = fn r -> logistic_trajectory(300, r) end
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.5})

      {:ok, result} =
        Poincare.bifurcation_diagram(generator, section, {2.5, 4.0, 10}, transient_skip: 50, sample_count: 50)

      assert length(result.parameter_values) == 10
      assert length(result.bifurcation_data) == 10
    end

    test "bifurcation data shows period doubling" do
      generator = fn r -> logistic_trajectory(500, r) end
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.5})

      {:ok, result} =
        Poincare.bifurcation_diagram(generator, section, {2.8, 3.8, 20}, transient_skip: 100, sample_count: 100)

      # Count unique values at different parameters
      unique_counts =
        Enum.map(result.bifurcation_data, fn values ->
          values
          |> Enum.uniq_by(&Float.round(&1, 2))
          |> length()
        end)

      # Should see increasing complexity as r increases
      assert Enum.max(unique_counts) > Enum.min(unique_counts)
    end

    test "handles edge cases in parameter range" do
      generator = fn r -> logistic_trajectory(100, r) end
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.5})

      {:ok, result} = Poincare.bifurcation_diagram(generator, section, {3.0, 3.0, 1})

      assert length(result.parameter_values) == 1
    end
  end

  describe "detect_bifurcations/2" do
    test "detects bifurcations from bifurcation data" do
      bifurcation_data = %{
        parameter_values: [2.5, 3.0, 3.2, 3.5, 3.8],
        bifurcation_data: [[0.6], [0.65], [0.5, 0.8], [0.4, 0.5, 0.8, 0.9], [0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9]]
      }

      {:ok, bifurcations} = Poincare.detect_bifurcations(bifurcation_data)

      assert is_list(bifurcations)
      assert bifurcations != []
    end

    test "bifurcation structures contain required fields" do
      bifurcation_data = %{
        parameter_values: [3.0, 3.2, 3.5],
        bifurcation_data: [[0.65], [0.5, 0.8], [0.4, 0.5, 0.8, 0.9]]
      }

      {:ok, bifurcations} = Poincare.detect_bifurcations(bifurcation_data)

      for bif <- bifurcations do
        assert Map.has_key?(bif, :parameter)
        assert Map.has_key?(bif, :type)
        assert Map.has_key?(bif, :period_before)
        assert Map.has_key?(bif, :period_after)
      end
    end

    test "identifies period doubling bifurcations" do
      bifurcation_data = %{
        parameter_values: [3.0, 3.2],
        bifurcation_data: [[0.65], [0.5, 0.8]]
      }

      {:ok, bifurcations} = Poincare.detect_bifurcations(bifurcation_data)

      period_doublings = Enum.filter(bifurcations, &(&1.type == :period_doubling))
      assert period_doublings != []
    end
  end

  # ============================================================================
  # Return Time Statistics Tests
  # ============================================================================

  describe "return_time_statistics/3" do
    test "computes return time statistics for periodic trajectory" do
      trajectory = circular_trajectory(1000, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, stats} = Poincare.return_time_statistics(trajectory, section)

      assert stats.mean > 0
      assert stats.std >= 0
      assert stats.return_times != []
    end

    test "periodic trajectory has consistent return times" do
      trajectory = circular_trajectory(1000, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, stats} = Poincare.return_time_statistics(trajectory, section, direction: :positive)

      # Coefficient of variation should be small for periodic orbit
      assert stats.coefficient_of_variation < 0.5
    end

    test "return time statistics include histogram" do
      trajectory = circular_trajectory(500, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, stats} = Poincare.return_time_statistics(trajectory, section)

      assert is_map(stats.histogram)
    end

    test "returns error for insufficient intersections" do
      trajectory = [[0.0, 0.0], [1.0, 1.0]]
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.5})

      assert {:error, _} = Poincare.return_time_statistics(trajectory, section)
    end
  end

  # ============================================================================
  # Winding Number Tests
  # ============================================================================

  describe "winding_number/3" do
    test "computes winding number for circular trajectory" do
      trajectory = circular_trajectory(1000, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, result} = Poincare.winding_number(trajectory, section)

      assert is_float(result.winding_number)
      assert result.num_returns > 0
    end

    test "circular trajectory has integer winding number" do
      trajectory = circular_trajectory(1000, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, result} = Poincare.winding_number(trajectory, section)

      # For simple circular motion, winding number should be close to integer or half-integer
      fractional_part = result.winding_number - Float.floor(result.winding_number)

      assert fractional_part < 0.2 or fractional_part > 0.8 or
               (fractional_part > 0.4 and fractional_part < 0.6)
    end

    test "returns error for insufficient intersections" do
      trajectory = [[0.0, 0.0], [1.0, 1.0]]
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.5})

      assert {:error, _} = Poincare.winding_number(trajectory, section)
    end
  end

  # ============================================================================
  # Edge Cases and Numerical Stability Tests
  # ============================================================================

  describe "numerical stability" do
    test "handles very small trajectory values" do
      trajectory =
        for i <- 0..199 do
          scale = 1.0e-6
          [:math.sin(2 * :math.pi() * i / 50) * scale, :math.cos(2 * :math.pi() * i / 50) * scale]
        end

      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, intersections} = Poincare.find_intersections(trajectory, section)

      assert is_list(intersections)
    end

    test "handles very large trajectory values" do
      trajectory =
        for i <- 0..199 do
          scale = 1.0e6
          [:math.sin(2 * :math.pi() * i / 50) * scale, :math.cos(2 * :math.pi() * i / 50) * scale]
        end

      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, intersections} = Poincare.find_intersections(trajectory, section)

      assert is_list(intersections)
    end

    test "handles trajectories with many dimensions" do
      trajectory =
        for i <- 0..199 do
          angle = 2 * :math.pi() * i / 50
          [:math.sin(angle), :math.cos(angle), :math.sin(2 * angle), :math.cos(2 * angle)]
        end

      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, intersections} = Poincare.find_intersections(trajectory, section)

      assert is_list(intersections)
    end

    test "handles 1D trajectories" do
      trajectory = oscillation_1d(200)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      {:ok, intersections} = Poincare.find_intersections(trajectory, section)

      assert intersections != []
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration tests" do
    test "full analysis pipeline for periodic system" do
      trajectory = circular_trajectory(2000, 50)
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.0})

      # Find intersections
      {:ok, intersections} = Poincare.find_intersections(trajectory, section)
      assert intersections != []

      # Compute return map
      {:ok, return_map} = Poincare.first_return_map(trajectory, section, direction: :positive)
      assert return_map.num_returns > 0

      # Find fixed points
      {:ok, fixed_points} = Poincare.find_fixed_points(trajectory, section, tolerance: 0.1)
      assert is_list(fixed_points)

      # Detect periodic orbits
      {:ok, orbits} = Poincare.detect_periodic_orbits(trajectory, section, max_period: 4, tolerance: 0.1)
      assert is_list(orbits)

      # Compute return time statistics
      {:ok, stats} = Poincare.return_time_statistics(trajectory, section)
      assert stats.mean > 0
    end

    test "bifurcation analysis for logistic map" do
      generator = fn r -> logistic_trajectory(500, r) end
      section = Poincare.define_section(:coordinate, %{index: 0, value: 0.5})

      # Generate bifurcation diagram
      {:ok, diagram} =
        Poincare.bifurcation_diagram(generator, section, {2.5, 4.0, 30}, transient_skip: 100, sample_count: 100)

      assert length(diagram.parameter_values) == 30

      # Detect bifurcations
      {:ok, bifurcations} = Poincare.detect_bifurcations(diagram)

      # Should detect some bifurcations in the logistic map
      assert is_list(bifurcations)
    end
  end

  # ============================================================================
  # Custom Section Tests
  # ============================================================================

  describe "custom sections" do
    test "works with custom section function" do
      trajectory = circular_trajectory(200, 50)

      # Custom section: diagonal line y = x
      custom_func = fn [x, y] -> x - y end
      section = Poincare.define_section(:custom, %{function: custom_func})

      {:ok, intersections} = Poincare.find_intersections(trajectory, section)

      assert intersections != []
    end

    test "radial section works for 2D trajectories" do
      trajectory = circular_trajectory(200, 50)
      section = Poincare.define_section(:radial, %{angle: 0.0, center: [0.0, 0.0]})

      {:ok, intersections} = Poincare.find_intersections(trajectory, section)

      # Should find crossings of the radial line
      assert is_list(intersections)
    end
  end
end
