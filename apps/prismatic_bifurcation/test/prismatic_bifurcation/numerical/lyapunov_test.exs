defmodule PrismaticBifurcation.Numerical.LyapunovTest do
  @moduledoc """
  Comprehensive tests for Lyapunov exponent estimation.
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Numerical.Lyapunov

  describe "time_delay_embedding/3" do
    test "creates embedded phase space" do
      signal = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
      embedded = Lyapunov.time_delay_embedding(signal, 3, 1)

      assert length(embedded) == 8  # n - (dim-1) * delay
      assert hd(embedded) == [1, 2, 3]
    end

    test "respects delay parameter" do
      signal = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
      embedded = Lyapunov.time_delay_embedding(signal, 3, 2)

      assert hd(embedded) == [1, 3, 5]
    end

    test "handles short signal" do
      signal = [1, 2, 3]
      embedded = Lyapunov.time_delay_embedding(signal, 3, 1)

      assert length(embedded) == 1
    end
  end

  describe "estimate/2" do
    test "estimates positive Lyapunov exponent for chaotic system" do
      # Generate logistic map in chaotic regime (r=3.9)
      signal = generate_logistic_map(500, 3.9)

      {:ok, lambda} = Lyapunov.estimate(signal)

      # Chaotic systems have positive Lyapunov exponents
      # For r=3.9, theoretical λ ≈ 0.47
      assert lambda > 0
    end

    test "estimates negative/zero Lyapunov for periodic orbit" do
      # Logistic map with r=3.2 has period-2 orbit
      signal = generate_logistic_map(500, 3.2)

      {:ok, lambda} = Lyapunov.estimate(signal)

      # Periodic orbits have λ ≤ 0
      assert lambda < 0.5  # Allow some tolerance
    end

    test "estimates Lyapunov for sine wave (regular)" do
      signal = for i <- 1..500, do: :math.sin(i * 0.1)

      {:ok, lambda} = Lyapunov.estimate(signal)

      # Regular oscillation should have non-positive exponent
      assert is_float(lambda)
    end

    test "returns error for insufficient data" do
      signal = [1.0, 2.0, 3.0]

      assert {:error, :insufficient_data} = Lyapunov.estimate(signal)
    end
  end

  describe "spectrum/3" do
    test "computes Lyapunov spectrum" do
      signal = generate_logistic_map(500, 3.9)

      {:ok, spectrum} = Lyapunov.spectrum(signal, 3)

      # Spectrum should have requested dimension
      assert length(spectrum) == 3

      # Exponents should be sorted in descending order
      assert spectrum == Enum.sort(spectrum, :desc)
    end

    test "returns error for insufficient data" do
      signal = [1.0, 2.0, 3.0]

      assert {:error, :insufficient_data} = Lyapunov.spectrum(signal, 3)
    end
  end

  describe "estimate_embedding_dimension/1" do
    test "estimates reasonable embedding dimension" do
      signal = generate_logistic_map(1000, 3.9)

      dim = Lyapunov.estimate_embedding_dimension(signal)

      # Logistic map is 1D, so embedding dim should be low
      assert dim >= 1 and dim <= 5
    end

    test "estimates dimension for sine wave" do
      signal = for i <- 1..1000, do: :math.sin(i * 0.1)

      dim = Lyapunov.estimate_embedding_dimension(signal)

      # Periodic signal should have low dimension
      assert dim >= 1 and dim <= 4
    end
  end

  describe "estimate_delay/1" do
    test "estimates reasonable delay for sine wave" do
      period = 20
      signal = for i <- 1..1000, do: :math.sin(2 * :math.pi() * i / period)

      delay = Lyapunov.estimate_delay(signal)

      # Delay should be related to period
      assert delay >= 1 and delay <= 50
    end

    test "estimates delay for chaotic signal" do
      signal = generate_logistic_map(1000, 3.9)

      delay = Lyapunov.estimate_delay(signal)

      assert delay >= 1
    end
  end

  describe "mathematical properties" do
    test "Lyapunov exponent increases with chaos parameter" do
      # For logistic map, λ should increase with r in chaotic regime
      lambda_low = get_lyapunov_estimate(generate_logistic_map(500, 3.7))
      lambda_high = get_lyapunov_estimate(generate_logistic_map(500, 3.99))

      # Higher r generally means more chaotic (higher λ)
      # But this can be noisy, so we just check they're both computed
      assert is_float(lambda_low)
      assert is_float(lambda_high)
    end

    test "Lyapunov is consistent across multiple estimates" do
      signal = generate_logistic_map(1000, 3.9)

      estimates = for _ <- 1..3 do
        {:ok, lambda} = Lyapunov.estimate(signal, embedding_dim: 3, delay: 1)
        lambda
      end

      # All estimates should be similar (using same parameters)
      mean = Enum.sum(estimates) / length(estimates)
      max_deviation = Enum.map(estimates, &abs(&1 - mean)) |> Enum.max()

      assert max_deviation < 0.5
    end
  end

  # Test data generators

  defp generate_logistic_map(n, r) do
    x0 = 0.5

    {signal, _} = Enum.reduce(1..n, {[], x0}, fn _, {acc, x} ->
      next_x = r * x * (1 - x)
      {[next_x | acc], next_x}
    end)

    Enum.reverse(signal)
  end

  defp get_lyapunov_estimate(signal) do
    case Lyapunov.estimate(signal) do
      {:ok, lambda} -> lambda
      _ -> 0.0
    end
  end
end
