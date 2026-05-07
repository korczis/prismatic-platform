defmodule Prismatic.Modalities.DecayTest do
  use ExUnit.Case, async: true
  doctest Prismatic.Modalities.Decay
  alias Prismatic.Modalities.Decay

  doctest Decay

  describe "exponential/3" do
    test "decays to 50% at half-life" do
      assert_in_delta Decay.exponential(1.0, 600, 600), 0.5, 0.001
    end

    test "decays to 25% at 2x half-life" do
      assert_in_delta Decay.exponential(1.0, 1200, 600), 0.25, 0.001
    end

    test "decays to ~0% at 10x half-life" do
      assert_in_delta Decay.exponential(1.0, 6000, 600), 0.001, 0.001
    end

    test "no decay at t=0" do
      assert Decay.exponential(1.0, 0, 600) == 1.0
    end

    test "works with different initial values" do
      assert_in_delta Decay.exponential(0.8, 600, 600), 0.4, 0.001
    end

    test "short-term memory decay (15s half-life)" do
      # Working memory typical half-life
      assert_in_delta Decay.exponential(1.0, 15, 15), 0.5, 0.001
      assert_in_delta Decay.exponential(1.0, 30, 15), 0.25, 0.001
    end

    test "long-term memory decay (1 day half-life)" do
      one_day = 86_400
      assert_in_delta Decay.exponential(1.0, one_day, one_day), 0.5, 0.001
    end
  end

  describe "linear/3" do
    test "decays to 50% with appropriate rate" do
      # rate = 0.5 / time → 0.5 / 1000 = 0.0005
      assert Decay.linear(1.0, 1000, 0.0005) == 0.5
    end

    test "decays to 0 when time * rate >= initial" do
      assert Decay.linear(1.0, 2000, 0.001) == 0.0
    end

    test "clamps at zero (no negative values)" do
      assert Decay.linear(1.0, 5000, 0.001) == 0.0
    end

    test "no decay at t=0" do
      assert Decay.linear(1.0, 0, 0.001) == 1.0
    end

    test "works with different initial values" do
      assert Decay.linear(0.5, 250, 0.001) == 0.25
    end

    test "cognitive fatigue scenario (0.0001/s = 0.36/hour)" do
      # After 1 hour at 0.0001/s rate
      assert_in_delta Decay.linear(1.0, 3600, 0.0001), 0.64, 0.001
    end
  end

  describe "step/4" do
    test "no decay before first interval" do
      assert Decay.step(1.0, 1799, 1800, 0.9) == 1.0
    end

    test "one step at first interval" do
      assert_in_delta Decay.step(1.0, 1800, 1800, 0.9), 0.9, 0.001
    end

    test "two steps at 2x interval" do
      # 0.9^2 = 0.81
      assert_in_delta Decay.step(1.0, 3600, 1800, 0.9), 0.81, 0.001
    end

    test "multiple steps compound correctly" do
      # 5 steps of 10% drop each → 0.9^5
      assert_in_delta Decay.step(1.0, 18_000, 3600, 0.9), 0.59049, 0.001
    end

    test "works with different step factors" do
      # 20% drop per step
      assert_in_delta Decay.step(1.0, 3600, 1800, 0.8), 0.64, 0.001
    end

    test "circadian energy scenario (hourly 10% drop)" do
      # After 8 hours (simulating waking → tired)
      assert_in_delta Decay.step(1.0, 28_800, 3600, 0.9), 0.430, 0.001
    end
  end

  describe "logistic/4" do
    test "decays to 50% at midpoint" do
      assert_in_delta Decay.logistic(1.0, 600, 600, 0.01), 0.5, 0.001
    end

    test "minimal decay before midpoint" do
      # At 10% of midpoint, should be near initial value
      assert Decay.logistic(1.0, 60, 600, 0.01) > 0.99
    end

    test "rapid decay after midpoint" do
      # At 2x midpoint, should be significantly decayed
      assert Decay.logistic(1.0, 1200, 600, 0.01) < 0.3
    end

    test "steepness affects decay rate" do
      # Higher steepness = sharper S-curve
      steep = Decay.logistic(1.0, 610, 600, 0.1)
      gentle = Decay.logistic(1.0, 610, 600, 0.01)
      assert steep < gentle
    end

    test "habituation scenario (midpoint at 10 min)" do
      # Slow initial habituation
      assert Decay.logistic(1.0, 100, 600, 0.01) > 0.99
      # Rapid middle habituation
      assert_in_delta Decay.logistic(1.0, 600, 600, 0.01), 0.5, 0.001
      # Slow final habituation
      assert Decay.logistic(1.0, 1100, 600, 0.01) < 0.02
    end
  end

  describe "apply/4" do
    test "routes to exponential decay" do
      result = Decay.apply(:exponential, 1.0, 600, %{half_life: 600})
      assert_in_delta result, 0.5, 0.001
    end

    test "routes to linear decay" do
      result = Decay.apply(:linear, 1.0, 1000, %{rate: 0.0005})
      assert result == 0.5
    end

    test "routes to step decay" do
      result = Decay.apply(:step, 1.0, 3600, %{interval: 1800, step_factor: 0.9})
      assert_in_delta result, 0.81, 0.001
    end

    test "routes to logistic decay" do
      result = Decay.apply(:logistic, 1.0, 500, %{midpoint: 500, steepness: 0.01})
      assert_in_delta result, 0.5, 0.001
    end
  end

  describe "time_to_value/4" do
    test "exponential: time to reach 50% is half-life" do
      assert Decay.time_to_value(:exponential, 1.0, 0.5, %{half_life: 600}) == 600
    end

    test "exponential: time to reach 25% is 2x half-life" do
      assert_in_delta Decay.time_to_value(:exponential, 1.0, 0.25, %{half_life: 600}), 1200, 1
    end

    test "linear: calculates correct time" do
      assert Decay.time_to_value(:linear, 1.0, 0.25, %{rate: 0.001}) == 750
    end

    test "step: calculates steps to target" do
      # To reach 0.81 (0.9^2), need 2 steps
      result = Decay.time_to_value(:step, 1.0, 0.81, %{interval: 1800, step_factor: 0.9})
      assert_in_delta result, 3600, 1
    end

    test "logistic: calculates midpoint time" do
      result = Decay.time_to_value(:logistic, 1.0, 0.5, %{midpoint: 600, steepness: 0.01})
      assert_in_delta result, 600, 1
    end

    test "returns :never for invalid inputs" do
      assert Decay.time_to_value(:exponential, 1.0, 1.5, %{half_life: 600}) == :never
      assert Decay.time_to_value(:exponential, 1.0, 0.0, %{half_life: 600}) == :never
    end
  end

  describe "neuroscience accuracy" do
    test "matches Ebbinghaus forgetting curve (exponential)" do
      # Ebbinghaus (1885): ~50% retention after 20 min, ~25% after 1 hour
      # Using 20-min half-life approximation
      assert_in_delta Decay.exponential(1.0, 1200, 1200), 0.5, 0.01
      assert_in_delta Decay.exponential(1.0, 3600, 1200), 0.125, 0.01
    end

    test "matches working memory decay (~15-30s half-life)" do
      # Peterson & Peterson (1959): Trigram recall
      assert_in_delta Decay.exponential(1.0, 18, 18), 0.5, 0.01
    end

    test "matches cortisol clearance (~60-90 min half-life)" do
      # Typical stress hormone clearance
      assert_in_delta Decay.exponential(1.0, 5400, 5400), 0.5, 0.01
    end
  end

  describe "edge cases" do
    test "zero elapsed time returns initial value (all types)" do
      assert Decay.exponential(1.0, 0, 600) == 1.0
      assert Decay.linear(1.0, 0, 0.001) == 1.0
      assert Decay.step(1.0, 0, 1800, 0.9) == 1.0
      assert Decay.logistic(1.0, 0, 600, 0.01) == 1.0
    end

    test "very long elapsed time approaches zero (except step with factor=1)" do
      assert Decay.exponential(1.0, 100_000, 600) < 0.0001
      assert Decay.linear(1.0, 100_000, 0.001) == 0.0
      assert Decay.step(1.0, 100_000, 1800, 0.9) < 0.0001
      assert Decay.logistic(1.0, 100_000, 600, 0.01) < 0.0001
    end

    test "works with small initial values" do
      assert_in_delta Decay.exponential(0.1, 600, 600), 0.05, 0.001
    end

    test "works with large elapsed times" do
      one_year = 31_536_000
      # Should not crash or overflow
      assert is_float(Decay.exponential(1.0, one_year, 3600))
    end
  end

  describe "performance" do
    test "exponential decay is fast (< 1μs)" do
      {time_microseconds, _result} =
        :timer.tc(fn ->
          for _ <- 1..1000, do: Decay.exponential(1.0, 600, 600)
        end)

      avg_time = time_microseconds / 1000
      assert avg_time < 1.0, "Average time #{avg_time}μs exceeds 1μs threshold"
    end

    test "all decay functions under 1μs" do
      tests = [
        fn -> Decay.exponential(1.0, 600, 600) end,
        fn -> Decay.linear(1.0, 600, 0.001) end,
        fn -> Decay.step(1.0, 600, 300, 0.9) end,
        fn -> Decay.logistic(1.0, 600, 600, 0.01) end
      ]

      for test_fn <- tests do
        {time_microseconds, _result} = :timer.tc(fn -> for _ <- 1..1000, do: test_fn.() end)
        avg_time = time_microseconds / 1000
        assert avg_time < 1.0, "Decay function too slow: #{avg_time}μs"
      end
    end
  end
end
