defmodule PrismaticPropertyIntelligence.ML.ValuationModel do
  @moduledoc """
  Neural network model for property valuation using Axon.

  Features:
  - Multi-layer perceptron for regression
  - Trained on ČÚZK historical data
  - Location, area, and market indicators as inputs
  - Estimated market price as output

  ## Architecture

      Input Layer (n features)
           ↓
      Dense(128) + ReLU
           ↓
      Dropout(0.2)
           ↓
      Dense(64) + ReLU
           ↓
      Dropout(0.2)
           ↓
      Dense(32) + ReLU
           ↓
      Dense(1) [Output: Price]

  ## Example

      iex> features = %{
      ...>   area: 85.5,
      ...>   location_score: 0.75,
      ...>   market_trend: 1.05,
      ...>   year_built: 2015
      ...> }
      iex> {:ok, price} = ValuationModel.predict(features)
      {:ok, 4_250_000}
  """

  require Axon

  @input_features 20
  @hidden_layer_1 128
  @hidden_layer_2 64
  @hidden_layer_3 32
  @dropout_rate 0.2

  @doc """
  Build the valuation model architecture.
  """
  @spec build_model() :: term()
  def build_model do
    Axon.input("features", shape: {nil, @input_features})
    |> Axon.dense(@hidden_layer_1, activation: :relu, name: "dense_1")
    |> Axon.dropout(rate: @dropout_rate, name: "dropout_1")
    |> Axon.dense(@hidden_layer_2, activation: :relu, name: "dense_2")
    |> Axon.dropout(rate: @dropout_rate, name: "dropout_2")
    |> Axon.dense(@hidden_layer_3, activation: :relu, name: "dense_3")
    |> Axon.dense(1, activation: :linear, name: "output")
  end

  @doc """
  Initialize model with random weights.
  """
  @spec init_model() :: term()
  def init_model do
    model = build_model()
    template = Nx.template({1, @input_features}, :f32)

    {init_fn, _predict_fn} = Axon.build(model)
    params = init_fn.(template, %{})

    {model, params}
  end

  @doc """
  Predict property valuation from features.

  ## Parameters
    - features: Map or tensor of property features
    - params: Model parameters

  ## Returns
    - {:ok, predicted_price} on success
    - {:error, reason} on failure
  """
  @spec predict(term(), term()) :: term()
  def predict(features, params) when is_map(features) do
    with {:ok, feature_tensor} <- prepare_features(features),
         {:ok, prediction} <- predict_with_model(feature_tensor, params) do
      {:ok, Nx.to_number(prediction)}
    end
  end

  @spec predict(term(), term()) :: term()
  def predict(feature_tensor, params) when is_struct(feature_tensor, Nx.Tensor) do
    predict_with_model(feature_tensor, params)
  end

  @doc """
  Batch prediction for multiple properties.
  """
  @spec predict_batch(term(), term()) :: term()
  def predict_batch(feature_list, params) when is_list(feature_list) do
    feature_tensors =
      feature_list
      |> Enum.map(fn features ->
        case prepare_features(features) do
          {:ok, tensor} -> tensor
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    if feature_tensors != [] do
      batch_tensor = Nx.stack(feature_tensors)

      case predict_with_model(batch_tensor, params) do
        {:ok, predictions} ->
          results =
            predictions
            |> Nx.to_flat_list()
            |> Enum.map(&round/1)

          {:ok, results}

        error ->
          error
      end
    else
      {:error, :invalid_features}
    end
  end

  @doc """
  Train the model on provided dataset.

  ## Parameters
    - training_data: List of {features, price} tuples
    - options: Training configuration

  ## Returns
    - {:ok, trained_params} on success
  """
  @spec train(term(), term()) :: term()
  def train(training_data, options \\ []) do
    epochs = Keyword.get(options, :epochs, 100)
    batch_size = Keyword.get(options, :batch_size, 32)
    learning_rate = Keyword.get(options, :learning_rate, 0.001)

    {model, params} = init_model()

    # Prepare training data
    {x_train, y_train} = prepare_training_data(training_data)

    # Training loop
    optimizer = Polaris.Optimizers.adam(learning_rate: learning_rate)

    loss_fn = fn y_true, y_pred ->
      # Mean Squared Error
      Nx.mean(Nx.pow(Nx.subtract(y_true, y_pred), 2))
    end

    trained_model_state =
      model
      |> Axon.Loop.trainer(loss_fn, optimizer)
      |> Axon.Loop.metric(:mean_absolute_error)
      |> Axon.Loop.run(
        Stream.zip(x_train, y_train) |> Enum.chunk_every(batch_size),
        params,
        epochs: epochs,
        compiler: EXLA
      )

    {:ok, trained_model_state}
  end

  @doc """
  Save model parameters to disk.
  """
  @spec save_model(term(), term()) :: term()
  def save_model(params, path) do
    binary = :erlang.term_to_binary(params)
    File.write(path, binary)
  end

  @doc """
  Load model parameters from disk.
  """
  @spec load_model(term()) :: term()
  def load_model(path) do
    with {:ok, binary} <- File.read(path) do
      params = :erlang.binary_to_term(binary, [:safe])
      {:ok, params}
    end
  end

  # Private functions

  defp predict_with_model(features, params) do
    model = build_model()
    {_init_fn, predict_fn} = Axon.build(model)
    predict_fn.(params, features)
  end

  defp prepare_features(features) when is_map(features) do
    # Extract and normalize features
    feature_vector = [
      # Property characteristics
      normalize_area(Map.get(features, :area, 0)),
      normalize_year(Map.get(features, :year_built, 2000)),
      encode_property_type(Map.get(features, :type, :apartment)),
      Map.get(features, :num_rooms, 2),
      Map.get(features, :floor, 1),
      Map.get(features, :has_elevator) |> encode_boolean(),
      Map.get(features, :has_parking) |> encode_boolean(),
      Map.get(features, :has_balcony) |> encode_boolean(),
      Map.get(features, :has_cellar) |> encode_boolean(),

      # Location features
      Map.get(features, :location_score, 0.5),
      Map.get(features, :distance_to_center, 5.0),
      Map.get(features, :public_transport_score, 0.5),

      # Market indicators
      Map.get(features, :market_trend, 1.0),
      Map.get(features, :neighborhood_avg_price) || 50_000,
      Map.get(features, :price_per_sqm_avg) || 50_000,

      # Economic indicators
      Map.get(features, :gdp_growth, 0.03),
      Map.get(features, :interest_rate, 0.05),
      Map.get(features, :inflation_rate, 0.02),

      # Additional features
      Map.get(features, :building_condition, 3),
      Map.get(features, :energy_efficiency, 3)
    ]

    tensor =
      feature_vector
      |> Enum.map(&to_float/1)
      |> Nx.tensor(type: :f32)
      |> Nx.reshape({1, @input_features})

    {:ok, tensor}
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp prepare_training_data(training_data) do
    {features, labels} =
      Enum.reduce(training_data, {[], []}, fn {feature_map, price}, {feat_acc, label_acc} ->
        case prepare_features(feature_map) do
          {:ok, feature_tensor} ->
            {[feature_tensor | feat_acc], [price | label_acc]}

          _ ->
            {feat_acc, label_acc}
        end
      end)

    x_train = features |> Enum.reverse() |> Nx.concatenate()
    y_train = labels |> Enum.reverse() |> Nx.tensor(type: :f32) |> Nx.reshape({:auto, 1})

    {x_train, y_train}
  end

  # Feature normalization helpers

  defp normalize_area(area) when is_number(area) do
    # Normalize to 0-1 range (assume max 500 sqm)
    min(area / 500.0, 1.0)
  end

  defp normalize_area(_), do: 0.5

  defp normalize_year(year) when is_number(year) do
    # Normalize building age
    current_year = DateTime.utc_now() |> DateTime.truncate(:second) |> Map.get(:year)
    age = current_year - year
    max(0.0, 1.0 - age / 100.0)
  end

  defp normalize_year(_), do: 0.5

  defp encode_property_type(:apartment), do: 0.0
  defp encode_property_type(:house), do: 1.0
  defp encode_property_type(:commercial), do: 2.0
  defp encode_property_type(:land), do: 3.0
  defp encode_property_type(_), do: 0.0

  defp encode_boolean(true), do: 1.0
  defp encode_boolean(false), do: 0.0
  defp encode_boolean(nil), do: 0.0
  defp encode_boolean(_), do: 0.0

  defp to_float(val) when is_float(val), do: val
  defp to_float(val) when is_integer(val), do: val * 1.0
  defp to_float(val) when is_boolean(val), do: if(val, do: 1.0, else: 0.0)
  defp to_float(nil), do: 0.0
  defp to_float(_), do: 0.0
end
