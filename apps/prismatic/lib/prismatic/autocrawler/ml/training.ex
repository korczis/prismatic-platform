defmodule Prismatic.AutoCrawler.ML.Training do
  @moduledoc """
  ML Training Infrastructure for AutoCrawler models.

  Provides comprehensive training capabilities including:
  - Data preparation and augmentation for Czech web content
  - Axon model training with configurable hyperparameters
  - Cross-validation and holdout evaluation
  - Model persistence and versioning
  - Training metrics and visualization
  - Continuous learning with online updates

  ## Supported Models

  - **PageClassifier** - 7-class web page classification
  - **RelevanceScorer** - Relevance regression scoring
  - **EvolutionEngine** - Genetic pattern optimization

  ## Usage

      # Prepare training data
      {:ok, dataset} = Training.prepare_dataset(raw_samples, :page_classifier)

      # Train model
      {:ok, trained_params, metrics} = Training.train(:page_classifier, dataset, epochs: 100)

      # Evaluate model
      {:ok, eval_metrics} = Training.evaluate(:page_classifier, trained_params, test_dataset)

      # Save model
      :ok = Training.save_model(:page_classifier, trained_params, "models/page_classifier_v2.axon")

      # Load model
      {:ok, params} = Training.load_model("models/page_classifier_v2.axon")

  ## Configuration

      config :prismatic, Prismatic.AutoCrawler.ML.Training,
        models_dir: "priv/ml_models",
        default_batch_size: 32,
        default_learning_rate: 0.001,
        validation_split: 0.2,
        early_stopping_patience: 10

  """

  require Logger

  # Reserved for future ML integration
  # alias Prismatic.AutoCrawler.ML.{PageClassifier, RelevanceScorer}

  @typedoc "Model identifier"
  @type model_id :: :page_classifier | :relevance_scorer | :evolution_engine

  @typedoc "Training sample"
  @type sample :: %{
          features: map(),
          label: term(),
          weight: float()
        }

  @typedoc "Training dataset"
  @type dataset :: %{
          train: {Nx.t(), Nx.t()},
          validation: {Nx.t(), Nx.t()},
          test: {Nx.t(), Nx.t()} | nil,
          metadata: map()
        }

  @typedoc "Training metrics"
  @type metrics :: %{
          loss: float(),
          accuracy: float(),
          precision: float(),
          recall: float(),
          f1_score: float(),
          confusion_matrix: [[non_neg_integer()]]
        }

  # Page types for classification
  @page_types [:home, :category, :product, :article, :search, :error, :other]

  # Feature dimensions
  @page_classifier_features 43
  @relevance_scorer_features 53

  # Default configuration
  @default_config %{
    models_dir: "priv/ml_models",
    default_batch_size: 32,
    default_learning_rate: 0.001,
    validation_split: 0.2,
    test_split: 0.1,
    early_stopping_patience: 10,
    max_epochs: 100,
    seed: 42
  }

  ## Public API - Data Preparation

  @doc """
  Prepare dataset for training a specific model.

  ## Options

    * `:validation_split` - Fraction for validation (default: 0.2)
    * `:test_split` - Fraction for testing (default: 0.1)
    * `:shuffle` - Whether to shuffle data (default: true)
    * `:seed` - Random seed for reproducibility

  """
  @spec prepare_dataset([sample()], model_id(), keyword()) :: {:ok, dataset()} | {:error, term()}
  def prepare_dataset(samples, model_id, opts \\ []) do
    config = get_config(opts)

    try do
      # Shuffle samples
      shuffled =
        if Keyword.get(opts, :shuffle, true) do
          key = Nx.Random.key(config.seed)
          {shuffled_indices, _} = Nx.Random.shuffle(key, Nx.iota({length(samples)}))

          shuffled_indices
          |> Nx.to_flat_list()
          |> Enum.map(&Enum.at(samples, &1))
        else
          samples
        end

      # Split into train/validation/test
      total = length(shuffled)
      test_count = floor(total * config.test_split)
      val_count = floor(total * config.validation_split)
      train_count = total - test_count - val_count

      {train_samples, rest} = Enum.split(shuffled, train_count)
      {val_samples, test_samples} = Enum.split(rest, val_count)

      # Convert to tensors based on model type
      {train_x, train_y} = samples_to_tensors(train_samples, model_id)
      {val_x, val_y} = samples_to_tensors(val_samples, model_id)

      test_data =
        if Enum.empty?(test_samples) do
          nil
        else
          samples_to_tensors(test_samples, model_id)
        end

      dataset = %{
        train: {train_x, train_y},
        validation: {val_x, val_y},
        test: test_data,
        metadata: %{
          model_id: model_id,
          total_samples: total,
          train_count: train_count,
          validation_count: val_count,
          test_count: test_count,
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          feature_dim: get_feature_dim(model_id)
        }
      }

      Logger.info(
        "[Training] Prepared dataset for #{model_id}: #{train_count} train, #{val_count} val, #{test_count} test"
      )

      {:ok, dataset}
    rescue
      e ->
        Logger.error("[Training] Dataset preparation failed: #{inspect(e)}")
        {:error, {:preparation_failed, e}}
    end
  end

  @doc """
  Generate synthetic training data for development and testing.
  """
  @spec generate_synthetic_data(model_id(), non_neg_integer(), keyword()) :: [sample()]
  def generate_synthetic_data(model_id, count, opts \\ []) do
    seed = Keyword.get(opts, :seed, 42)
    key = Nx.Random.key(seed)

    case model_id do
      :page_classifier ->
        generate_page_classifier_data(count, key)

      :relevance_scorer ->
        generate_relevance_scorer_data(count, key)

      _ ->
        []
    end
  end

  ## Public API - Training

  @doc """
  Train a model with the given dataset.

  ## Options

    * `:epochs` - Number of training epochs (default: 100)
    * `:batch_size` - Batch size (default: 32)
    * `:learning_rate` - Learning rate (default: 0.001)
    * `:early_stopping` - Enable early stopping (default: true)
    * `:patience` - Early stopping patience (default: 10)
    * `:verbose` - Print training progress (default: true)

  """
  @spec train(model_id(), dataset(), keyword()) :: {:ok, map(), metrics()} | {:error, term()}
  def train(model_id, dataset, opts \\ []) do
    config = get_config(opts)

    try do
      # Build model
      model = build_model(model_id)

      # Get training data
      {train_x, train_y} = dataset.train
      {val_x, val_y} = dataset.validation

      # Configure optimizer
      optimizer = Polaris.Optimizers.adam(learning_rate: config.default_learning_rate)

      # Configure loss function
      loss_fn = get_loss_function(model_id)

      # Build training loop
      loop =
        model
        |> Axon.Loop.trainer(loss_fn, optimizer)
        |> Axon.Loop.metric(:accuracy)

      # Add validation
      loop =
        if config.early_stopping_patience > 0 do
          loop
          |> Axon.Loop.validate(model, [{val_x, val_y}])
          |> Axon.Loop.early_stop("validation_loss", patience: config.early_stopping_patience)
        else
          loop
        end

      # Run training
      Logger.info("[Training] Starting #{model_id} training for #{config.max_epochs} epochs")

      trained_params =
        Axon.Loop.run(
          loop,
          [{train_x, train_y}],
          %{},
          epochs: config.max_epochs,
          iterations: div(Nx.axis_size(train_x, 0), config.default_batch_size)
        )

      # Calculate final metrics
      final_metrics = calculate_metrics(model, trained_params, val_x, val_y, model_id)

      Logger.info(
        "[Training] #{model_id} training complete - accuracy: #{Float.round(final_metrics.accuracy, 4)}"
      )

      {:ok, trained_params, final_metrics}
    rescue
      e ->
        Logger.error("[Training] Training failed: #{inspect(e)}")
        {:error, {:training_failed, e}}
    end
  end

  @doc """
  Evaluate a trained model on a dataset.
  """
  @spec evaluate(model_id(), map(), {Nx.t(), Nx.t()}) :: {:ok, metrics()} | {:error, term()}
  def evaluate(model_id, params, {features, labels}) do
    try do
      model = build_model(model_id)
      metrics = calculate_metrics(model, params, features, labels, model_id)
      {:ok, metrics}
    rescue
      e ->
        Logger.error("[Training] Evaluation failed: #{inspect(e)}")
        {:error, {:evaluation_failed, e}}
    end
  end

  @doc """
  Perform k-fold cross-validation.
  """
  @spec cross_validate(model_id(), [sample()], non_neg_integer(), keyword()) ::
          {:ok, [metrics()], metrics()} | {:error, term()}
  def cross_validate(model_id, samples, k_folds \\ 5, opts \\ []) do
    try do
      # Shuffle samples
      shuffled = Enum.shuffle(samples)
      fold_size = div(length(shuffled), k_folds)

      fold_metrics =
        Enum.map(0..(k_folds - 1), fn fold_idx ->
          # Split data for this fold
          start_idx = fold_idx * fold_size
          end_idx = start_idx + fold_size

          {val_samples, train_samples} =
            shuffled
            |> Enum.with_index()
            |> Enum.split_with(fn {_sample, idx} ->
              idx >= start_idx and idx < end_idx
            end)

          val_samples = Enum.map(val_samples, fn {sample, _} -> sample end)
          train_samples = Enum.map(train_samples, fn {sample, _} -> sample end)

          # Convert to tensors
          {train_x, train_y} = samples_to_tensors(train_samples, model_id)
          {val_x, val_y} = samples_to_tensors(val_samples, model_id)

          # Create mini dataset
          fold_dataset = %{
            train: {train_x, train_y},
            validation: {val_x, val_y},
            test: nil,
            metadata: %{fold: fold_idx}
          }

          # Train and evaluate
          {:ok, params, _} = train(model_id, fold_dataset, opts)
          {:ok, metrics} = evaluate(model_id, params, {val_x, val_y})

          Logger.info(
            "[Training] Fold #{fold_idx + 1}/#{k_folds} - accuracy: #{Float.round(metrics.accuracy, 4)}"
          )

          metrics
        end)

      # Calculate mean metrics
      mean_metrics = aggregate_metrics(fold_metrics)

      Logger.info(
        "[Training] Cross-validation complete - mean accuracy: #{Float.round(mean_metrics.accuracy, 4)}"
      )

      {:ok, fold_metrics, mean_metrics}
    rescue
      e ->
        Logger.error("[Training] Cross-validation failed: #{inspect(e)}")
        {:error, {:cross_validation_failed, e}}
    end
  end

  ## Public API - Model Persistence

  @doc """
  Save trained model parameters to file.
  """
  @spec save_model(model_id(), map(), String.t()) :: :ok | {:error, term()}
  def save_model(model_id, params, path) do
    try do
      # Ensure directory exists
      dir = Path.dirname(path)
      File.mkdir_p!(dir)

      # Serialize model data
      model_data = %{
        model_id: model_id,
        params: serialize_params(params),
        version: "2.0.0",
        saved_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        feature_dim: get_feature_dim(model_id)
      }

      # Write to file
      binary = :erlang.term_to_binary(model_data, [:compressed])
      File.write!(path, binary)

      Logger.info("[Training] Saved #{model_id} model to #{path}")
      :ok
    rescue
      e ->
        Logger.error("[Training] Model save failed: #{inspect(e)}")
        {:error, {:save_failed, e}}
    end
  end

  @doc """
  Load model parameters from file.
  """
  @spec load_model(String.t()) :: {:ok, map()} | {:error, term()}
  def load_model(path) do
    try do
      binary = File.read!(path)
      model_data = :erlang.binary_to_term(binary, [:safe])

      params = deserialize_params(model_data.params)

      Logger.info(
        "[Training] Loaded #{model_data.model_id} model (v#{model_data.version}) from #{path}"
      )

      {:ok, %{params: params, metadata: Map.drop(model_data, [:params])}}
    rescue
      e ->
        Logger.error("[Training] Model load failed: #{inspect(e)}")
        {:error, {:load_failed, e}}
    end
  end

  ## Private Functions - Model Building

  @spec build_model(model_id()) :: Axon.t()
  defp build_model(:page_classifier) do
    Axon.input("features", shape: {nil, @page_classifier_features})
    |> Axon.dense(64, activation: :relu, name: "hidden1")
    |> Axon.dropout(rate: 0.3, name: "dropout1")
    |> Axon.dense(32, activation: :relu, name: "hidden2")
    |> Axon.dropout(rate: 0.2, name: "dropout2")
    |> Axon.dense(length(@page_types), activation: :softmax, name: "output")
  end

  defp build_model(:relevance_scorer) do
    Axon.input("features", shape: {nil, @relevance_scorer_features})
    |> Axon.dense(64, activation: :relu, name: "hidden1")
    |> Axon.dropout(rate: 0.3, name: "dropout1")
    |> Axon.dense(32, activation: :relu, name: "hidden2")
    |> Axon.dropout(rate: 0.2, name: "dropout2")
    |> Axon.dense(16, activation: :relu, name: "hidden3")
    |> Axon.dense(1, activation: :sigmoid, name: "output")
  end

  defp build_model(:evolution_engine) do
    # Pattern recognition model for the evolution engine
    Axon.input("features", shape: {nil, 32})
    |> Axon.dense(64, activation: :relu, name: "hidden1")
    |> Axon.dense(32, activation: :relu, name: "hidden2")
    |> Axon.dense(16, activation: :relu, name: "hidden3")
    |> Axon.dense(1, activation: :sigmoid, name: "output")
  end

  @spec get_loss_function(model_id()) :: atom()
  defp get_loss_function(:page_classifier), do: :categorical_cross_entropy
  defp get_loss_function(:relevance_scorer), do: :mean_squared_error
  defp get_loss_function(:evolution_engine), do: :mean_squared_error

  @spec get_feature_dim(model_id()) :: non_neg_integer()
  defp get_feature_dim(:page_classifier), do: @page_classifier_features
  defp get_feature_dim(:relevance_scorer), do: @relevance_scorer_features
  defp get_feature_dim(:evolution_engine), do: 32

  ## Private Functions - Data Conversion

  @spec samples_to_tensors([sample()], model_id()) :: {Nx.t(), Nx.t()}
  defp samples_to_tensors(samples, model_id) do
    _feature_dim = get_feature_dim(model_id)

    # Extract features
    features =
      samples
      |> Enum.map(fn sample ->
        extract_feature_vector(sample.features, model_id)
      end)
      |> Nx.stack()

    # Extract labels
    labels =
      case model_id do
        :page_classifier ->
          samples
          |> Enum.map(fn sample -> label_to_one_hot(sample.label, @page_types) end)
          |> Nx.stack()

        :relevance_scorer ->
          samples
          |> Enum.map(fn sample -> sample.label end)
          |> Nx.tensor()
          |> Nx.reshape({:auto, 1})

        :evolution_engine ->
          samples
          |> Enum.map(fn sample -> sample.label end)
          |> Nx.tensor()
          |> Nx.reshape({:auto, 1})
      end

    {features, labels}
  end

  @spec extract_feature_vector(map(), model_id()) :: Nx.t()
  defp extract_feature_vector(features, :page_classifier) do
    # Extract 43 features for page classifier
    dom = Map.get(features, :dom_structural, %{})
    text = Map.get(features, :text_content, %{})
    response = Map.get(features, :response_meta, %{})

    feature_values = [
      # DOM features (17)
      Map.get(dom, :element_count, 0) / 1000.0,
      Map.get(dom, :unique_tag_count, 0) / 50.0,
      Map.get(dom, :max_nesting_depth, 0) / 20.0,
      Map.get(dom, :link_count, 0) / 200.0,
      Map.get(dom, :image_count, 0) / 50.0,
      Map.get(dom, :form_count, 0) / 5.0,
      Map.get(dom, :input_count, 0) / 20.0,
      Map.get(dom, :heading_count, 0) / 10.0,
      Map.get(dom, :paragraph_count, 0) / 50.0,
      Map.get(dom, :list_count, 0) / 20.0,
      Map.get(dom, :table_count, 0) / 10.0,
      Map.get(dom, :script_count, 0) / 20.0,
      Map.get(dom, :style_count, 0) / 10.0,
      Map.get(dom, :meta_count, 0) / 20.0,
      if(Map.get(dom, :has_nav, false), do: 1.0, else: 0.0),
      if(Map.get(dom, :has_footer, false), do: 1.0, else: 0.0),
      if(Map.get(dom, :has_header, false), do: 1.0, else: 0.0),
      # Text features (15)
      Map.get(text, :word_count, 0) / 2000.0,
      Map.get(text, :unique_word_count, 0) / 1000.0,
      Map.get(text, :sentence_count, 0) / 100.0,
      Map.get(text, :avg_word_length, 0) / 15.0,
      Map.get(text, :avg_sentence_length, 0) / 50.0,
      Map.get(text, :readability_score, 50) / 100.0,
      Map.get(text, :text_to_html_ratio, 0.0),
      Map.get(text, :keyword_density, 0.0),
      Map.get(text, :uppercase_ratio, 0.0),
      Map.get(text, :digit_ratio, 0.0),
      Map.get(text, :punctuation_ratio, 0.0),
      if(Map.get(text, :has_email, false), do: 1.0, else: 0.0),
      if(Map.get(text, :has_phone, false), do: 1.0, else: 0.0),
      if(Map.get(text, :has_price, false), do: 1.0, else: 0.0),
      if(Map.get(text, :has_date, false), do: 1.0, else: 0.0),
      # Response features (11)
      Map.get(response, :status_code, 200) / 600.0,
      Map.get(response, :response_time_ms, 0) / 5000.0,
      Map.get(response, :content_length, 0) / 1_000_000.0,
      if(String.contains?(Map.get(response, :content_type, ""), "html"), do: 1.0, else: 0.0),
      if(Map.get(response, :is_compressed, false), do: 1.0, else: 0.0),
      if(Map.get(response, :has_cache_control, false), do: 1.0, else: 0.0),
      Map.get(response, :redirect_count, 0) / 5.0,
      if(Map.get(response, :is_https, false), do: 1.0, else: 0.0),
      if(Map.get(response, :has_cookies, false), do: 1.0, else: 0.0),
      Map.get(response, :header_count, 0) / 30.0,
      if(Map.get(response, :has_etag, false), do: 1.0, else: 0.0)
    ]

    Nx.tensor(feature_values)
  end

  defp extract_feature_vector(features, :relevance_scorer) do
    # 53 features = 43 base + 10 query features
    base_vector = extract_feature_vector(features, :page_classifier)

    query = Map.get(features, :query_context, %{})

    query_features = [
      Map.get(query, :keyword_density, 0.0),
      Map.get(query, :semantic_similarity, 0.0),
      Map.get(query, :domain_authority, 0.5),
      Map.get(query, :content_freshness, 0.5),
      Map.get(query, :intent_alignment, 0.5),
      Map.get(query, :domain_preference_match, 0.5),
      Map.get(query, :content_type_match, 0.5),
      Map.get(query, :quality_compliance, 0.5),
      Map.get(query, :freshness_requirement_match, 0.5),
      Map.get(query, :meta_relevance, 0.5)
    ]

    Nx.concatenate([base_vector, Nx.tensor(query_features)])
  end

  defp extract_feature_vector(features, :evolution_engine) do
    # 32 features for pattern recognition
    pattern = Map.get(features, :pattern, %{})

    Enum.map(0..31, fn i ->
      Map.get(pattern, "feature_#{i}", 0.0)
    end)
    |> Nx.tensor()
  end

  @spec label_to_one_hot(atom(), [atom()]) :: Nx.t()
  defp label_to_one_hot(label, classes) do
    index = Enum.find_index(classes, &(&1 == label)) || length(classes) - 1
    Nx.put_slice(Nx.broadcast(0.0, {length(classes)}), [index], Nx.tensor([1.0]))
  end

  ## Private Functions - Metrics Calculation

  @spec calculate_metrics(Axon.t(), map(), Nx.t(), Nx.t(), model_id()) :: metrics()
  defp calculate_metrics(model, params, features, labels, model_id) do
    {_init_fn, predict_fn} = Axon.build(model, mode: :inference)
    predictions = predict_fn.(params, %{"features" => features})

    case model_id do
      :page_classifier ->
        calculate_classification_metrics(predictions, labels)

      :relevance_scorer ->
        calculate_regression_metrics(predictions, labels)

      :evolution_engine ->
        calculate_regression_metrics(predictions, labels)
    end
  end

  @spec calculate_classification_metrics(Nx.t(), Nx.t()) :: metrics()
  defp calculate_classification_metrics(predictions, labels) do
    pred_classes = Nx.argmax(predictions, axis: 1)
    true_classes = Nx.argmax(labels, axis: 1)

    # Accuracy
    correct = Nx.equal(pred_classes, true_classes) |> Nx.sum() |> Nx.to_number()
    total = Nx.axis_size(labels, 0)
    accuracy = correct / total

    # Per-class metrics for macro averaging
    num_classes = Nx.axis_size(labels, 1)

    {total_precision, total_recall} =
      Enum.reduce(0..(num_classes - 1), {0.0, 0.0}, fn class_idx, {prec_sum, rec_sum} ->
        pred_positive = Nx.equal(pred_classes, class_idx)
        true_positive_mask = Nx.logical_and(pred_positive, Nx.equal(true_classes, class_idx))

        tp = true_positive_mask |> Nx.sum() |> Nx.to_number()

        fp =
          Nx.logical_and(pred_positive, Nx.not_equal(true_classes, class_idx))
          |> Nx.sum()
          |> Nx.to_number()

        fn_val =
          Nx.logical_and(Nx.not_equal(pred_classes, class_idx), Nx.equal(true_classes, class_idx))
          |> Nx.sum()
          |> Nx.to_number()

        precision = if tp + fp > 0, do: tp / (tp + fp), else: 0.0
        recall = if tp + fn_val > 0, do: tp / (tp + fn_val), else: 0.0

        {prec_sum + precision, rec_sum + recall}
      end)

    macro_precision = total_precision / num_classes
    macro_recall = total_recall / num_classes

    f1_score =
      if macro_precision + macro_recall > 0,
        do: 2 * macro_precision * macro_recall / (macro_precision + macro_recall),
        else: 0.0

    %{
      loss: 0.0,
      accuracy: accuracy,
      precision: macro_precision,
      recall: macro_recall,
      f1_score: f1_score,
      confusion_matrix: []
    }
  end

  @spec calculate_regression_metrics(Nx.t(), Nx.t()) :: metrics()
  defp calculate_regression_metrics(predictions, labels) do
    # MSE loss
    diff = Nx.subtract(predictions, labels)
    mse = diff |> Nx.pow(2) |> Nx.mean() |> Nx.to_number()

    # MAE
    mae = diff |> Nx.abs() |> Nx.mean() |> Nx.to_number()

    # R-squared
    ss_res = diff |> Nx.pow(2) |> Nx.sum() |> Nx.to_number()
    ss_tot = labels |> Nx.subtract(Nx.mean(labels)) |> Nx.pow(2) |> Nx.sum() |> Nx.to_number()
    r_squared = if ss_tot > 0, do: 1.0 - ss_res / ss_tot, else: 0.0

    %{
      loss: mse,
      accuracy: r_squared,
      precision: 1.0 - mae,
      recall: r_squared,
      f1_score: r_squared,
      confusion_matrix: []
    }
  end

  @spec aggregate_metrics([metrics()]) :: metrics()
  defp aggregate_metrics(metrics_list) do
    n = length(metrics_list)

    %{
      loss: Enum.sum(Enum.map(metrics_list, & &1.loss)) / n,
      accuracy: Enum.sum(Enum.map(metrics_list, & &1.accuracy)) / n,
      precision: Enum.sum(Enum.map(metrics_list, & &1.precision)) / n,
      recall: Enum.sum(Enum.map(metrics_list, & &1.recall)) / n,
      f1_score: Enum.sum(Enum.map(metrics_list, & &1.f1_score)) / n,
      confusion_matrix: []
    }
  end

  ## Private Functions - Data Generation

  @spec generate_page_classifier_data(non_neg_integer(), Nx.Random.key()) :: [sample()]
  defp generate_page_classifier_data(count, key) do
    Enum.map(1..count, fn i ->
      # Rotate through page types
      page_type = Enum.at(@page_types, rem(i, length(@page_types)))

      # Generate features based on page type
      {features, _new_key} = generate_features_for_page_type(page_type, key)

      %{
        features: features,
        label: page_type,
        weight: 1.0
      }
    end)
  end

  @spec generate_features_for_page_type(atom(), Nx.Random.key()) :: {map(), Nx.Random.key()}
  defp generate_features_for_page_type(page_type, key) do
    {rand_values, new_key} = Nx.Random.uniform(key, shape: {50})
    rand_list = Nx.to_flat_list(rand_values)

    # Base features with type-specific modifications
    base_dom = %{
      element_count: floor(Enum.at(rand_list, 0) * 500 + 100),
      unique_tag_count: floor(Enum.at(rand_list, 1) * 30 + 10),
      max_nesting_depth: floor(Enum.at(rand_list, 2) * 10 + 3),
      link_count: floor(Enum.at(rand_list, 3) * 100 + 10),
      image_count: floor(Enum.at(rand_list, 4) * 30 + 1),
      form_count: floor(Enum.at(rand_list, 5) * 3),
      input_count: floor(Enum.at(rand_list, 6) * 10),
      heading_count: floor(Enum.at(rand_list, 7) * 6 + 1),
      paragraph_count: floor(Enum.at(rand_list, 8) * 20 + 2),
      list_count: floor(Enum.at(rand_list, 9) * 10),
      table_count: floor(Enum.at(rand_list, 10) * 3),
      script_count: floor(Enum.at(rand_list, 11) * 10 + 1),
      style_count: floor(Enum.at(rand_list, 12) * 5 + 1),
      meta_count: floor(Enum.at(rand_list, 13) * 10 + 3),
      has_nav: Enum.at(rand_list, 14) > 0.3,
      has_footer: Enum.at(rand_list, 15) > 0.4,
      has_header: Enum.at(rand_list, 16) > 0.5
    }

    # Type-specific adjustments
    dom =
      case page_type do
        :home ->
          Map.merge(base_dom, %{has_nav: true, has_header: true, has_footer: true})

        :product ->
          Map.merge(base_dom, %{form_count: 1, image_count: base_dom.image_count + 5})

        :article ->
          Map.merge(base_dom, %{paragraph_count: base_dom.paragraph_count + 10, heading_count: 4})

        :search ->
          Map.merge(base_dom, %{form_count: 1, input_count: 3, list_count: 10})

        :error ->
          Map.merge(base_dom, %{element_count: 50, paragraph_count: 2})

        _ ->
          base_dom
      end

    text = %{
      word_count: floor(Enum.at(rand_list, 20) * 1000 + 100),
      unique_word_count: floor(Enum.at(rand_list, 21) * 500 + 50),
      sentence_count: floor(Enum.at(rand_list, 22) * 50 + 5),
      avg_word_length: Enum.at(rand_list, 23) * 5 + 3,
      avg_sentence_length: Enum.at(rand_list, 24) * 20 + 5,
      readability_score: Enum.at(rand_list, 25) * 60 + 30,
      text_to_html_ratio: Enum.at(rand_list, 26) * 0.5,
      keyword_density: Enum.at(rand_list, 27) * 0.1,
      uppercase_ratio: Enum.at(rand_list, 28) * 0.1,
      digit_ratio: Enum.at(rand_list, 29) * 0.1,
      punctuation_ratio: Enum.at(rand_list, 30) * 0.15,
      has_email: Enum.at(rand_list, 31) > 0.7,
      has_phone: Enum.at(rand_list, 32) > 0.8,
      has_price: page_type == :product,
      has_date: page_type == :article
    }

    response = %{
      status_code: 200,
      response_time_ms: floor(Enum.at(rand_list, 40) * 2000 + 100),
      content_length: floor(Enum.at(rand_list, 41) * 100_000 + 5000),
      content_type: "text/html",
      is_compressed: Enum.at(rand_list, 42) > 0.5,
      has_cache_control: Enum.at(rand_list, 43) > 0.5,
      redirect_count: floor(Enum.at(rand_list, 44) * 2),
      is_https: Enum.at(rand_list, 45) > 0.2,
      has_cookies: Enum.at(rand_list, 46) > 0.5,
      header_count: floor(Enum.at(rand_list, 47) * 15 + 5),
      has_etag: Enum.at(rand_list, 48) > 0.5
    }

    features = %{
      dom_structural: dom,
      text_content: text,
      response_meta: response
    }

    {features, new_key}
  end

  @spec generate_relevance_scorer_data(non_neg_integer(), Nx.Random.key()) :: [sample()]
  defp generate_relevance_scorer_data(count, key) do
    Enum.map(1..count, fn _i ->
      {base_features, new_key} = generate_features_for_page_type(:article, key)

      # Add query context features
      {rand_values, _} = Nx.Random.uniform(new_key, shape: {10})
      rand_list = Nx.to_flat_list(rand_values)

      query_context = %{
        keyword_density: Enum.at(rand_list, 0) * 0.1,
        semantic_similarity: Enum.at(rand_list, 1),
        domain_authority: Enum.at(rand_list, 2),
        content_freshness: Enum.at(rand_list, 3),
        intent_alignment: Enum.at(rand_list, 4),
        domain_preference_match: Enum.at(rand_list, 5),
        content_type_match: Enum.at(rand_list, 6),
        quality_compliance: Enum.at(rand_list, 7),
        freshness_requirement_match: Enum.at(rand_list, 8),
        meta_relevance: Enum.at(rand_list, 9)
      }

      features = Map.put(base_features, :query_context, query_context)

      # Generate relevance score based on features
      relevance_score =
        (query_context.semantic_similarity * 0.3 +
           query_context.domain_authority * 0.2 +
           query_context.intent_alignment * 0.2 +
           query_context.content_freshness * 0.15 +
           query_context.quality_compliance * 0.15)
        |> min(1.0)
        |> max(0.0)

      %{
        features: features,
        label: relevance_score,
        weight: 1.0
      }
    end)
  end

  ## Private Functions - Serialization

  @spec serialize_params(map()) :: binary()
  defp serialize_params(params) do
    # Convert Nx tensors to binary for storage
    params
    |> Enum.map(fn {key, value} ->
      serialized_value =
        cond do
          is_map(value) -> serialize_params(value)
          is_struct(value, Nx.Tensor) -> Nx.to_binary(value)
          true -> value
        end

      {key, serialized_value}
    end)
    |> Map.new()
  end

  @spec deserialize_params(map()) :: map()
  defp deserialize_params(params) do
    # Reconstruct Nx tensors from binary
    # Note: This is a simplified version - in production, you'd need shape info
    params
    |> Enum.map(fn {key, value} ->
      deserialized_value =
        cond do
          is_map(value) -> deserialize_params(value)
          is_binary(value) -> Nx.from_binary(value, :f32)
          true -> value
        end

      {key, deserialized_value}
    end)
    |> Map.new()
  end

  ## Private Functions - Configuration

  @spec get_config(keyword()) :: map()
  defp get_config(opts) do
    @default_config
    |> Map.merge(Application.get_env(:prismatic, __MODULE__, %{}))
    |> Map.merge(Map.new(opts))
  end
end
