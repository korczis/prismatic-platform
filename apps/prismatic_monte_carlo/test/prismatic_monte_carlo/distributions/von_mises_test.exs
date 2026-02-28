defmodule PrismaticMonteCarlo.Distributions.VonMisesTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.VonMises

  doctest VonMises

  @two_pi 2 * :math.pi()

  describe "new/1" do
    test "creates distribution with valid params" do
      dist = VonMises.new(mu: 0.0, kappa: 1.0)
      assert dist.mu == 0.0
      assert dist.kappa == 1.0
    end

    test "creates distribution at pi" do
      dist = VonMises.new(mu: :math.pi(), kappa: 2.0)
      assert_in_delta dist.mu, :math.pi(), 0.001
      assert dist.kappa == 2.0
    end

    test "normalizes mu to [0, 2*pi)" do
      dist = VonMises.new(mu: 7.0, kappa: 2.0)
      assert dist.mu < @two_pi
      assert dist.mu >= 0
    end

    test "normalizes negative mu" do
      dist = VonMises.new(mu: -1.0, kappa: 1.0)
      assert dist.mu >= 0
      assert dist.mu < @two_pi
    end
  end

  describe "sample/1" do
    test "returns angle in [0, 2*pi)" do
      dist = VonMises.new(mu: 0.0, kappa: 1.0)
      sample = VonMises.sample(dist)
      assert sample >= 0 and sample < @two_pi
    end

    test "kappa=0 gives uniform distribution" do
      dist = VonMises.new(mu: 0.0, kappa: 0.0)
      sample = VonMises.sample(dist)
      assert is_float(sample)
      assert sample >= 0 and sample < @two_pi
    end

    test "high kappa concentrates samples around mu" do
      dist = VonMises.new(mu: :math.pi(), kappa: 10.0)
      samples = for _ <- 1..100, do: VonMises.sample(dist)
      mean_cos = Enum.sum(Enum.map(samples, &:math.cos/1)) / 100
      # For mu=pi, cos should be negative
      assert mean_cos < 0
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = VonMises.new(mu: 0.0, kappa: 1.0)
      samples = VonMises.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are in valid range" do
      dist = VonMises.new(mu: :math.pi() / 2, kappa: 2.0)
      samples = VonMises.sample_n(dist, 50)
      assert Enum.all?(samples, &(&1 >= 0 and &1 < @two_pi))
    end
  end

  describe "pdf/2" do
    test "returns uniform density for kappa=0" do
      dist = VonMises.new(mu: 0.0, kappa: 0.0)
      pdf = VonMises.pdf(dist, 0.0)
      expected = 1 / @two_pi
      assert_in_delta pdf, expected, 0.001
    end

    test "pdf is maximum at mu" do
      dist = VonMises.new(mu: 0.0, kappa: 1.0)
      pdf_at_mean = VonMises.pdf(dist, 0.0)
      pdf_opposite = VonMises.pdf(dist, :math.pi())
      assert pdf_at_mean > pdf_opposite
    end

    test "pdf is positive everywhere" do
      dist = VonMises.new(mu: :math.pi() / 2, kappa: 2.0)
      pdf = VonMises.pdf(dist, :math.pi() / 2)
      assert pdf > 0.5
    end
  end

  describe "cdf/2" do
    test "returns 0 at x=0" do
      dist = VonMises.new(mu: 0.0, kappa: 1.0)
      assert VonMises.cdf(dist, 0.0) == 0.0
    end

    test "returns approximately 0.5 at mu for uniform" do
      dist = VonMises.new(mu: 0.0, kappa: 0.0)
      cdf = VonMises.cdf(dist, :math.pi())
      assert_in_delta cdf, 0.5, 0.01
    end

    test "returns approximately 1 at 2*pi" do
      dist = VonMises.new(mu: :math.pi(), kappa: 2.0)
      cdf = VonMises.cdf(dist, @two_pi)
      assert_in_delta cdf, 1.0, 0.01
    end
  end

  describe "quantile/2" do
    test "returns 0 at p=0" do
      dist = VonMises.new(mu: 0.0, kappa: 1.0)
      q = VonMises.quantile(dist, 0.0)
      assert q == 0.0
    end

    test "returns approximately mu at p=0.5 for concentrated distribution" do
      dist = VonMises.new(mu: :math.pi(), kappa: 10.0)
      q = VonMises.quantile(dist, 0.5)
      assert_in_delta q, :math.pi(), 0.2
    end

    test "returns 2*pi at p=1" do
      dist = VonMises.new(mu: 0.0, kappa: 1.0)
      q = VonMises.quantile(dist, 1.0)
      assert_in_delta q, @two_pi, 0.01
    end
  end

  describe "mean/1" do
    test "returns mu" do
      dist = VonMises.new(mu: 1.5, kappa: 2.0)
      assert VonMises.mean(dist) == 1.5
    end

    test "returns pi for mu=pi" do
      dist = VonMises.new(mu: :math.pi(), kappa: 5.0)
      mean = VonMises.mean(dist)
      assert_in_delta mean, :math.pi(), 0.001
    end
  end

  describe "variance/1" do
    test "returns 1 for kappa=0 (uniform)" do
      dist = VonMises.new(mu: 0.0, kappa: 0.0)
      var = VonMises.variance(dist)
      assert_in_delta var, 1.0, 0.01
    end

    test "variance decreases with kappa" do
      dist_low = VonMises.new(mu: 0.0, kappa: 1.0)
      dist_high = VonMises.new(mu: 0.0, kappa: 10.0)
      var_low = VonMises.variance(dist_low)
      var_high = VonMises.variance(dist_high)
      assert var_low > var_high
    end

    test "high kappa gives low variance" do
      dist = VonMises.new(mu: 0.0, kappa: 10.0)
      var = VonMises.variance(dist)
      assert var < 0.1
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = VonMises.new(mu: 0.0, kappa: 1.0)
      assert VonMises.validate(dist) == :ok
    end

    test "returns error for negative kappa" do
      dist = %VonMises{mu: 0.0, kappa: -1.0}
      assert {:error, :kappa_must_be_non_negative} = VonMises.validate(dist)
    end

    test "allows kappa=0" do
      dist = VonMises.new(mu: 0.0, kappa: 0.0)
      assert VonMises.validate(dist) == :ok
    end
  end

  describe "additional statistics" do
    test "mean_resultant_length is 0 for kappa=0" do
      dist = VonMises.new(mu: 0.0, kappa: 0.0)
      r = VonMises.mean_resultant_length(dist)
      assert r < 0.01
    end

    test "mean_resultant_length approaches 1 for large kappa" do
      dist = VonMises.new(mu: 0.0, kappa: 10.0)
      r = VonMises.mean_resultant_length(dist)
      assert r > 0.9
    end

    test "mode equals mu" do
      dist = VonMises.new(mu: 1.5, kappa: 2.0)
      assert VonMises.mode(dist) == 1.5
    end

    test "entropy equals log(2*pi) for kappa=0" do
      dist = VonMises.new(mu: 0.0, kappa: 0.0)
      entropy = VonMises.entropy(dist)
      assert_in_delta entropy, :math.log(@two_pi), 0.001
    end

    test "entropy decreases with kappa" do
      dist_low = VonMises.new(mu: 0.0, kappa: 1.0)
      dist_high = VonMises.new(mu: 0.0, kappa: 5.0)
      assert VonMises.entropy(dist_low) > VonMises.entropy(dist_high)
    end

    test "support is [0, 2*pi)" do
      dist = VonMises.new(mu: 0.0, kappa: 1.0)
      assert VonMises.support(dist) == {0.0, @two_pi}
    end

    test "to_degrees converts correctly" do
      assert VonMises.to_degrees(:math.pi()) == 180.0
    end

    test "to_radians converts correctly" do
      assert VonMises.to_radians(180.0) == :math.pi()
    end
  end
end
