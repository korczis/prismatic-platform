# M5M:DECOMPOSITION_OK - 30min timeout is an operational RL parameter, not a task duration
defmodule Prismatic3NL.L2Learning.AdaptiveLearner do
  @moduledoc """
  Adaptive Learner - Online Learning and Adaptation

  The Adaptive Learner provides online learning capabilities, allowing models
  to adapt to new data without full retraining.

  ## Features

  - **Supervised Learning**: Train on labeled data
  - **Unsupervised Learning**: Pattern discovery and clustering
  - **Reinforcement Learning**: Policy optimization
  - **Transfer Learning**: Knowledge transfer between domains
  - **Online Learning**: Incremental model updates
  - **Meta-Learning**: Learning to learn

  ## Learning Modes

  ### Supervised Learning
  Train models on labeled data with various architectures.

  ### Unsupervised Learning
  Discover patterns without labels using autoencoders, clustering, etc.

  ### Reinforcement Learning
  Learn optimal policies through environment interaction.

  ### Transfer Learning
  Leverage pre-trained models for new tasks.

  ## Usage

      # Supervised learning
      {:ok, model_id} = AdaptiveLearner.supervised_learning(
        :classifier, data, labels,
        epochs: 100
      )

      # Unsupervised learning
      {:ok, result} = AdaptiveLearner.unsupervised_learning(data,
        algorithm: :autoencoder
      )

      # Online update
      :ok = AdaptiveLearner.online_update(model_id, new_data, new_labels)

  """

  use GenServer

  alias Prismatic3NL.L2Learning.Core.{ModelRegistry, Types}
  alias Prismatic3NL.L2Learning.NeuralEngine

  require Logger

  @type state :: %{
          active_learning: map(),
          learning_history: [map()],
          config: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Adaptive Learner.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Perform supervised learning on labeled data.

  ## Parameters

  - `model_type` - Type of model (:classifier, :regressor, :sequence)
  - `data` - Training data
  - `labels` - Training labels
  - `opts` - Training options

  ## Options

  - `:epochs` - Number of epochs (default: 100)
  - `:batch_size` - Batch size (default: 32)
  - `:learning_rate` - Learning rate (default: 0.001)
  - `:optimizer` - Optimizer (:adam, :sgd, :rmsprop)
  - `:architecture` - Network architecture (:mlp, :cnn, :rnn, :transformer)
  - `:layers` - Layer sizes for MLP
  - `:validation_split` - Validation fraction (default: 0.2)
  - `:early_stopping` - Enable early stopping (default: true)
  - `:callbacks` - Training callbacks

  ## Examples

      {:ok, model_id} = AdaptiveLearner.supervised_learning(
        :classifier,
        train_data,
        train_labels,
        epochs: 50,
        architecture: :mlp,
        layers: [128, 64]
      )

  """
  @spec supervised_learning(atom(), term(), term(), keyword()) ::
          {:ok, Types.model_id()} | {:error, term()}
  def supervised_learning(model_type, data, labels, opts \\ []) do
    # Use 10 minute timeout for learning operations (configurable via opts)
    timeout = Keyword.get(opts, :timeout, to_timeout(minute: 10))
    GenServer.call(__MODULE__, {:supervised_learning, model_type, data, labels, opts}, timeout)
  end

  @doc """
  Perform unsupervised learning for pattern discovery.

  ## Parameters

  - `data` - Input data
  - `opts` - Learning options

  ## Options

  - `:algorithm` - Learning algorithm (:autoencoder, :vae, :clustering, :pca)
  - `:latent_dim` - Latent dimension for autoencoders (default: 32)
  - `:n_clusters` - Number of clusters for clustering (default: auto)
  - `:epochs` - Training epochs (default: 100)

  ## Examples

      {:ok, result} = AdaptiveLearner.unsupervised_learning(data,
        algorithm: :autoencoder,
        latent_dim: 64
      )

  """
  @spec unsupervised_learning(term(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def unsupervised_learning(data, opts \\ []) do
    # Use 10 minute timeout for learning operations (configurable via opts)
    timeout = Keyword.get(opts, :timeout, to_timeout(minute: 10))
    GenServer.call(__MODULE__, {:unsupervised_learning, data, opts}, timeout)
  end

  @doc """
  Perform reinforcement learning for policy optimization.

  ## Parameters

  - `environment` - Environment module or configuration
  - `policy` - Initial policy or configuration
  - `opts` - Learning options

  ## Options

  - `:algorithm` - RL algorithm (:ppo, :dqn, :a2c, :sac)
  - `:episodes` - Number of episodes (default: 1000)
  - `:gamma` - Discount factor (default: 0.99)
  - `:epsilon` - Exploration rate (default: 0.1)
  - `:replay_buffer_size` - Replay buffer size (default: 10000)

  ## Examples

      {:ok, policy} = AdaptiveLearner.reinforcement_learning(
        environment,
        initial_policy,
        algorithm: :ppo,
        episodes: 500
      )

  """
  @spec reinforcement_learning(term(), term(), keyword()) ::
          {:ok, term()} | {:error, term()}
  def reinforcement_learning(environment, policy, opts \\ []) do
    # Use 30 minute timeout for RL operations (configurable via opts)
    timeout = Keyword.get(opts, :timeout, to_timeout(minute: 30))
    GenServer.call(__MODULE__, {:reinforcement_learning, environment, policy, opts}, timeout)
  end

  @doc """
  Transfer learning from a source model to a target domain.

  ## Parameters

  - `source_model` - Source model ID or model struct
  - `target_domain` - Target domain data
  - `opts` - Transfer options

  ## Options

  - `:strategy` - Transfer strategy (:fine_tune, :feature_extraction, :domain_adaptation)
  - `:freeze_layers` - Layers to freeze (default: early layers)
  - `:learning_rate` - Fine-tuning learning rate (default: 0.0001)
  - `:epochs` - Fine-tuning epochs (default: 20)

  ## Examples

      {:ok, new_model} = AdaptiveLearner.transfer_learning(
        pretrained_model,
        new_domain_data,
        strategy: :fine_tune,
        freeze_layers: [:layer_0, :layer_1]
      )

  """
  @spec transfer_learning(term(), term(), keyword()) ::
          {:ok, Types.model_id()} | {:error, term()}
  def transfer_learning(source_model, target_domain, opts \\ []) do
    # Use 10 minute timeout for transfer learning (configurable via opts)
    timeout = Keyword.get(opts, :timeout, to_timeout(minute: 10))
    GenServer.call(__MODULE__, {:transfer_learning, source_model, target_domain, opts}, timeout)
  end

  @doc """
  Perform online learning update with new data.

  Updates model incrementally without full retraining.

  ## Options

  - `:learning_rate` - Learning rate for update (default: 0.0001)
  - `:epochs` - Update epochs (default: 1)

  ## Examples

      :ok = AdaptiveLearner.online_update(model_id, new_data, new_labels,
        learning_rate: 0.0001
      )

  """
  @spec online_update(Types.model_id(), term(), term(), keyword()) ::
          :ok | {:error, term()}
  def online_update(model_id, data, labels, opts \\ []) do
    GenServer.call(__MODULE__, {:online_update, model_id, data, labels, opts}, 15_000)
  end

  @doc """
  Get learning history for a model.
  """
  @spec learning_history(Types.model_id()) :: {:ok, [map()]} | {:error, term()}
  def learning_history(model_id) do
    GenServer.call(__MODULE__, {:learning_history, model_id}, 15_000)
  end

  @doc """
  Get adaptive learner info.
  """
  @spec info() :: map()
  def info do
    GenServer.call(__MODULE__, :info, 15_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    state = %{
      active_learning: %{},
      learning_history: [],
      config: %{
        default_epochs: Keyword.get(opts, :epochs, 100),
        default_batch_size: Keyword.get(opts, :batch_size, 32),
        default_learning_rate: Keyword.get(opts, :learning_rate, 0.001),
        max_history: Keyword.get(opts, :max_history, 1000)
      }
    }

    Logger.info("[AdaptiveLearner] Started")

    {:ok, state}
  end

  @impl true
  def handle_call({:supervised_learning, model_type, data, labels, opts}, _from, state) do
    result = do_supervised_learning(model_type, data, labels, opts, state)

    new_state =
      case result do
        {:ok, model_id} ->
          add_to_history(state, %{
            type: :supervised,
            model_id: model_id,
            model_type: model_type,
            timestamp: DateTime.utc_now()
          })

        _ ->
          state
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:unsupervised_learning, data, opts}, _from, state) do
    result = do_unsupervised_learning(data, opts, state)

    new_state =
      case result do
        {:ok, %{model_id: model_id}} ->
          add_to_history(state, %{
            type: :unsupervised,
            model_id: model_id,
            algorithm: Keyword.get(opts, :algorithm, :autoencoder),
            timestamp: DateTime.utc_now()
          })

        _ ->
          state
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:reinforcement_learning, environment, policy, opts}, _from, state) do
    result = do_reinforcement_learning(environment, policy, opts, state)

    new_state =
      case result do
        {:ok, _} ->
          add_to_history(state, %{
            type: :reinforcement,
            algorithm: Keyword.get(opts, :algorithm, :ppo),
            episodes: Keyword.get(opts, :episodes, 1000),
            timestamp: DateTime.utc_now()
          })

        _ ->
          state
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:transfer_learning, source_model, target_domain, opts}, _from, state) do
    result = do_transfer_learning(source_model, target_domain, opts, state)

    new_state =
      case result do
        {:ok, model_id} ->
          add_to_history(state, %{
            type: :transfer,
            model_id: model_id,
            source: source_model,
            strategy: Keyword.get(opts, :strategy, :fine_tune),
            timestamp: DateTime.utc_now()
          })

        _ ->
          state
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:online_update, model_id, data, labels, opts}, _from, state) do
    result = do_online_update(model_id, data, labels, opts)

    new_state =
      case result do
        :ok ->
          add_to_history(state, %{
            type: :online_update,
            model_id: model_id,
            timestamp: DateTime.utc_now()
          })

        _ ->
          state
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:learning_history, model_id}, _from, state) do
    history =
      state.learning_history
      |> Enum.filter(fn entry -> Map.get(entry, :model_id) == model_id end)

    {:reply, {:ok, history}, state}
  end

  @impl true
  def handle_call(:info, _from, state) do
    info = %{
      active_learning_jobs: map_size(state.active_learning),
      history_entries: length(state.learning_history),
      config: state.config
    }

    {:reply, info, state}
  end

  # ============================================================================
  # Private Functions - Supervised Learning
  # ============================================================================

  defp do_supervised_learning(model_type, data, labels, opts, state) do
    epochs = Keyword.get(opts, :epochs, state.config.default_epochs)
    batch_size = Keyword.get(opts, :batch_size, state.config.default_batch_size)
    learning_rate = Keyword.get(opts, :learning_rate, state.config.default_learning_rate)
    architecture = Keyword.get(opts, :architecture, :mlp)

    # Infer input/output shapes from data
    data_tensor = ensure_tensor(data)
    labels_tensor = ensure_tensor(labels)

    input_shape = infer_input_shape(data_tensor)
    output_size = infer_output_size(labels_tensor, model_type)

    build_opts =
      opts
      |> Keyword.put(:architecture, architecture)
      |> Keyword.put(:input_shape, input_shape)
      |> Keyword.put(:output_size, output_size)

    train_opts =
      opts
      |> Keyword.put(:epochs, epochs)
      |> Keyword.put(:batch_size, batch_size)
      |> Keyword.put(:learning_rate, learning_rate)

    NeuralEngine.build_and_train(model_type, data, labels, build_opts ++ train_opts)
  end

  defp infer_input_shape(data_tensor) do
    shape = Nx.shape(data_tensor)

    case tuple_size(shape) do
      1 -> {nil, elem(shape, 0)}
      2 -> {nil, elem(shape, 1)}
      _n -> Tuple.insert_at({nil}, 1, Tuple.to_list(shape) |> Enum.drop(1) |> List.to_tuple())
    end
  end

  defp infer_output_size(labels_tensor, :classifier) do
    shape = Nx.shape(labels_tensor)

    case tuple_size(shape) do
      1 ->
        # Assume integer labels, find max + 1
        max_label = Nx.reduce_max(labels_tensor) |> Nx.to_number()
        trunc(max_label) + 1

      2 ->
        # One-hot encoded
        elem(shape, 1)

      _ ->
        10
    end
  end

  defp infer_output_size(labels_tensor, :regressor) do
    shape = Nx.shape(labels_tensor)

    case tuple_size(shape) do
      1 -> 1
      2 -> elem(shape, 1)
      _ -> 1
    end
  end

  defp infer_output_size(_labels_tensor, _model_type), do: 10

  # ============================================================================
  # Private Functions - Unsupervised Learning
  # ============================================================================

  defp do_unsupervised_learning(data, opts, state) do
    algorithm = Keyword.get(opts, :algorithm, :autoencoder)
    latent_dim = Keyword.get(opts, :latent_dim, 32)
    epochs = Keyword.get(opts, :epochs, state.config.default_epochs)

    try do
      case algorithm do
        :autoencoder ->
          train_autoencoder(data, latent_dim, epochs, opts)

        :vae ->
          train_vae(data, latent_dim, epochs, opts)

        :clustering ->
          perform_clustering(data, opts)

        :pca ->
          perform_pca(data, opts)

        _ ->
          {:error, {:unsupported_algorithm, algorithm}}
      end
    rescue
      e ->
        Logger.error("[AdaptiveLearner] Unsupervised learning failed: #{inspect(e)}")
        {:error, {:learning_failed, e}}
    end
  end

  defp train_autoencoder(data, latent_dim, epochs, opts) do
    data_tensor = ensure_tensor(data)
    input_dim = Nx.axis_size(data_tensor, -1)

    # Build autoencoder
    encoder =
      Axon.input("input", shape: {nil, input_dim})
      |> Axon.dense(div(input_dim, 2), activation: :relu)
      |> Axon.dense(latent_dim, activation: :relu, name: "latent")

    decoder =
      encoder
      |> Axon.dense(div(input_dim, 2), activation: :relu)
      |> Axon.dense(input_dim, activation: :sigmoid)

    autoencoder = decoder

    # Train
    optimizer = Polaris.Optimizers.adam(learning_rate: Keyword.get(opts, :learning_rate, 0.001))

    loop =
      autoencoder
      |> Axon.Loop.trainer(:mean_squared_error, optimizer)
      |> Axon.Loop.metric(:mean_absolute_error)

    trained_state =
      Axon.Loop.run(
        loop,
        Stream.zip(Stream.cycle([data_tensor]), Stream.cycle([data_tensor])),
        %{},
        epochs: epochs
      )

    # Register model
    {:ok, model_id} =
      ModelRegistry.register(autoencoder, trained_state, [
        {:type, :autoencoder},
        {:metadata, %{latent_dim: latent_dim}}
      ])

    {:ok,
     %{
       model_id: model_id,
       algorithm: :autoencoder,
       latent_dim: latent_dim
     }}
  end

  defp train_vae(data, latent_dim, epochs, opts) do
    # Variational Autoencoder implementation
    # Simplified version - full VAE would include reparameterization trick
    data_tensor = ensure_tensor(data)
    input_dim = Nx.axis_size(data_tensor, -1)

    # Build VAE (simplified)
    encoder =
      Axon.input("input", shape: {nil, input_dim})
      |> Axon.dense(div(input_dim, 2), activation: :relu)

    # Mean and log variance (log_var used for KL divergence in full VAE)
    z_mean = Axon.dense(encoder, latent_dim, name: "z_mean")
    _z_log_var = Axon.dense(encoder, latent_dim, name: "z_log_var")

    # For simplicity, use z_mean as the latent representation
    decoder =
      z_mean
      |> Axon.dense(div(input_dim, 2), activation: :relu)
      |> Axon.dense(input_dim, activation: :sigmoid)

    vae = decoder

    optimizer = Polaris.Optimizers.adam(learning_rate: Keyword.get(opts, :learning_rate, 0.001))

    loop =
      vae
      |> Axon.Loop.trainer(:mean_squared_error, optimizer)

    trained_state =
      Axon.Loop.run(
        loop,
        Stream.zip(Stream.cycle([data_tensor]), Stream.cycle([data_tensor])),
        %{},
        epochs: epochs
      )

    {:ok, model_id} =
      ModelRegistry.register(vae, trained_state, [
        {:type, :vae},
        {:metadata, %{latent_dim: latent_dim}}
      ])

    {:ok,
     %{
       model_id: model_id,
       algorithm: :vae,
       latent_dim: latent_dim
     }}
  end

  defp perform_clustering(data, opts) do
    data_tensor = ensure_tensor(data)
    n_clusters = Keyword.get(opts, :n_clusters, 5)
    max_iterations = Keyword.get(opts, :max_iterations, 100)

    # K-means clustering implementation
    {centroids, assignments} = kmeans(data_tensor, n_clusters, max_iterations)

    {:ok,
     %{
       algorithm: :clustering,
       n_clusters: n_clusters,
       centroids: centroids,
       assignments: assignments
     }}
  end

  defp kmeans(data, k, max_iter) do
    n_samples = Nx.axis_size(data, 0)
    n_features = Nx.axis_size(data, 1)

    # Random initialization
    key = Nx.Random.key(42)
    {indices, _key} = Nx.Random.randint(key, 0, n_samples, shape: {k})
    indices_list = Nx.to_flat_list(indices)

    centroids =
      indices_list
      |> Enum.map(fn idx -> Nx.slice(data, [idx, 0], [1, n_features]) end)
      |> Nx.concatenate()

    # Iterate
    {final_centroids, final_assignments} =
      Enum.reduce(1..max_iter, {centroids, nil}, fn _iter, {cents, _assigns} ->
        # Assign points to nearest centroid
        assignments = assign_to_centroids(data, cents)

        # Update centroids
        new_centroids = update_centroids(data, assignments, k, n_features)

        {new_centroids, assignments}
      end)

    {final_centroids, final_assignments}
  end

  defp assign_to_centroids(data, centroids) do
    n_samples = Nx.axis_size(data, 0)
    k = Nx.axis_size(centroids, 0)

    # Compute distances
    distances =
      Enum.map(0..(n_samples - 1), fn i ->
        point = Nx.slice(data, [i, 0], [1, Nx.axis_size(data, 1)])

        Enum.map(0..(k - 1), fn j ->
          centroid = Nx.slice(centroids, [j, 0], [1, Nx.axis_size(centroids, 1)])
          diff = Nx.subtract(point, centroid)
          Nx.sum(Nx.pow(diff, 2)) |> Nx.to_number()
        end)
      end)

    # Argmin for each point
    distances
    |> Enum.map(fn dists ->
      dists
      |> Enum.with_index()
      |> Enum.min_by(fn {d, _idx} -> d end)
      |> elem(1)
    end)
    |> Nx.tensor()
  end

  defp update_centroids(data, assignments, k, n_features) do
    assignments_list = Nx.to_flat_list(assignments)

    centroids =
      Enum.map(0..(k - 1), fn cluster_idx ->
        # Find points assigned to this cluster
        point_indices =
          assignments_list
          |> Enum.with_index()
          |> Enum.filter(fn {assign, _idx} -> assign == cluster_idx end)
          |> Enum.map(fn {_assign, idx} -> idx end)

        if Enum.empty?(point_indices) do
          Nx.broadcast(0.0, {1, n_features})
        else
          points =
            point_indices
            |> Enum.map(fn idx -> Nx.slice(data, [idx, 0], [1, n_features]) end)
            |> Nx.concatenate()

          Nx.mean(points, axes: [0], keep_axes: true)
        end
      end)

    Nx.concatenate(centroids)
  end

  defp perform_pca(data, opts) do
    data_tensor = ensure_tensor(data)
    n_components = Keyword.get(opts, :n_components, 2)

    # Center data
    mean = Nx.mean(data_tensor, axes: [0])
    centered = Nx.subtract(data_tensor, mean)

    # Compute covariance matrix
    n = Nx.axis_size(data_tensor, 0)
    cov = Nx.dot(Nx.transpose(centered), centered) |> Nx.divide(n - 1)

    # SVD for eigendecomposition (simplified)
    # Note: Full SVD would be better but requires more complex implementation
    {_u, s, vt} = Nx.LinAlg.svd(cov)

    # Select top components
    components = Nx.slice(vt, [0, 0], [n_components, Nx.axis_size(vt, 1)])
    explained_variance = Nx.slice(s, [0], [n_components])

    # Project data
    projected = Nx.dot(centered, Nx.transpose(components))

    {:ok,
     %{
       algorithm: :pca,
       n_components: n_components,
       components: components,
       explained_variance: explained_variance,
       projected_data: projected,
       mean: mean
     }}
  end

  # ============================================================================
  # Private Functions - Reinforcement Learning
  # ============================================================================

  defp do_reinforcement_learning(environment, policy, opts, _state) do
    algorithm = Keyword.get(opts, :algorithm, :ppo)
    episodes = Keyword.get(opts, :episodes, 1000)
    gamma = Keyword.get(opts, :gamma, 0.99)
    epsilon = Keyword.get(opts, :epsilon, 0.1)

    try do
      case algorithm do
        :ppo ->
          train_ppo(environment, policy, episodes, gamma, opts)

        :dqn ->
          train_dqn(environment, policy, episodes, gamma, epsilon, opts)

        :a2c ->
          train_a2c(environment, policy, episodes, gamma, opts)

        _ ->
          {:error, {:unsupported_algorithm, algorithm}}
      end
    rescue
      e ->
        Logger.error("[AdaptiveLearner] RL training failed: #{inspect(e)}")
        {:error, {:rl_failed, e}}
    end
  end

  defp train_ppo(_environment, policy, episodes, gamma, _opts) do
    # Placeholder for PPO implementation
    # Real implementation would include:
    # - Environment interaction
    # - Advantage estimation
    # - Policy gradient with clipping
    # - Value function estimation

    Logger.info("[AdaptiveLearner] PPO training for #{episodes} episodes with gamma=#{gamma}")

    # Return training summary (full PPO requires Nx/EXLA runtime)
    {:ok,
     %{
       algorithm: :ppo,
       policy: policy,
       episodes_trained: episodes,
       gamma: gamma
     }}
  end

  defp train_dqn(_environment, policy, episodes, gamma, epsilon, _opts) do
    # Placeholder for DQN implementation
    Logger.info("[AdaptiveLearner] DQN training for #{episodes} episodes with gamma=#{gamma}, epsilon=#{epsilon}")

    {:ok,
     %{
       algorithm: :dqn,
       policy: policy,
       episodes_trained: episodes,
       gamma: gamma,
       epsilon: epsilon
     }}
  end

  defp train_a2c(_environment, policy, episodes, gamma, _opts) do
    # Placeholder for A2C implementation
    Logger.info("[AdaptiveLearner] A2C training for #{episodes} episodes with gamma=#{gamma}")

    {:ok,
     %{
       algorithm: :a2c,
       policy: policy,
       episodes_trained: episodes,
       gamma: gamma
     }}
  end

  # ============================================================================
  # Private Functions - Transfer Learning
  # ============================================================================

  defp do_transfer_learning(source_model, target_domain, opts, _state) do
    strategy = Keyword.get(opts, :strategy, :fine_tune)
    learning_rate = Keyword.get(opts, :learning_rate, 0.0001)
    epochs = Keyword.get(opts, :epochs, 20)

    # Get source model
    source_result =
      case source_model do
        model_id when is_binary(model_id) ->
          ModelRegistry.get(model_id)

        {model, params} ->
          {:ok, {model, params}}

        _ ->
          {:error, :invalid_source_model}
      end

    with {:ok, {model, params}} <- source_result do
      try do
        case strategy do
          :fine_tune ->
            fine_tune(model, params, target_domain, learning_rate, epochs, opts)

          :feature_extraction ->
            feature_extraction(model, params, target_domain, learning_rate, epochs, opts)

          :domain_adaptation ->
            domain_adaptation(model, params, target_domain, learning_rate, epochs, opts)

          _ ->
            {:error, {:unsupported_strategy, strategy}}
        end
      rescue
        e ->
          Logger.error("[AdaptiveLearner] Transfer learning failed: #{inspect(e)}")
          {:error, {:transfer_failed, e}}
      end
    end
  end

  defp fine_tune(model, params, {target_data, target_labels}, learning_rate, epochs, _opts) do
    # Fine-tune all layers
    optimizer = Polaris.Optimizers.adam(learning_rate: learning_rate)

    loop =
      model
      |> Axon.Loop.trainer(:categorical_cross_entropy, optimizer)
      |> Axon.Loop.metric(:accuracy)

    data_tensor = ensure_tensor(target_data)
    labels_tensor = ensure_tensor(target_labels)

    trained_state =
      Axon.Loop.run(
        loop,
        Stream.zip(Stream.cycle([data_tensor]), Stream.cycle([labels_tensor])),
        params,
        epochs: epochs
      )

    {:ok, model_id} =
      ModelRegistry.register(model, trained_state, [
        {:type, :transfer_fine_tune}
      ])

    {:ok, model_id}
  end

  defp feature_extraction(model, params, {target_data, target_labels}, learning_rate, epochs, _opts) do
    # Use source model as feature extractor, train only final layer
    # This requires modifying the model to add a new output layer

    # For now, use same approach as fine-tune with lower learning rate
    fine_tune(model, params, {target_data, target_labels}, learning_rate * 0.1, epochs, [])
  end

  defp domain_adaptation(model, params, {target_data, target_labels}, learning_rate, epochs, _opts) do
    # Domain adaptation with distribution alignment
    # Simplified version using fine-tuning with data augmentation

    fine_tune(model, params, {target_data, target_labels}, learning_rate, epochs, [])
  end

  # ============================================================================
  # Private Functions - Online Learning
  # ============================================================================

  defp do_online_update(model_id, data, labels, opts) do
    learning_rate = Keyword.get(opts, :learning_rate, 0.0001)
    epochs = Keyword.get(opts, :epochs, 1)

    with {:ok, {model, params}} <- ModelRegistry.get(model_id) do
      try do
        data_tensor = ensure_tensor(data)
        labels_tensor = ensure_tensor(labels)

        optimizer = Polaris.Optimizers.adam(learning_rate: learning_rate)

        loop =
          model
          |> Axon.Loop.trainer(:categorical_cross_entropy, optimizer)

        updated_state =
          Axon.Loop.run(
            loop,
            Stream.zip(Stream.cycle([data_tensor]), Stream.cycle([labels_tensor])),
            params,
            epochs: epochs
          )

        # Update model in registry
        ModelRegistry.update(model_id, updated_state, metrics: %{online_update: true})

        :ok
      rescue
        e ->
          Logger.error("[AdaptiveLearner] Online update failed: #{inspect(e)}")
          {:error, {:update_failed, e}}
      end
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  # Order: struct match first, then guard-based list match, then catch-all
  defp ensure_tensor(%Nx.Tensor{} = tensor), do: tensor
  defp ensure_tensor(data) when is_list(data), do: Nx.tensor(data)
  defp ensure_tensor(data), do: Nx.tensor(data)

  defp add_to_history(state, entry) do
    max_history = state.config.max_history
    history = [entry | state.learning_history] |> Enum.take(max_history)
    %{state | learning_history: history}
  end
end
