defmodule Prismatic.EvoStats.BayesianGeneticsTest do
  @moduledoc """
  Regression tests for `BayesianGenetics.kl_divergence/2` (#2046).

  KL used to be estimated from two histograms that dropped empty bins, so it could go
  negative and was biased above zero for identical distributions. It is now computed
  from closed forms, with `:infinity` and typed errors where no finite closed form
  applies.
  """

  use ExUnit.Case, async: true

  alias Prismatic.EvoStats.BayesianGenetics

  doctest Prismatic.EvoStats.BayesianGenetics, only: [kl_divergence: 2]

  describe "BayesianGenetics.kl_divergence/2 — closed forms" do
    test "normal against normal matches the textbook value" do
      assert {:ok, kl} =
               BayesianGenetics.kl_divergence(
                 {:normal, %{mean: 5.0, std: 1.0}},
                 {:normal, %{mean: 6.0, std: 1.2}}
               )

      # log(1.2) + (1 + 1) / (2 * 1.44) - 1/2
      assert_in_delta kl, 0.376766001238399, 1.0e-12
    end

    test "every supported family gives zero against itself" do
      # Equal arguments, so these pairs alone would also pass under a dist1 == dist2
      # shortcut. The last pair would not: an exponential and the gamma of shape 1 that
      # is the same distribution are different terms, and only the formula gives 0.
      pairs = [
        {{:normal, %{mean: 0.3, std: 0.7}}, {:normal, %{mean: 0.3, std: 0.7}}},
        {{:log_normal, %{mu: 0.1, sigma: 0.2}}, {:log_normal, %{mu: 0.1, sigma: 0.2}}},
        {{:exponential, %{rate: 1.5}}, {:exponential, %{rate: 1.5}}},
        {{:gamma, %{shape: 2.5, scale: 1.3}}, {:gamma, %{shape: 2.5, scale: 1.3}}},
        {{:beta, %{alpha: 3.0, beta: 4.0}}, {:beta, %{alpha: 3.0, beta: 4.0}}},
        {{:uniform, %{min: 0.0, max: 2.0}}, {:uniform, %{min: 0, max: 2}}},
        {{:exponential, %{rate: 1.5}}, {:gamma, %{shape: 1.0, scale: 1.0 / 1.5}}}
      ]

      for {d1, d2} <- pairs do
        assert {:ok, kl} = BayesianGenetics.kl_divergence(d1, d2)
        assert abs(kl) < 1.0e-12, "expected 0 for #{inspect(d1)}, got #{kl}"
      end
    end

    test "distinct members of a family have strictly positive divergence" do
      pairs = [
        {{:normal, %{mean: 0.0, std: 1.0}}, {:normal, %{mean: 0.1, std: 1.0}}},
        {{:log_normal, %{mu: 0.0, sigma: 0.5}}, {:log_normal, %{mu: 0.0, sigma: 0.6}}},
        {{:exponential, %{rate: 1.0}}, {:exponential, %{rate: 1.1}}},
        {{:gamma, %{shape: 2.0, scale: 1.0}}, {:gamma, %{shape: 2.1, scale: 1.0}}},
        {{:beta, %{alpha: 2.0, beta: 2.0}}, {:beta, %{alpha: 2.0, beta: 2.2}}},
        {{:uniform, %{min: 0.0, max: 1.0}}, {:uniform, %{min: -0.1, max: 1.0}}}
      ]

      for {d1, d2} <- pairs do
        assert {:ok, kl} = BayesianGenetics.kl_divergence(d1, d2)
        assert kl > 0.0, "expected KL > 0 for #{inspect(d1)} || #{inspect(d2)}, got #{kl}"
      end
    end

    test "beta and gamma match independently computed values" do
      # KL(Beta(2,2) || Beta(1,1)) = ln 6 + 2 psi(2) - 2 psi(4), the negated entropy of
      # Beta(2,2).
      assert {:ok, beta_kl} =
               BayesianGenetics.kl_divergence(
                 {:beta, %{alpha: 2, beta: 2}},
                 {:beta, %{alpha: 1, beta: 1}}
               )

      assert_in_delta beta_kl, 0.1250928025613883, 1.0e-9

      # KL(Gamma(2, 1) || Gamma(3, 1)) = ln 2 - psi(2)
      assert {:ok, gamma_kl} =
               BayesianGenetics.kl_divergence(
                 {:gamma, %{shape: 2.0, scale: 1.0}},
                 {:gamma, %{shape: 3.0, scale: 1.0}}
               )

      assert_in_delta gamma_kl, 0.2703628455024083, 1.0e-9
    end

    test "an exponential is compared with a gamma as a gamma of shape 1" do
      expected = :math.log(2.0) - 0.5

      assert {:ok, exp_exp} =
               BayesianGenetics.kl_divergence(
                 {:exponential, %{rate: 1.0}},
                 {:exponential, %{rate: 0.5}}
               )

      assert {:ok, exp_gamma} =
               BayesianGenetics.kl_divergence(
                 {:exponential, %{rate: 1.0}},
                 {:gamma, %{shape: 1.0, scale: 2.0}}
               )

      assert_in_delta exp_exp, expected, 1.0e-12
      assert_in_delta exp_gamma, expected, 1.0e-9
    end
  end

  describe "BayesianGenetics.kl_divergence/2 — infinite and unsupported" do
    test "a uniform not contained in the other uniform is infinitely divergent" do
      narrow = {:uniform, %{min: 0.0, max: 1.0}}
      wide = {:uniform, %{min: 0.0, max: 2.0}}

      assert {:ok, kl} = BayesianGenetics.kl_divergence(narrow, wide)
      assert_in_delta kl, :math.log(2.0), 1.0e-12

      assert {:ok, :infinity} = BayesianGenetics.kl_divergence(wide, narrow)
    end

    test "unbounded mass against a bounded support is infinite" do
      normal = {:normal, %{mean: 0.0, std: 1.0}}

      assert {:ok, :infinity} =
               BayesianGenetics.kl_divergence(normal, {:exponential, %{rate: 1.0}})

      assert {:ok, :infinity} =
               BayesianGenetics.kl_divergence(normal, {:uniform, %{min: -5.0, max: 5.0}})
    end

    test "a finite divergence without a closed form is an error, not an estimate" do
      assert {:error, {:unsupported_pair, :exponential, :normal}} =
               BayesianGenetics.kl_divergence(
                 {:exponential, %{rate: 1.0}},
                 {:normal, %{mean: 0.0, std: 1.0}}
               )

      truncated = {:truncated_normal, %{mean: 0.0, std: 1.0, bounds: {-1.0, 1.0}}}
      shifted = {:truncated_normal, %{mean: 0.5, std: 1.0, bounds: {-1.0, 1.0}}}

      assert {:error, {:unsupported_pair, :truncated_normal, :truncated_normal}} =
               BayesianGenetics.kl_divergence(truncated, shifted)

      assert {:error, {:unsupported_pair, :uniform, :normal}} =
               BayesianGenetics.kl_divergence(
                 {:uniform, %{min: -1.0, max: 1.0}},
                 {:normal, %{mean: 0.0, std: 1.0}}
               )
    end

    test "a distribution against itself is exactly zero, with or without a closed form" do
      # An identical pair of truncated normals returned {:unsupported_pair, ...}:
      # self-comparison is the one case that needs no formula.
      truncated = {:truncated_normal, %{mean: 0.0, std: 1.0, bounds: {-1.0, 1.0}}}

      assert {:ok, +0.0} = BayesianGenetics.kl_divergence(truncated, truncated)

      # Integer and float spellings of the same parameters are the same distribution.
      assert {:ok, +0.0} =
               BayesianGenetics.kl_divergence(
                 truncated,
                 {:truncated_normal, %{mean: 0, std: 1, bounds: {-1, 1}}}
               )

      # Families with a closed form still evaluate it for an identical pair.
      for dist <- [
            {:normal, %{mean: 1.5, std: 0.3}},
            {:gamma, %{shape: 2.5, scale: 0.7}},
            {:beta, %{alpha: 2.0, beta: 5.0}},
            {:uniform, %{min: -1.0, max: 3.0}}
          ] do
        assert {:ok, kl} = BayesianGenetics.kl_divergence(dist, dist)
        assert abs(kl) < 1.0e-12, "#{inspect(dist)}: #{kl}"
      end
    end

    test "an invalid distribution is rejected even when compared with itself" do
      bad = {:truncated_normal, %{mean: 0.0, std: 1.0, bounds: {1.0, -1.0}}}

      assert {:error, {:invalid_distribution, ^bad}} = BayesianGenetics.kl_divergence(bad, bad)
    end

    test "invalid parameters are rejected" do
      bad = {:normal, %{mean: 0.0, std: 0.0}}
      good = {:normal, %{mean: 0.0, std: 1.0}}

      assert {:error, {:invalid_distribution, ^bad}} = BayesianGenetics.kl_divergence(bad, good)
      assert {:error, {:invalid_distribution, ^bad}} = BayesianGenetics.kl_divergence(good, bad)
    end

    test "parameters too extreme for a float result are an error, not a raise" do
      # std 1.0e-200 squares to 0.0, and the closed form divides by it.
      wide = {:normal, %{mean: 0.0, std: 1.0}}
      narrow = {:normal, %{mean: 0.0, std: 1.0e-200}}

      assert {:error, {:not_representable, ^wide, ^narrow}} =
               BayesianGenetics.kl_divergence(wide, narrow)

      # 1 / rate overflows when an exponential is compared as a gamma.
      tiny_rate = {:exponential, %{rate: 1.0e-320}}
      gamma = {:gamma, %{shape: 2.0, scale: 1.0}}

      assert {:error, {:not_representable, ^tiny_rate, ^gamma}} =
               BayesianGenetics.kl_divergence(tiny_rate, gamma)
    end

    test "a missing or nil parameter is rejected rather than raising" do
      # `nil > 0` is true in Erlang term order, so a bare comparison let these through
      # to the arithmetic, which raised.
      good = {:normal, %{mean: 0.0, std: 1.0}}

      for bad <- [
            {:normal, %{mean: 0.0, std: nil}},
            {:normal, %{mean: nil, std: 1.0}},
            {:normal, %{std: 1.0}},
            {:gamma, %{shape: nil, scale: 1.0}},
            {:exponential, %{rate: :fast}}
          ] do
        assert {:error, {:invalid_distribution, ^bad}} =
                 BayesianGenetics.kl_divergence(bad, good)
      end
    end
  end
end
