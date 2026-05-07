defmodule PrismaticMonteCarlo.Distributions.GammaTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Distributions.Gamma

  doctest Gamma

  describe "new/2" do
    test "creates distribution with valid params" do
      dist = Gamma.new(2.0, 1.0)
      assert dist.shape == 2.0
      assert dist.scale == 1.0
    end

    test "converts integers to floats" do
      dist = Gamma.new(3, 2)
      assert dist.shape == 3.0
      assert dist.scale == 2.0
    end

    test "allows fractional shape" do
      dist = Gamma.new(0.5, 1.0)
      assert dist.shape == 0.5
    end

    test "raises on invalid shape (non-positive)" do
      assert_raise FunctionClauseError, fn -> Gamma.new(-1.0, 1.0) end
      assert_raise FunctionClauseError, fn -> Gamma.new(0, 1.0) end
    end

    test "raises on invalid scale (non-positive)" do
      assert_raise FunctionClauseError, fn -> Gamma.new(2.0, -1.0) end
      assert_raise FunctionClauseError, fn -> Gamma.new(2.0, 0) end
    end
  end

  describe "from_shape_rate/2" do
    test "creates distribution from shape and rate" do
      dist = Gamma.from_shape_rate(2.0, 0.5)
      assert dist.shape == 2.0
      assert dist.scale == 2.0
    end
  end

  describe "exponential/1" do
    test "creates exponential as special case" do
      dist = Gamma.exponential(2.0)
      assert dist.shape == 1.0
      assert dist.scale == 2.0
    end
  end

  describe "chi_squared/1" do
    test "creates chi-squared distribution" do
      dist = Gamma.chi_squared(4)
      assert dist.shape == 2.0
      assert dist.scale == 2.0
    end
  end

  describe "erlang/2" do
    test "creates Erlang distribution" do
      dist = Gamma.erlang(3, 1.0)
      assert dist.shape == 3.0
      assert dist.scale == 1.0
    end
  end

  describe "sample/1" do
    test "returns positive float" do
      dist = Gamma.new(2.0, 1.0)
      sample = Gamma.sample(dist)
      assert is_float(sample)
      assert sample > 0.0
    end

    test "samples have approximately correct mean" do
      dist = Gamma.new(2.0, 1.0)
      samples = Gamma.sample_n(dist, 10_000)
      mean = Enum.sum(samples) / length(samples)
      # Expected mean is shape * scale = 2.0
      assert_in_delta mean, 2.0, 0.2
    end
  end

  describe "sample_n/2" do
    test "returns correct number of samples" do
      dist = Gamma.new(2.0, 1.0)
      samples = Gamma.sample_n(dist, 100)
      assert length(samples) == 100
    end

    test "all samples are positive" do
      dist = Gamma.new(2.0, 1.0)
      samples = Gamma.sample_n(dist, 1000)
      assert Enum.all?(samples, &(&1 > 0.0))
    end
  end

  describe "pdf/2" do
    test "returns 0 at x=0 for shape > 1" do
      dist = Gamma.new(2.0, 1.0)
      assert Gamma.pdf(dist, 0.0) == 0.0
    end

    test "returns 0 for negative x" do
      dist = Gamma.new(2.0, 1.0)
      assert Gamma.pdf(dist, -1.0) == 0.0
    end

    test "returns approximately correct value at x=1" do
      dist = Gamma.new(2.0, 1.0)
      pdf = Gamma.pdf(dist, 1.0)
      assert_in_delta pdf, 0.3679, 0.001
    end
  end

  describe "cdf/2" do
    test "returns 0 at x=0" do
      dist = Gamma.new(2.0, 1.0)
      assert Gamma.cdf(dist, 0.0) == 0.0
    end

    test "returns 0 for negative x" do
      dist = Gamma.new(2.0, 1.0)
      assert Gamma.cdf(dist, -1.0) == 0.0
    end

    test "returns approximately correct value at x=1 for exponential" do
      dist = Gamma.new(1.0, 1.0)
      cdf = Gamma.cdf(dist, 1.0)
      assert_in_delta cdf, 0.6321, 0.001
    end
  end

  describe "quantile/2" do
    test "returns 0 at p=0" do
      dist = Gamma.new(2.0, 1.0)
      assert Gamma.quantile(dist, 0.0) == 0.0
    end

    test "returns infinity at p=1" do
      dist = Gamma.new(2.0, 1.0)
      assert Gamma.quantile(dist, 1.0) == :infinity
    end

    test "returns approximately correct median" do
      dist = Gamma.new(2.0, 1.0)
      q = Gamma.quantile(dist, 0.5)
      assert_in_delta q, 1.678, 0.01
    end
  end

  describe "mean/1" do
    test "returns shape * scale" do
      dist = Gamma.new(2.0, 3.0)
      assert Gamma.mean(dist) == 6.0
    end
  end

  describe "variance/1" do
    test "returns shape * scale^2" do
      dist = Gamma.new(2.0, 3.0)
      assert Gamma.variance(dist) == 18.0
    end
  end

  describe "validate/1" do
    test "returns :ok for valid distribution" do
      dist = Gamma.new(2.0, 1.0)
      assert Gamma.validate(dist) == :ok
    end

    test "returns error for non-positive shape" do
      dist = %Gamma{shape: -1.0, scale: 1.0}
      assert {:error, :shape_must_be_positive} = Gamma.validate(dist)
    end

    test "returns error for non-positive scale" do
      dist = %Gamma{shape: 2.0, scale: -1.0}
      assert {:error, :scale_must_be_positive} = Gamma.validate(dist)
    end
  end

  describe "additional statistics" do
    test "skewness is 2/sqrt(shape)" do
      dist = Gamma.new(4.0, 1.0)
      assert Gamma.skewness(dist) == 1.0
    end

    test "kurtosis is 6/shape" do
      dist = Gamma.new(2.0, 1.0)
      assert Gamma.kurtosis(dist) == 3.0
    end

    test "mode is (shape-1)*scale for shape >= 1" do
      dist = Gamma.new(2.0, 1.0)
      assert Gamma.mode(dist) == 1.0
    end

    test "mode is 0 for shape < 1" do
      dist = Gamma.new(0.5, 1.0)
      assert Gamma.mode(dist) == 0.0
    end

    test "entropy for exponential" do
      dist = Gamma.new(1.0, 1.0)
      entropy = Gamma.entropy(dist)
      assert_in_delta entropy, 1.0, 0.001
    end

    test "support is (0, infinity)" do
      dist = Gamma.new(2.0, 1.0)
      assert Gamma.support(dist) == {0.0, :infinity}
    end

    test "rate is 1/scale" do
      dist = Gamma.new(2.0, 2.0)
      assert Gamma.rate(dist) == 0.5
    end

    test "coefficient of variation" do
      dist = Gamma.new(4.0, 1.0)
      assert Gamma.cv(dist) == 0.5
    end
  end
end
