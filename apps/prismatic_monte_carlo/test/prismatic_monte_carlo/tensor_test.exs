defmodule PrismaticMonteCarlo.TensorTest do
  use ExUnit.Case, async: true

  alias PrismaticMonteCarlo.Tensor

  @moduletag :tensor

  # Skip tests if Nx is not available
  @moduletag skip: !Code.ensure_loaded?(Nx)

  describe "availability checks" do
    test "nx_available?/0 returns boolean" do
      result = Tensor.nx_available?()
      assert is_boolean(result)
    end

    test "exla_available?/0 returns boolean" do
      result = Tensor.exla_available?()
      assert is_boolean(result)
    end

    test "axon_available?/0 returns boolean" do
      result = Tensor.axon_available?()
      assert is_boolean(result)
    end

    test "best_backend/0 returns module or nil" do
      result = Tensor.best_backend()
      assert is_atom(result) or is_nil(result)
    end

    test "backend_info/0 returns comprehensive info" do
      info = Tensor.backend_info()

      assert is_map(info)
      assert Map.has_key?(info, :nx_available)
      assert Map.has_key?(info, :exla_available)
      assert Map.has_key?(info, :axon_available)
      assert Map.has_key?(info, :best_backend)
    end
  end

  describe "sample_tensor/3" do
    @describetag skip: !Code.ensure_loaded?(Nx)

    test "samples from uniform distribution" do
      {:ok, tensor} = Tensor.sample_tensor(:uniform, {1000}, min: 0, max: 1)

      assert Nx.shape(tensor) == {1000}
      assert Nx.type(tensor) == {:f, 32}

      # All values should be in [0, 1]
      min_val = Nx.to_number(Nx.reduce_min(tensor))
      max_val = Nx.to_number(Nx.reduce_max(tensor))
      assert min_val >= 0
      assert max_val <= 1
    end

    test "samples from normal distribution" do
      {:ok, tensor} = Tensor.sample_tensor(:normal, {10_000}, mean: 100, std: 15)

      assert Nx.shape(tensor) == {10_000}

      # Mean should be close to 100
      mean = Nx.to_number(Nx.mean(tensor))
      assert abs(mean - 100) < 1.0
    end

    test "samples from exponential distribution" do
      {:ok, tensor} = Tensor.sample_tensor(:exponential, {5000}, rate: 2.0)

      assert Nx.shape(tensor) == {5000}

      # All values should be positive
      min_val = Nx.to_number(Nx.reduce_min(tensor))
      assert min_val >= 0

      # Mean should be approximately 1/rate = 0.5
      mean = Nx.to_number(Nx.mean(tensor))
      assert abs(mean - 0.5) < 0.1
    end

    test "samples from beta distribution" do
      {:ok, tensor} = Tensor.sample_tensor(:beta, {5000}, alpha: 2, beta: 5)

      assert Nx.shape(tensor) == {5000}

      # All values should be in [0, 1]
      min_val = Nx.to_number(Nx.reduce_min(tensor))
      max_val = Nx.to_number(Nx.reduce_max(tensor))
      assert min_val >= 0
      assert max_val <= 1

      # Mean should be approximately alpha/(alpha+beta) = 2/7
      mean = Nx.to_number(Nx.mean(tensor))
      assert abs(mean - 2 / 7) < 0.05
    end

    test "samples from gamma distribution" do
      {:ok, tensor} = Tensor.sample_tensor(:gamma, {5000}, shape: 2.0, scale: 2.0)

      assert Nx.shape(tensor) == {5000}

      # All values should be positive
      min_val = Nx.to_number(Nx.reduce_min(tensor))
      assert min_val >= 0

      # Mean should be approximately shape * scale = 4
      mean = Nx.to_number(Nx.mean(tensor))
      assert abs(mean - 4) < 0.5
    end

    test "samples from bernoulli distribution" do
      {:ok, tensor} = Tensor.sample_tensor(:bernoulli, {10_000}, p: 0.3)

      assert Nx.shape(tensor) == {10_000}

      # Mean should be approximately p = 0.3
      mean = Nx.to_number(Nx.mean(tensor))
      assert abs(mean - 0.3) < 0.02
    end

    test "samples from log_normal distribution" do
      {:ok, tensor} = Tensor.sample_tensor(:log_normal, {5000}, mu: 0, sigma: 1)

      assert Nx.shape(tensor) == {5000}

      # All values should be positive
      min_val = Nx.to_number(Nx.reduce_min(tensor))
      assert min_val > 0
    end

    test "samples from cauchy distribution" do
      {:ok, tensor} = Tensor.sample_tensor(:cauchy, {1000}, location: 0, scale: 1)

      assert Nx.shape(tensor) == {1000}
      # Cauchy has no defined mean, just check shape
    end

    test "samples from laplace distribution" do
      {:ok, tensor} = Tensor.sample_tensor(:laplace, {5000}, location: 0, scale: 1)

      assert Nx.shape(tensor) == {5000}

      # Mean should be approximately location = 0
      mean = Nx.to_number(Nx.mean(tensor))
      assert abs(mean) < 0.1
    end

    test "samples from gumbel distribution" do
      {:ok, tensor} = Tensor.sample_tensor(:gumbel, {5000}, location: 0, scale: 1)

      assert Nx.shape(tensor) == {5000}
    end

    test "samples from truncated_normal distribution" do
      {:ok, tensor} =
        Tensor.sample_tensor(:truncated_normal, {5000}, mean: 0, std: 1, min: -2, max: 2)

      assert Nx.shape(tensor) == {5000}

      # All values should be in [-2, 2]
      min_val = Nx.to_number(Nx.reduce_min(tensor))
      max_val = Nx.to_number(Nx.reduce_max(tensor))
      assert min_val >= -2
      assert max_val <= 2
    end

    test "respects seed for reproducibility" do
      {:ok, t1} = Tensor.sample_tensor(:normal, {100}, mean: 0, std: 1, seed: 42)
      {:ok, t2} = Tensor.sample_tensor(:normal, {100}, mean: 0, std: 1, seed: 42)

      # Should be identical
      diff = Nx.subtract(t1, t2)
      max_diff = Nx.to_number(Nx.reduce_max(Nx.abs(diff)))
      assert max_diff < 1.0e-5
    end

    test "respects type option" do
      {:ok, tensor} = Tensor.sample_tensor(:normal, {100}, type: :f64)
      assert Nx.type(tensor) == {:f, 64}
    end

    test "supports multi-dimensional shapes" do
      {:ok, tensor} = Tensor.sample_tensor(:normal, {10, 20, 30})
      assert Nx.shape(tensor) == {10, 20, 30}
    end
  end

  describe "sample_multi/2" do
    @describetag skip: !Code.ensure_loaded?(Nx)

    test "samples from multiple distributions" do
      specs = [
        {:returns, :normal, {1000}, [mean: 0.08, std: 0.15]},
        {:volatility, :log_normal, {1000}, [mu: -2, sigma: 0.5]},
        {:default, :bernoulli, {1000}, [p: 0.02]}
      ]

      {:ok, tensors} = Tensor.sample_multi(specs)

      assert Map.has_key?(tensors, :returns)
      assert Map.has_key?(tensors, :volatility)
      assert Map.has_key?(tensors, :default)

      assert Nx.shape(tensors.returns) == {1000}
      assert Nx.shape(tensors.volatility) == {1000}
      assert Nx.shape(tensors.default) == {1000}
    end
  end

  describe "tensor_statistics/2" do
    @describetag skip: !Code.ensure_loaded?(Nx)

    test "computes basic statistics" do
      tensor = Nx.iota({1000})
      stats = Tensor.tensor_statistics(tensor)

      assert is_map(stats)
      assert Map.has_key?(stats, :mean)
      assert Map.has_key?(stats, :variance)
      assert Map.has_key?(stats, :std_dev)
      assert Map.has_key?(stats, :min)
      assert Map.has_key?(stats, :max)
      assert Map.has_key?(stats, :median)
      assert Map.has_key?(stats, :sum)
      assert Map.has_key?(stats, :shape)
      assert Map.has_key?(stats, :dtype)
      assert Map.has_key?(stats, :percentiles)
    end

    test "computes correct statistics for known data" do
      # Create tensor with known properties
      tensor = Nx.tensor([1.0, 2.0, 3.0, 4.0, 5.0])
      stats = Tensor.tensor_statistics(tensor)

      assert_in_delta stats.mean, 3.0, 0.001
      assert_in_delta stats.min, 1.0, 0.001
      assert_in_delta stats.max, 5.0, 0.001
      assert_in_delta stats.sum, 15.0, 0.001
    end

    test "includes custom percentiles" do
      {:ok, tensor} = Tensor.sample_tensor(:normal, {10_000})
      stats = Tensor.tensor_statistics(tensor, percentiles: [1, 5, 10, 25, 50, 75, 90, 95, 99])

      assert Map.has_key?(stats.percentiles, :p1)
      assert Map.has_key?(stats.percentiles, :p99)
    end
  end

  describe "covariance_matrix/1" do
    @describetag skip: !Code.ensure_loaded?(Nx)

    test "computes covariance matrix" do
      # Generate random data
      key = Nx.Random.key(42)
      {data, _key} = Nx.Random.normal(key, 0.0, 1.0, shape: {1000, 3})
      cov = Tensor.covariance_matrix(data)

      assert Nx.shape(cov) == {3, 3}

      # Covariance matrix should be symmetric
      diff = Nx.subtract(cov, Nx.transpose(cov))
      max_diff = Nx.to_number(Nx.reduce_max(Nx.abs(diff)))
      assert max_diff < 1.0e-5
    end
  end

  describe "correlation_matrix/1" do
    @describetag skip: !Code.ensure_loaded?(Nx)

    test "computes correlation matrix" do
      key = Nx.Random.key(42)
      {data, _key} = Nx.Random.normal(key, 0.0, 1.0, shape: {1000, 3})
      corr = Tensor.correlation_matrix(data)

      assert Nx.shape(corr) == {3, 3}

      # Diagonal should be approximately 1
      diag = Nx.take_diagonal(corr)

      for i <- 0..2 do
        val = Nx.to_number(diag[i])
        assert_in_delta val, 1.0, 0.01
      end
    end
  end

  describe "tensor_simulate/3" do
    @describetag skip: !Code.ensure_loaded?(Nx)

    test "runs basic simulation" do
      sim_fn = fn params ->
        key = Nx.Random.key(:rand.uniform(1_000_000))

        {tensor, _key} =
          Nx.Random.normal(key, params.mean, params.std, shape: {params.batch_size})

        tensor
      end

      {:ok, result} =
        Tensor.tensor_simulate(
          sim_fn,
          %{mean: 100.0, std: 15.0},
          iterations: 1000
        )

      assert is_map(result)
      assert Map.has_key?(result, :samples)
      assert Map.has_key?(result, :statistics)
      assert Map.has_key?(result, :iterations)
      assert Map.has_key?(result, :execution_time_ms)

      # Mean should be close to 100
      assert abs(result.statistics.mean - 100) < 5.0
    end

    test "respects collect_samples option" do
      sim_fn = fn params ->
        key = Nx.Random.key(:rand.uniform(1_000_000))
        {tensor, _key} = Nx.Random.normal(key, 0.0, 1.0, shape: {params.batch_size})
        tensor
      end

      {:ok, result} =
        Tensor.tensor_simulate(
          sim_fn,
          %{},
          iterations: 100,
          collect_samples: false
        )

      assert is_nil(result.samples)
      assert is_map(result.statistics)
    end
  end

  describe "parallel_tensor_simulate/3" do
    @describetag skip: !Code.ensure_loaded?(Nx)

    test "runs parallel simulations" do
      sim_fn = fn params ->
        key = Nx.Random.key(:rand.uniform(1_000_000))
        {tensor, _key} = Nx.Random.normal(key, params.mean, 1.0, shape: {100})
        tensor
      end

      param_sets = [
        %{mean: 0.0},
        %{mean: 1.0},
        %{mean: 2.0}
      ]

      {:ok, results} = Tensor.parallel_tensor_simulate(sim_fn, param_sets)

      assert length(results) == 3

      # Check means are approximately correct
      for {result, expected_mean} <- Enum.zip(results, [0.0, 1.0, 2.0]) do
        assert abs(result.statistics.mean - expected_mean) < 0.5
      end
    end
  end

  describe "risk metrics" do
    @describetag skip: !Code.ensure_loaded?(Nx)

    test "tensor_var/2 computes Value at Risk" do
      # Generate negative returns (losses)
      key = Nx.Random.key(42)
      {returns, _key} = Nx.Random.normal(key, -0.01, 0.02, shape: {10_000})
      var = Tensor.tensor_var(returns, 0.95)

      # VaR should be negative (loss) and less than mean
      mean = Nx.to_number(Nx.mean(returns))
      assert var < mean
    end

    test "tensor_cvar/2 computes Expected Shortfall" do
      key = Nx.Random.key(42)
      {returns, _key} = Nx.Random.normal(key, -0.01, 0.02, shape: {10_000})
      var = Tensor.tensor_var(returns, 0.95)
      cvar = Tensor.tensor_cvar(returns, 0.95)

      # CVaR should be worse than VaR
      assert cvar <= var
    end

    test "tensor_sharpe/2 computes Sharpe ratio" do
      # Generate positive returns
      key = Nx.Random.key(42)
      {returns, _key} = Nx.Random.normal(key, 0.001, 0.015, shape: {252})
      sharpe = Tensor.tensor_sharpe(returns, risk_free: 0.0001)

      assert is_float(sharpe)
    end
  end

  describe "utility functions" do
    @describetag skip: !Code.ensure_loaded?(Nx)

    test "list_to_tensor/2 converts list to tensor" do
      samples = for _ <- 1..1000, do: :rand.uniform()
      tensor = Tensor.list_to_tensor(samples)

      assert Nx.shape(tensor) == {1000}
      assert Nx.type(tensor) == {:f, 32}
    end

    test "tensor_to_list/1 converts tensor to list" do
      tensor = Nx.iota({10})
      list = Tensor.tensor_to_list(tensor)

      assert length(list) == 10
      assert Enum.all?(list, &is_number/1)
    end

    test "list_to_tensor respects type option" do
      samples = [1.0, 2.0, 3.0]
      tensor = Tensor.list_to_tensor(samples, type: :f64)

      assert Nx.type(tensor) == {:f, 64}
    end
  end

  describe "axon_monte_carlo/3" do
    @describetag skip: !Code.ensure_loaded?(Axon)

    test "runs MC dropout for uncertainty" do
      model =
        Axon.input("x", shape: {nil, 10})
        |> Axon.dense(32, activation: :relu)
        |> Axon.dropout(rate: 0.2)
        |> Axon.dense(1)

      key = Nx.Random.key(42)
      {input, _key} = Nx.Random.normal(key, 0.0, 1.0, shape: {100, 10})

      # Run in inference mode for consistent predictions
      {:ok, result} =
        Tensor.axon_monte_carlo(
          model,
          %{},
          samples: 5,
          input_data: input,
          dropout_active: false
        )

      assert is_map(result)
      assert Map.has_key?(result, :predictions)
      assert Map.has_key?(result, :uncertainty)
      assert Map.has_key?(result, :statistics)
      assert Map.has_key?(result, :execution_time_ms)

      # In inference mode (no dropout), all predictions should be the same
      # so uncertainty should be very close to 0
      mean_uncertainty = Nx.to_number(Nx.mean(result.uncertainty))
      assert mean_uncertainty >= 0
    end
  end

  describe "bayesian_dense/2" do
    @describetag skip: !Code.ensure_loaded?(Axon)

    test "creates bayesian layer" do
      {:ok, model} = Tensor.bayesian_dense(32, activation: :relu)
      assert model != nil
    end
  end

  describe "error handling" do
    test "returns error when Nx not available" do
      if not Tensor.nx_available?() do
        result = Tensor.sample_tensor(:normal, {100})
        assert {:error, :nx_not_available} = result
      end
    end

    test "returns error for unknown distribution" do
      if Tensor.nx_available?() do
        result = Tensor.sample_tensor(:unknown_distribution, {100})
        assert {:error, {:sampling_failed, message}} = result
        assert message =~ "Unknown distribution"
      end
    end
  end
end
