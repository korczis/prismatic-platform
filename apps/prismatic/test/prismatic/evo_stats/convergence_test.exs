defmodule Prismatic.EvoStats.ConvergenceTest do
  @moduledoc """
  Deterministic regression tests for the Convergence estimators fixed under #2046.

  - `effective_sample_size/1` summed the lag-0 autocorrelation (exactly 1), so an
    uncorrelated chain of n draws reported about n/3.
  - `gelman_rubin_test/2` divided by the between-chain variance, which is 0.0 for
    identical chains (ArithmeticError) or a rounding residue (absurd size), and read
    constant chains stuck on different values as converged.

  Random chains are generated after seeding the process, so every run sees the same
  data.
  """

  use ExUnit.Case, async: true

  alias Prismatic.EvoStats.Convergence

  setup do
    :rand.seed(:exsss, {2046, 17, 3})
    :ok
  end

  describe "Convergence.effective_sample_size/1" do
    test "an uncorrelated chain keeps nearly all of its draws" do
      chain = Enum.map(1..1000, fn _ -> :rand.normal() end)

      # Summing the lag-0 term gave tau >= 3 and an effective size near 333.
      assert Convergence.effective_sample_size(chain) >= 800
    end

    test "a strongly autocorrelated chain is discounted" do
      chain = Enum.scan(1..2000, 0.0, fn _, previous -> 0.9 * previous + :rand.normal() end)

      ess = Convergence.effective_sample_size(chain)

      assert ess > 0
      assert ess < 400
    end

    test "never exceeds the chain length when autocorrelations sum negative" do
      # Perfectly alternating chain: the biased estimator gives rho_k =
      # (-1)^k (12 - k) / 12. The sum stops before lag 11 (|rho_11| <= 0.1), so it is
      # -5/12, tau is 1/6 and n / tau would be 72 draws out of 12 without the floor.
      chain = Enum.map(1..12, fn i -> if rem(i, 2) == 0, do: 1.0, else: -1.0 end)

      assert Convergence.effective_sample_size(chain) == 12
    end

    test "returns 0 for chains too short to measure" do
      assert Convergence.effective_sample_size([1.0, 2.0, 3.0]) == 0
    end
  end

  describe "Convergence.effective_sample_size/1 on constant chains" do
    test "a constant chain keeps all of its draws whatever its value" do
      # The variance of a constant chain is a rounding residue for most values (0.55,
      # 7.7), and normalising the autocovariances by it gave an effective size of 1;
      # for values whose residue happened to be exactly 0.0 (1.0) it gave n.
      for value <- [1.0, 0.55, 0.3, 0.1, 1.65, 7.7, 1.0e6 + 0.1], n <- [10, 100] do
        assert Convergence.effective_sample_size(List.duplicate(value, n)) == n,
               "#{n} draws of #{value}"
      end
    end
  end

  describe "Convergence.gelman_rubin_test/2" do
    test "two identical chains do not raise and keep all draws" do
      chain = Enum.map(1..200, fn _ -> :rand.normal() end)

      # Between-chain variance is exactly 0.0 here; dividing by it raised.
      result = Convergence.gelman_rubin_test([chain, chain])

      assert result.effective_size == 400
      assert_in_delta result.r_hat, 1.0, 0.01
      assert result.converged
    end

    test "three identical chains cap the effective size at m * n" do
      # Chosen so the mean of three identical means misses each mean by one ulp (mean
      # 1.65; the three-way sum rounds). The between-chain variance is then a rounding
      # residue near 7e-31, not zero: a guard on b == 0 does not catch it, and
      # m * n * var_plus / b gives about 3e31. Only the cap at m * n does.
      chain = Enum.map(1..10, fn i -> i * 0.3 end)

      result = Convergence.gelman_rubin_test([chain, chain, chain])

      assert result.between_chain_var > 0.0
      assert result.between_chain_var < 1.0e-20
      assert result.effective_size == 30
    end

    test "chains with different means are not converged and lose effective size" do
      low = Enum.map(1..200, fn _ -> :rand.normal() end)
      high = Enum.map(1..200, fn _ -> :rand.normal() + 5.0 end)

      result = Convergence.gelman_rubin_test([low, high])

      assert result.r_hat > 1.1
      refute result.converged
      assert result.effective_size < 400
    end

    test "constant chains stuck on different values are not converged" do
      # Within-chain variance is 0, between-chain variance is not. R-hat used to
      # default to 1.0 whenever w was 0, so these read as converged.
      result =
        Convergence.gelman_rubin_test([List.duplicate(1.0, 10), List.duplicate(2.0, 10)])

      assert result.within_chain_var == 0.0
      assert result.between_chain_var > 0.0
      assert result.r_hat == :infinity
      refute result.converged
    end

    test "constant chains on the same value are converged" do
      result =
        Convergence.gelman_rubin_test([List.duplicate(1.0, 10), List.duplicate(1.0, 10)])

      assert result.r_hat == 1.0
      assert result.converged
      assert result.effective_size == 20
    end

    test "agreeing constant chains are converged whatever rounding residue they leave" do
      # Ten draws of 0.55 leave a within-chain variance near 1e-32, and three chains
      # of 1.65 or 7.7 a between-chain variance near 1e-30: exact-zero tests read
      # them as stuck apart (:infinity) or gave r_hat 1.5 and an effective size of 3.
      for value <- [0.55, 0.3, 0.1, 1.65, 7.7, 1.0e6 + 0.1], m <- [2, 3, 5] do
        result = Convergence.gelman_rubin_test(List.duplicate(List.duplicate(value, 10), m))

        assert {result.r_hat, result.converged, result.effective_size} == {1.0, true, m * 10},
               "#{m} chains of #{value}: #{inspect(result)}"
      end
    end

    test "constant chains apart by a small real amount are still not converged" do
      result =
        Convergence.gelman_rubin_test([List.duplicate(1.0, 10), List.duplicate(1.0 + 1.0e-9, 10)])

      assert result.r_hat == :infinity
      refute result.converged
    end

    test "fewer than two chains is reported, not measured" do
      result = Convergence.gelman_rubin_test([[1.0, 2.0]])

      assert result.r_hat == :infinity
      assert result.effective_size == 0
      assert is_binary(result.error)
    end
  end
end
