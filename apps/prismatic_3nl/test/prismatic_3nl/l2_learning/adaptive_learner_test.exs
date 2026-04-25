defmodule Prismatic3NL.L2Learning.AdaptiveLearnerTest do
  use ExUnit.Case, async: true

  alias Prismatic3NL.L2Learning.AdaptiveLearner
  alias Prismatic3NL.L2Learning.Core.ModelRegistry
  alias Prismatic3NL.L2Learning.NeuralEngine

  setup do
    # Ensure the processes are running (may be started by Application supervisor)
    ensure_started(ModelRegistry)
    ensure_started(NeuralEngine)
    ensure_started(AdaptiveLearner)

    :ok
  end

  defp ensure_started(module) do
    case Process.whereis(module) do
      nil -> start_supervised!({module, []})
      _pid -> :ok
    end
  end

  describe "supervised_learning/4" do
    @tag timeout: 120_000
    test "trains classifier with labeled data" do
      # Create synthetic classification data
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {100, 10})

      # One-hot encoded labels for 3 classes: [1,0,0] for all samples
      labels =
        Nx.concatenate(
          [
            Nx.broadcast(1.0, {100, 1}),
            Nx.broadcast(0.0, {100, 2})
          ],
          axis: 1
        )

      {:ok, model_id} =
        AdaptiveLearner.supervised_learning(
          :classifier,
          data,
          labels,
          epochs: 2,
          architecture: :mlp,
          layers: [32]
        )

      assert is_binary(model_id)
    end

    @tag timeout: 120_000
    test "trains regressor with continuous labels" do
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {100, 5})
      labels = Nx.tensor(Enum.map(1..100, fn i -> [i / 100.0] end))

      {:ok, model_id} =
        AdaptiveLearner.supervised_learning(
          :regressor,
          data,
          labels,
          epochs: 2,
          layers: [16, 8]
        )

      assert is_binary(model_id)
    end
  end

  describe "unsupervised_learning/2" do
    @tag timeout: 120_000
    test "trains autoencoder" do
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {100, 20})

      {:ok, result} =
        AdaptiveLearner.unsupervised_learning(data,
          algorithm: :autoencoder,
          latent_dim: 8,
          epochs: 2
        )

      assert result.algorithm == :autoencoder
      assert result.latent_dim == 8
      assert Map.has_key?(result, :model_id)
    end

    test "performs PCA" do
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {50, 10})

      {:ok, result} =
        AdaptiveLearner.unsupervised_learning(data,
          algorithm: :pca,
          n_components: 3
        )

      assert result.algorithm == :pca
      assert result.n_components == 3
      assert Map.has_key?(result, :components)
      assert Map.has_key?(result, :explained_variance)
    end

    test "performs clustering" do
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {50, 5})

      {:ok, result} =
        AdaptiveLearner.unsupervised_learning(data,
          algorithm: :clustering,
          n_clusters: 3
        )

      assert result.algorithm == :clustering
      assert result.n_clusters == 3
      assert Map.has_key?(result, :centroids)
      assert Map.has_key?(result, :assignments)
    end
  end

  describe "reinforcement_learning/3" do
    test "returns policy result for PPO" do
      environment = %{type: :test_env}
      policy = %{type: :initial}

      {:ok, result} =
        AdaptiveLearner.reinforcement_learning(
          environment,
          policy,
          algorithm: :ppo,
          episodes: 10,
          gamma: 0.99
        )

      assert result.algorithm == :ppo
      assert result.episodes_trained == 10
    end

    test "supports DQN algorithm" do
      environment = %{type: :test_env}
      policy = %{type: :initial}

      {:ok, result} =
        AdaptiveLearner.reinforcement_learning(
          environment,
          policy,
          algorithm: :dqn,
          episodes: 5
        )

      assert result.algorithm == :dqn
    end
  end

  describe "learning_history/1" do
    @tag timeout: 60_000
    test "tracks learning history" do
      key = Nx.Random.key(42)
      {data, _} = Nx.Random.normal(key, shape: {50, 5})
      # One-hot encoded labels: [1,0] for all samples
      labels =
        Nx.concatenate(
          [
            Nx.broadcast(1.0, {50, 1}),
            Nx.broadcast(0.0, {50, 1})
          ],
          axis: 1
        )

      {:ok, model_id} =
        AdaptiveLearner.supervised_learning(
          :classifier,
          data,
          labels,
          epochs: 1
        )

      {:ok, history} = AdaptiveLearner.learning_history(model_id)

      assert is_list(history)
      assert history != []
      assert hd(history).type == :supervised
    end
  end

  describe "info/0" do
    test "returns learner info" do
      info = AdaptiveLearner.info()

      assert is_map(info)
      assert Map.has_key?(info, :active_learning_jobs)
      assert Map.has_key?(info, :history_entries)
      assert Map.has_key?(info, :config)
    end
  end
end
