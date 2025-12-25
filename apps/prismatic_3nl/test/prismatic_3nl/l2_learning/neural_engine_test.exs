defmodule Prismatic3NL.L2Learning.NeuralEngineTest do
  use ExUnit.Case, async: false

  alias Prismatic3NL.L2Learning.NeuralEngine
  alias Prismatic3NL.L2Learning.Core.ModelRegistry

  setup do
    # Ensure the processes are running (may be started by Application supervisor)
    ensure_started(ModelRegistry)
    ensure_started(NeuralEngine)

    :ok
  end

  defp ensure_started(module) do
    case Process.whereis(module) do
      nil -> start_supervised!({module, []})
      _pid -> :ok
    end
  end

  describe "build/2" do
    test "builds MLP classifier model" do
      {:ok, model} = NeuralEngine.build(:classifier,
        architecture: :mlp,
        input_shape: {nil, 784},
        output_size: 10,
        layers: [128, 64]
      )

      assert model != nil
      assert is_struct(model, Axon)
    end

    test "builds model with custom dropout" do
      {:ok, model} = NeuralEngine.build(:classifier,
        architecture: :mlp,
        input_shape: {nil, 100},
        output_size: 5,
        dropout: 0.5
      )

      assert model != nil
    end

    test "builds regressor model" do
      {:ok, model} = NeuralEngine.build(:regressor,
        architecture: :mlp,
        input_shape: {nil, 50},
        output_size: 1,
        layers: [32, 16]
      )

      assert model != nil
    end
  end

  describe "train/4" do
    @tag timeout: 60_000
    test "trains model on synthetic data" do
      # Create synthetic data
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {100, 10})
      # Create one-hot labels: [1,0,0,0,0] for all samples (class 0)
      labels = Nx.concatenate([
        Nx.broadcast(1.0, {100, 1}),
        Nx.broadcast(0.0, {100, 4})
      ], axis: 1)

      {:ok, model} = NeuralEngine.build(:classifier,
        input_shape: {nil, 10},
        output_size: 5,
        layers: [32]
      )

      {:ok, model_id} = NeuralEngine.train(model, data, labels,
        epochs: 2,
        batch_size: 32
      )

      assert is_binary(model_id)
      assert String.starts_with?(model_id, "custom_")
    end
  end

  describe "predict/2" do
    @tag timeout: 60_000
    test "makes predictions on trained model" do
      # Setup
      key = Nx.Random.key(42)
      {data, key} = Nx.Random.normal(key, shape: {50, 10})
      {test_data, _} = Nx.Random.normal(key, shape: {5, 10})
      # Create one-hot labels: [1,0,0] for all samples (class 0)
      labels = Nx.concatenate([
        Nx.broadcast(1.0, {50, 1}),
        Nx.broadcast(0.0, {50, 2})
      ], axis: 1)

      {:ok, model} = NeuralEngine.build(:classifier,
        input_shape: {nil, 10},
        output_size: 3,
        layers: [16]
      )

      {:ok, model_id} = NeuralEngine.train(model, data, labels, epochs: 1)

      # Test prediction
      {:ok, prediction} = NeuralEngine.predict(model_id, test_data)

      assert is_map(prediction)
      assert Map.has_key?(prediction, :output)
      assert Map.has_key?(prediction, :latency_ms)
      assert prediction.latency_ms >= 0
    end
  end

  describe "model versioning" do
    test "retrieves model version" do
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {20, 5})
      # Create one-hot labels: [1,0] for all samples (class 0)
      labels = Nx.concatenate([
        Nx.broadcast(1.0, {20, 1}),
        Nx.broadcast(0.0, {20, 1})
      ], axis: 1)

      {:ok, model} = NeuralEngine.build(:classifier,
        input_shape: {nil, 5},
        output_size: 2,
        layers: [8]
      )

      {:ok, model_id} = NeuralEngine.train(model, data, labels, epochs: 1)

      {:ok, version} = NeuralEngine.model_version(model_id)

      assert is_binary(version)
      assert String.starts_with?(version, "v1.")
    end
  end

  describe "backend_info/0" do
    test "returns backend information" do
      info = NeuralEngine.backend_info()

      assert is_map(info)
      assert Map.has_key?(info, :default_backend)
      assert Map.has_key?(info, :exla_available)
      assert Map.has_key?(info, :gpu_available)
    end
  end

  describe "gpu_available?/0" do
    test "returns boolean" do
      result = NeuralEngine.gpu_available?()
      assert is_boolean(result)
    end
  end

  describe "training with validation" do
    @tag timeout: 120_000
    test "trains model with validation data split" do
      # Create synthetic data large enough for train/val split
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {200, 10})
      # Create one-hot labels: [1,0,0,0,0] for all samples (class 0)
      labels = Nx.concatenate([
        Nx.broadcast(1.0, {200, 1}),
        Nx.broadcast(0.0, {200, 4})
      ], axis: 1)

      {:ok, model} = NeuralEngine.build(:classifier,
        input_shape: {nil, 10},
        output_size: 5,
        layers: [32]
      )

      # Train with validation split
      {:ok, model_id} = NeuralEngine.train(model, data, labels,
        epochs: 2,
        batch_size: 32,
        validation_split: 0.2  # Use 20% for validation
      )

      assert is_binary(model_id)
      assert String.starts_with?(model_id, "custom_")
    end

    @tag timeout: 120_000
    test "training works without validation data" do
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {50, 10})
      labels = Nx.concatenate([
        Nx.broadcast(1.0, {50, 1}),
        Nx.broadcast(0.0, {50, 2})
      ], axis: 1)

      {:ok, model} = NeuralEngine.build(:classifier,
        input_shape: {nil, 10},
        output_size: 3,
        layers: [16]
      )

      # Train without validation split (should use all data for training)
      {:ok, model_id} = NeuralEngine.train(model, data, labels,
        epochs: 1,
        batch_size: 16,
        validation_split: 0.0
      )

      assert is_binary(model_id)
    end

    @tag timeout: 120_000
    test "training handles small validation split" do
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {100, 8})
      labels = Nx.concatenate([
        Nx.broadcast(1.0, {100, 1}),
        Nx.broadcast(0.0, {100, 3})
      ], axis: 1)

      {:ok, model} = NeuralEngine.build(:classifier,
        input_shape: {nil, 8},
        output_size: 4,
        layers: [16, 8]
      )

      # Small validation split
      {:ok, model_id} = NeuralEngine.train(model, data, labels,
        epochs: 2,
        batch_size: 16,
        validation_split: 0.1  # Only 10% for validation
      )

      assert is_binary(model_id)
    end
  end

  describe "early stopping" do
    @tag timeout: 120_000
    test "training with early stopping enabled" do
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {100, 10})
      labels = Nx.concatenate([
        Nx.broadcast(1.0, {100, 1}),
        Nx.broadcast(0.0, {100, 4})
      ], axis: 1)

      {:ok, model} = NeuralEngine.build(:classifier,
        input_shape: {nil, 10},
        output_size: 5,
        layers: [32]
      )

      # Train with early stopping
      {:ok, model_id} = NeuralEngine.train(model, data, labels,
        epochs: 10,  # More epochs, but should stop early
        batch_size: 32,
        early_stopping: true,
        patience: 2
      )

      assert is_binary(model_id)
    end

    @tag timeout: 60_000
    test "training works with early stopping disabled" do
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {50, 5})
      labels = Nx.concatenate([
        Nx.broadcast(1.0, {50, 1}),
        Nx.broadcast(0.0, {50, 1})
      ], axis: 1)

      {:ok, model} = NeuralEngine.build(:classifier,
        input_shape: {nil, 5},
        output_size: 2,
        layers: [8]
      )

      # Train without early stopping
      {:ok, model_id} = NeuralEngine.train(model, data, labels,
        epochs: 2,
        batch_size: 16,
        early_stopping: false
      )

      assert is_binary(model_id)
    end
  end

  describe "optimizer options" do
    @tag timeout: 60_000
    test "trains with adam optimizer" do
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {50, 5})
      labels = Nx.concatenate([
        Nx.broadcast(1.0, {50, 1}),
        Nx.broadcast(0.0, {50, 1})
      ], axis: 1)

      {:ok, model} = NeuralEngine.build(:classifier,
        input_shape: {nil, 5},
        output_size: 2,
        layers: [8]
      )

      {:ok, model_id} = NeuralEngine.train(model, data, labels,
        epochs: 1,
        optimizer: :adam,
        learning_rate: 0.001
      )

      assert is_binary(model_id)
    end

    @tag timeout: 60_000
    test "trains with sgd optimizer" do
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {50, 5})
      labels = Nx.concatenate([
        Nx.broadcast(1.0, {50, 1}),
        Nx.broadcast(0.0, {50, 1})
      ], axis: 1)

      {:ok, model} = NeuralEngine.build(:classifier,
        input_shape: {nil, 5},
        output_size: 2,
        layers: [8]
      )

      {:ok, model_id} = NeuralEngine.train(model, data, labels,
        epochs: 1,
        optimizer: :sgd,
        learning_rate: 0.01
      )

      assert is_binary(model_id)
    end
  end
end
