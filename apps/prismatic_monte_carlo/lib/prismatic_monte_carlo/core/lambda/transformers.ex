defmodule PrismaticMonteCarlo.Core.Lambda.Transformers do
  @moduledoc """
  Atomic data transformers for Monte Carlo simulations.

  Each function is single-purpose and composable, designed to be
  used in transformation pipelines. These are the building blocks
  for complex data transformations in statistical analysis.

  ## Categories

  - **Scaling Transformers**: Linear transformations (scale, shift, normalize)
  - **Mathematical Transformers**: Non-linear operations (log, exp, power)
  - **Statistical Transformers**: Distribution-aware transforms (winsorize, standardize)
  - **Bounding Transformers**: Constraints and limits (clamp, truncate)
  - **Discretization Transformers**: Continuous to discrete (bucket, round)

  ## Usage

      alias PrismaticMonteCarlo.Core.Lambda.Combinators, as: C
      alias PrismaticMonteCarlo.Core.Lambda.Transformers, as: T

      # Build a normalization pipeline
      normalize_pipeline = C.chain([
        T.shift(-mean),      # Center at 0
        T.scale(1/std_dev),  # Scale to unit variance
        T.clamp(-3, 3)       # Truncate outliers
      ])

      # Apply to samples
      normalized = Enum.map(samples, normalize_pipeline)
  """

  alias PrismaticMonteCarlo.Core.Lambda.Combinators

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Numeric transformer function"
  @type numeric_transformer :: (number() -> number())

  @typedoc "List transformer function"
  @type list_transformer :: ([number()] -> [number()])

  # ===========================================================================
  # Scaling Transformers
  # ===========================================================================

  @doc """
  Scale transformer: multiply by a constant factor.

  ## Examples

      iex> double = PrismaticMonteCarlo.Core.Lambda.Transformers.scale(2)
      iex> double.(5)
      10

      iex> halve = PrismaticMonteCarlo.Core.Lambda.Transformers.scale(0.5)
      iex> halve.(10)
      5.0
  """
  @spec scale(number()) :: numeric_transformer()
  def scale(factor), do: fn x -> x * factor end

  @doc """
  Shift transformer: add a constant offset.

  ## Examples

      iex> add_ten = PrismaticMonteCarlo.Core.Lambda.Transformers.shift(10)
      iex> add_ten.(5)
      15

      iex> subtract_mean = PrismaticMonteCarlo.Core.Lambda.Transformers.shift(-50)
      iex> subtract_mean.(75)
      25
  """
  @spec shift(number()) :: numeric_transformer()
  def shift(offset), do: fn x -> x + offset end

  @doc """
  Normalize transformer: standardize using mean and standard deviation.

  Transforms value to z-score: (x - mean) / std

  ## Examples

      iex> standardize = PrismaticMonteCarlo.Core.Lambda.Transformers.normalize(100, 15)
      iex> standardize.(115)
      1.0

      iex> standardize = PrismaticMonteCarlo.Core.Lambda.Transformers.normalize(0, 1)
      iex> standardize.(2)
      2.0
  """
  @spec normalize(number(), number()) :: numeric_transformer()
  def normalize(mean, std) when std != 0 do
    fn x -> (x - mean) / std end
  end

  def normalize(mean, _std) do
    fn x -> x - mean end
  end

  @doc """
  Denormalize transformer: reverse standardization.

  Transforms z-score back to original scale: x * std + mean

  ## Examples

      iex> unstandardize = PrismaticMonteCarlo.Core.Lambda.Transformers.denormalize(100, 15)
      iex> unstandardize.(1.0)
      115.0

      iex> unstandardize = PrismaticMonteCarlo.Core.Lambda.Transformers.denormalize(50, 10)
      iex> unstandardize.(0)
      50
  """
  @spec denormalize(number(), number()) :: numeric_transformer()
  def denormalize(mean, std), do: fn x -> x * std + mean end

  @doc """
  Min-max scaling to [0, 1] range.

  ## Examples

      iex> scale_01 = PrismaticMonteCarlo.Core.Lambda.Transformers.min_max_scale(0, 100)
      iex> scale_01.(50)
      0.5

      iex> scale_01 = PrismaticMonteCarlo.Core.Lambda.Transformers.min_max_scale(-10, 10)
      iex> scale_01.(0)
      0.5
  """
  @spec min_max_scale(number(), number()) :: numeric_transformer()
  def min_max_scale(min_val, max_val) when max_val > min_val do
    range = max_val - min_val
    fn x -> (x - min_val) / range end
  end

  @doc """
  Rescale from [0, 1] to custom range.

  ## Examples

      iex> to_range = PrismaticMonteCarlo.Core.Lambda.Transformers.rescale(0, 100)
      iex> to_range.(0.5)
      50.0

      iex> to_range = PrismaticMonteCarlo.Core.Lambda.Transformers.rescale(-1, 1)
      iex> to_range.(0.75)
      0.5
  """
  @spec rescale(number(), number()) :: numeric_transformer()
  def rescale(new_min, new_max) do
    range = new_max - new_min
    fn x -> x * range + new_min end
  end

  # ===========================================================================
  # Mathematical Transformers
  # ===========================================================================

  @doc """
  Natural logarithm transformer.

  ## Examples

      iex> log_fn = PrismaticMonteCarlo.Core.Lambda.Transformers.log_transform()
      iex> log_fn.(:math.exp(1)) |> Float.round(6)
      1.0
  """
  @spec log_transform() :: numeric_transformer()
  def log_transform, do: &:math.log/1

  @doc """
  Logarithm with custom base.

  ## Examples

      iex> log10 = PrismaticMonteCarlo.Core.Lambda.Transformers.log_base(10)
      iex> log10.(100) |> Float.round(6)
      2.0

      iex> log2 = PrismaticMonteCarlo.Core.Lambda.Transformers.log_base(2)
      iex> log2.(8) |> Float.round(6)
      3.0
  """
  @spec log_base(number()) :: numeric_transformer()
  def log_base(base) when base > 0 and base != 1 do
    log_base_val = :math.log(base)
    fn x -> :math.log(x) / log_base_val end
  end

  @doc """
  Safe logarithm that handles zero and negative values.

  Returns log(x + offset) for positive shift, or log(abs(x) + offset) if allow_negative.

  ## Options

  - `:offset` - Value to add before taking log (default: 1)
  - `:allow_negative` - Use abs(x) for negative values (default: false)

  ## Examples

      iex> safe_log = PrismaticMonteCarlo.Core.Lambda.Transformers.safe_log()
      iex> safe_log.(0) |> Float.round(6)
      0.0

      iex> safe_log = PrismaticMonteCarlo.Core.Lambda.Transformers.safe_log(offset: 0.001)
      iex> result = safe_log.(0)
      iex> result < 0
      true
  """
  @spec safe_log(keyword()) :: numeric_transformer()
  def safe_log(opts \\ []) do
    offset = Keyword.get(opts, :offset, 1)
    allow_negative = Keyword.get(opts, :allow_negative, false)

    fn x ->
      val = if allow_negative and x < 0, do: abs(x), else: x
      :math.log(val + offset)
    end
  end

  @doc """
  Exponential transformer.

  ## Examples

      iex> exp_fn = PrismaticMonteCarlo.Core.Lambda.Transformers.exp_transform()
      iex> exp_fn.(1) |> Float.round(6)
      2.718282
  """
  @spec exp_transform() :: numeric_transformer()
  def exp_transform, do: &:math.exp/1

  @doc """
  Power transformer: x^n

  ## Examples

      iex> square = PrismaticMonteCarlo.Core.Lambda.Transformers.power(2)
      iex> square.(5)
      25.0

      iex> cube = PrismaticMonteCarlo.Core.Lambda.Transformers.power(3)
      iex> cube.(2)
      8.0

      iex> sqrt = PrismaticMonteCarlo.Core.Lambda.Transformers.power(0.5)
      iex> sqrt.(9) |> Float.round(6)
      3.0
  """
  @spec power(number()) :: numeric_transformer()
  def power(n), do: fn x -> :math.pow(x, n) end

  @doc """
  Square root transformer.

  ## Examples

      iex> sqrt = PrismaticMonteCarlo.Core.Lambda.Transformers.sqrt_transform()
      iex> sqrt.(16) |> Float.round(6)
      4.0
  """
  @spec sqrt_transform() :: numeric_transformer()
  def sqrt_transform, do: &:math.sqrt/1

  @doc """
  Absolute value transformer.

  ## Examples

      iex> abs_fn = PrismaticMonteCarlo.Core.Lambda.Transformers.abs_transform()
      iex> abs_fn.(-5)
      5
      iex> abs_fn.(5)
      5
  """
  @spec abs_transform() :: numeric_transformer()
  def abs_transform, do: &abs/1

  @doc """
  Sign function transformer.

  Returns -1, 0, or 1 based on sign of input.

  ## Examples

      iex> sign = PrismaticMonteCarlo.Core.Lambda.Transformers.sign_transform()
      iex> sign.(42)
      1
      iex> sign.(-3.14)
      -1
      iex> sign.(0)
      0
  """
  @spec sign_transform() :: (number() -> -1 | 0 | 1)
  def sign_transform do
    fn
      x when x > 0 -> 1
      x when x < 0 -> -1
      _ -> 0
    end
  end

  @doc """
  Reciprocal transformer: 1/x

  ## Examples

      iex> reciprocal = PrismaticMonteCarlo.Core.Lambda.Transformers.reciprocal()
      iex> reciprocal.(5)
      0.2

      iex> reciprocal = PrismaticMonteCarlo.Core.Lambda.Transformers.reciprocal()
      iex> reciprocal.(0.25)
      4.0
  """
  @spec reciprocal() :: numeric_transformer()
  def reciprocal, do: fn x -> 1 / x end

  @doc """
  Safe reciprocal with epsilon for near-zero values.

  ## Examples

      iex> safe_recip = PrismaticMonteCarlo.Core.Lambda.Transformers.safe_reciprocal()
      iex> safe_recip.(0)  # Returns 1/epsilon instead of infinity
      1.0e10
  """
  @spec safe_reciprocal(float()) :: numeric_transformer()
  def safe_reciprocal(epsilon \\ 1.0e-10) do
    fn x ->
      if abs(x) < epsilon, do: 1 / epsilon, else: 1 / x
    end
  end

  # ===========================================================================
  # Trigonometric Transformers
  # ===========================================================================

  @doc """
  Sine transformer.

  ## Examples

      iex> sin_fn = PrismaticMonteCarlo.Core.Lambda.Transformers.sin_transform()
      iex> sin_fn.(:math.pi() / 2) |> Float.round(6)
      1.0
  """
  @spec sin_transform() :: numeric_transformer()
  def sin_transform, do: &:math.sin/1

  @doc """
  Cosine transformer.

  ## Examples

      iex> cos_fn = PrismaticMonteCarlo.Core.Lambda.Transformers.cos_transform()
      iex> cos_fn.(0) |> Float.round(6)
      1.0
  """
  @spec cos_transform() :: numeric_transformer()
  def cos_transform, do: &:math.cos/1

  @doc """
  Tangent transformer.

  ## Examples

      iex> tan_fn = PrismaticMonteCarlo.Core.Lambda.Transformers.tan_transform()
      iex> tan_fn.(:math.pi() / 4) |> Float.round(6)
      1.0
  """
  @spec tan_transform() :: numeric_transformer()
  def tan_transform, do: &:math.tan/1

  # ===========================================================================
  # Bounding Transformers
  # ===========================================================================

  @doc """
  Clamp transformer: constrain values to [min, max] range.

  ## Examples

      iex> clamp_fn = PrismaticMonteCarlo.Core.Lambda.Transformers.clamp(0, 100)
      iex> clamp_fn.(50)
      50
      iex> clamp_fn.(-10)
      0
      iex> clamp_fn.(150)
      100
  """
  @spec clamp(number(), number()) :: numeric_transformer()
  def clamp(min_val, max_val) when min_val <= max_val do
    fn x -> min(max(x, min_val), max_val) end
  end

  @doc """
  Floor clamp: ensure value is at least minimum.

  ## Examples

      iex> at_least_zero = PrismaticMonteCarlo.Core.Lambda.Transformers.floor_clamp(0)
      iex> at_least_zero.(-5)
      0
      iex> at_least_zero.(5)
      5
  """
  @spec floor_clamp(number()) :: numeric_transformer()
  def floor_clamp(min_val), do: fn x -> max(x, min_val) end

  @doc """
  Ceiling clamp: ensure value is at most maximum.

  ## Examples

      iex> at_most_100 = PrismaticMonteCarlo.Core.Lambda.Transformers.ceiling_clamp(100)
      iex> at_most_100.(150)
      100
      iex> at_most_100.(50)
      50
  """
  @spec ceiling_clamp(number()) :: numeric_transformer()
  def ceiling_clamp(max_val), do: fn x -> min(x, max_val) end

  @doc """
  Sigmoid transformer: maps any value to (0, 1).

  Uses the logistic function: 1 / (1 + exp(-x))

  ## Examples

      iex> sigmoid = PrismaticMonteCarlo.Core.Lambda.Transformers.sigmoid()
      iex> sigmoid.(0)
      0.5

      iex> sigmoid = PrismaticMonteCarlo.Core.Lambda.Transformers.sigmoid()
      iex> result = sigmoid.(1000)
      iex> result > 0.99
      true
  """
  @spec sigmoid() :: numeric_transformer()
  def sigmoid, do: fn x -> 1 / (1 + :math.exp(-x)) end

  @doc """
  Scaled sigmoid with custom bounds.

  Maps any value to (lower, upper) using scaled logistic function.

  ## Examples

      iex> bounded = PrismaticMonteCarlo.Core.Lambda.Transformers.scaled_sigmoid(-1, 1)
      iex> bounded.(0)
      0.0

      iex> bounded = PrismaticMonteCarlo.Core.Lambda.Transformers.scaled_sigmoid(0, 100)
      iex> bounded.(0)
      50.0
  """
  @spec scaled_sigmoid(number(), number()) :: numeric_transformer()
  def scaled_sigmoid(lower, upper) do
    range = upper - lower

    fn x ->
      s = 1 / (1 + :math.exp(-x))
      lower + s * range
    end
  end

  @doc """
  Hyperbolic tangent transformer: maps any value to (-1, 1).

  ## Examples

      iex> tanh_fn = PrismaticMonteCarlo.Core.Lambda.Transformers.tanh_transform()
      iex> tanh_fn.(0)
      0.0

      iex> tanh_fn = PrismaticMonteCarlo.Core.Lambda.Transformers.tanh_transform()
      iex> result = tanh_fn.(10)
      iex> result > 0.99
      true
  """
  @spec tanh_transform() :: numeric_transformer()
  def tanh_transform, do: &:math.tanh/1

  @doc """
  Softplus transformer: smooth approximation of ReLU.

  softplus(x) = log(1 + exp(x))

  ## Examples

      iex> softplus = PrismaticMonteCarlo.Core.Lambda.Transformers.softplus()
      iex> softplus.(0) |> Float.round(6)
      0.693147

      iex> softplus = PrismaticMonteCarlo.Core.Lambda.Transformers.softplus()
      iex> result = softplus.(-10)
      iex> result > 0
      true
  """
  @spec softplus() :: numeric_transformer()
  def softplus do
    fn x ->
      if x > 20, do: x, else: :math.log(1 + :math.exp(x))
    end
  end

  @doc """
  ReLU (Rectified Linear Unit): max(0, x)

  ## Examples

      iex> relu = PrismaticMonteCarlo.Core.Lambda.Transformers.relu()
      iex> relu.(5)
      5
      iex> relu.(-5)
      0
  """
  @spec relu() :: numeric_transformer()
  def relu, do: fn x -> max(0, x) end

  @doc """
  Leaky ReLU with configurable slope for negative values.

  ## Examples

      iex> leaky = PrismaticMonteCarlo.Core.Lambda.Transformers.leaky_relu(0.1)
      iex> leaky.(5)
      5
      iex> leaky.(-5)
      -0.5
  """
  @spec leaky_relu(float()) :: numeric_transformer()
  def leaky_relu(alpha \\ 0.01) do
    fn x -> if x >= 0, do: x, else: alpha * x end
  end

  # ===========================================================================
  # Statistical Transformers (List-based)
  # ===========================================================================

  @doc """
  Winsorize transformer: cap extreme values at specified percentiles.

  Reduces the effect of outliers by replacing values beyond
  the specified percentiles with the percentile values.

  ## Examples

      iex> winsorize_fn = PrismaticMonteCarlo.Core.Lambda.Transformers.winsorize(0.05, 0.05)
      iex> samples = [1, 2, 3, 100, 4, 5, -50, 6, 7, 8]
      iex> result = winsorize_fn.(samples)
      iex> Enum.max(result) < 100
      true
  """
  @spec winsorize(float(), float()) :: list_transformer()
  def winsorize(lower_pct, upper_pct) when lower_pct >= 0 and upper_pct >= 0 do
    fn samples ->
      sorted = Enum.sort(samples)
      n = length(sorted)

      if n == 0 do
        []
      else
        lower_idx = round(n * lower_pct) |> max(0) |> min(n - 1)
        upper_idx = round(n * (1 - upper_pct)) |> max(0) |> min(n - 1)
        lower_val = Enum.at(sorted, lower_idx)
        upper_val = Enum.at(sorted, upper_idx)
        Enum.map(samples, &clamp(lower_val, upper_val).(&1))
      end
    end
  end

  @doc """
  Standardize transformer: convert samples to z-scores.

  Computes mean and std dev from the samples themselves.

  ## Examples

      iex> standardize = PrismaticMonteCarlo.Core.Lambda.Transformers.standardize()
      iex> samples = [10, 20, 30, 40, 50]
      iex> result = standardize.(samples)
      iex> mean = Enum.sum(result) / length(result)
      iex> abs(mean) < 0.0001
      true
  """
  @spec standardize() :: list_transformer()
  def standardize do
    fn samples ->
      n = length(samples)

      if n == 0 do
        []
      else
        mean = Enum.sum(samples) / n

        variance =
          if n > 1 do
            Enum.reduce(samples, 0, fn x, acc -> acc + (x - mean) * (x - mean) end) / (n - 1)
          else
            1.0
          end

        std = :math.sqrt(variance)
        std = if std == 0, do: 1.0, else: std

        Enum.map(samples, fn x -> (x - mean) / std end)
      end
    end
  end

  @doc """
  Rank transformer: convert values to their ranks.

  ## Options

  - `:method` - Ranking method: :ordinal, :average, :min, :max (default: :ordinal)

  ## Examples

      iex> rank = PrismaticMonteCarlo.Core.Lambda.Transformers.rank()
      iex> rank.([30, 10, 20])
      [3, 1, 2]
  """
  @spec rank(keyword()) :: ([number()] -> [integer()])
  def rank(opts \\ []) do
    method = Keyword.get(opts, :method, :ordinal)

    fn samples ->
      sorted_with_idx =
        samples
        |> Enum.with_index()
        |> Enum.sort_by(&elem(&1, 0))

      case method do
        :ordinal ->
          ranks =
            sorted_with_idx
            |> Enum.with_index(1)
            |> Enum.map(fn {{_val, orig_idx}, rank} -> {orig_idx, rank} end)
            |> Enum.sort_by(&elem(&1, 0))
            |> Enum.map(&elem(&1, 1))

          ranks

        _ ->
          # For simplicity, default to ordinal for other methods
          rank(method: :ordinal).(samples)
      end
    end
  end

  @doc """
  Percentile rank transformer: convert values to percentile ranks.

  ## Examples

      iex> pct_rank = PrismaticMonteCarlo.Core.Lambda.Transformers.percentile_rank()
      iex> result = pct_rank.([10, 20, 30, 40, 50])
      iex> List.last(result)
      100.0
  """
  @spec percentile_rank() :: ([number()] -> [float()])
  def percentile_rank do
    fn samples ->
      n = length(samples)

      if n == 0 do
        []
      else
        ranks = rank().(samples)
        Enum.map(ranks, fn r -> r / n * 100 end)
      end
    end
  end

  # ===========================================================================
  # Discretization Transformers
  # ===========================================================================

  @doc """
  Bucket transformer: discretize continuous values into bins.

  ## Examples

      iex> bucket = PrismaticMonteCarlo.Core.Lambda.Transformers.bucket(0, 100, 10)
      iex> bucket.(45)
      4
      iex> bucket.(5)
      0
      iex> bucket.(95)
      9
  """
  @spec bucket(number(), number(), pos_integer()) :: (number() -> non_neg_integer())
  def bucket(min_val, max_val, num_buckets) when num_buckets > 0 do
    bucket_width = (max_val - min_val) / num_buckets

    fn x ->
      bucket_idx = trunc((x - min_val) / bucket_width)
      bucket_idx |> max(0) |> min(num_buckets - 1)
    end
  end

  @doc """
  Round transformer: round to specified decimal places.

  ## Examples

      iex> round_2 = PrismaticMonteCarlo.Core.Lambda.Transformers.round_to(2)
      iex> round_2.(3.14159)
      3.14

      iex> round_0 = PrismaticMonteCarlo.Core.Lambda.Transformers.round_to(0)
      iex> round_0.(3.7)
      4.0
  """
  @spec round_to(non_neg_integer()) :: numeric_transformer()
  def round_to(decimal_places) do
    fn x -> Float.round(x * 1.0, decimal_places) end
  end

  @doc """
  Floor transformer: round down to integer.

  ## Examples

      iex> floor_fn = PrismaticMonteCarlo.Core.Lambda.Transformers.floor_transform()
      iex> floor_fn.(3.9)
      3
  """
  @spec floor_transform() :: (number() -> integer())
  def floor_transform, do: &floor/1

  @doc """
  Ceiling transformer: round up to integer.

  ## Examples

      iex> ceil_fn = PrismaticMonteCarlo.Core.Lambda.Transformers.ceil_transform()
      iex> ceil_fn.(3.1)
      4
  """
  @spec ceil_transform() :: (number() -> integer())
  def ceil_transform, do: &ceil/1

  @doc """
  Quantile transformer: map values to quantile buckets.

  ## Examples

      iex> quartile = PrismaticMonteCarlo.Core.Lambda.Transformers.quantile_bucket(4)
      iex> samples = Enum.to_list(1..100)
      iex> result = quartile.(samples)
      iex> Enum.count(result, &(&1 == 0))  # First quartile
      25
  """
  @spec quantile_bucket(pos_integer()) :: ([number()] -> [non_neg_integer()])
  def quantile_bucket(num_quantiles) when num_quantiles > 0 do
    fn samples ->
      sorted = Enum.sort(samples)
      n = length(sorted)

      if n == 0 do
        []
      else
        thresholds =
          for i <- 1..(num_quantiles - 1) do
            idx = round(i / num_quantiles * n) - 1
            Enum.at(sorted, max(0, idx))
          end

        Enum.map(samples, fn x ->
          Enum.count(thresholds, fn t -> x > t end)
        end)
      end
    end
  end

  # ===========================================================================
  # Box-Cox and Power Transformers
  # ===========================================================================

  @doc """
  Box-Cox transformer for normalizing skewed data.

  Requires positive values. Lambda = 0 gives log transform.

  ## Examples

      iex> boxcox = PrismaticMonteCarlo.Core.Lambda.Transformers.box_cox(0.5)
      iex> boxcox.(4)  # (4^0.5 - 1) / 0.5 = (2 - 1) / 0.5 = 2
      2.0

      iex> boxcox_log = PrismaticMonteCarlo.Core.Lambda.Transformers.box_cox(0)
      iex> boxcox_log.(:math.exp(1)) |> Float.round(6)
      1.0
  """
  @spec box_cox(number()) :: numeric_transformer()
  def box_cox(lambda) do
    fn x ->
      if abs(lambda) < 1.0e-10 do
        :math.log(x)
      else
        (:math.pow(x, lambda) - 1) / lambda
      end
    end
  end

  @doc """
  Yeo-Johnson transformer: like Box-Cox but handles negative values.

  ## Examples

      iex> yj = PrismaticMonteCarlo.Core.Lambda.Transformers.yeo_johnson(0.5)
      iex> result = yj.(4)
      iex> is_float(result)
      true
  """
  @spec yeo_johnson(number()) :: numeric_transformer()
  def yeo_johnson(lambda) do
    fn x ->
      cond do
        x >= 0 and abs(lambda) >= 1.0e-10 ->
          (:math.pow(x + 1, lambda) - 1) / lambda

        x >= 0 ->
          :math.log(x + 1)

        lambda != 2 ->
          -(:math.pow(-x + 1, 2 - lambda) - 1) / (2 - lambda)

        true ->
          -:math.log(-x + 1)
      end
    end
  end

  # ===========================================================================
  # Composite Transformer Builders
  # ===========================================================================

  @doc """
  Create a linear transformer: y = slope * x + intercept

  ## Examples

      iex> linear = PrismaticMonteCarlo.Core.Lambda.Transformers.linear(2, 10)
      iex> linear.(5)
      20
  """
  @spec linear(number(), number()) :: numeric_transformer()
  def linear(slope, intercept) do
    Combinators.chain([scale(slope), shift(intercept)])
  end

  @doc """
  Create an affine transformer with clamping: clamp(slope * x + intercept, min, max)

  ## Examples

      iex> bounded_linear = PrismaticMonteCarlo.Core.Lambda.Transformers.bounded_linear(2, 0, 0, 100)
      iex> bounded_linear.(60)
      100
  """
  @spec bounded_linear(number(), number(), number(), number()) :: numeric_transformer()
  def bounded_linear(slope, intercept, min_val, max_val) do
    Combinators.chain([
      scale(slope),
      shift(intercept),
      clamp(min_val, max_val)
    ])
  end

  @doc """
  Create a polynomial transformer: a_n*x^n + a_{n-1}*x^{n-1} + ... + a_1*x + a_0

  Coefficients are given in ascending order of power: [a_0, a_1, a_2, ...]

  ## Examples

      iex> quadratic = PrismaticMonteCarlo.Core.Lambda.Transformers.polynomial([1, 0, 1])  # 1 + x^2
      iex> quadratic.(3)
      10.0
  """
  @spec polynomial([number()]) :: numeric_transformer()
  def polynomial(coefficients) do
    fn x ->
      coefficients
      |> Enum.with_index()
      |> Enum.reduce(0.0, fn {coef, power}, acc ->
        acc + coef * :math.pow(x, power)
      end)
    end
  end
end
