defmodule PrismaticAlgorithms.Reduction.PCA do
  @moduledoc """
  Principal Component Analysis implementation.
  """

  alias PrismaticAlgorithms.Backend
  alias PrismaticAlgorithms.Core.Validate

  defstruct [:components, :mean, :explained_variance_ratio, :singular_values, :n_components]

  @type t :: %__MODULE__{
          components: Nx.t(),
          mean: Nx.t() | nil,
          explained_variance_ratio: Nx.t(),
          singular_values: Nx.t(),
          n_components: pos_integer()
        }

  @doc """
  Fit PCA model to data.

  ## Parameters

  - `data` - Training data [n_samples, n_features]
  - `n_components` - Number of components to keep
  - `opts` - Options:
    - `:center` - Whether to center data (default: true)
    - `:scale` - Whether to scale data (default: false)

  ## Returns

  `{:ok, %PCA{}}` containing fitted model parameters

  """
  @spec fit(Nx.t(), pos_integer(), keyword()) :: {:ok, t()} | {:error, String.t()}
  def fit(data, n_components, opts \\ []) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_rank(data, 2),
         {:ok, data} <- Validate.tensor_finite(data),
         {:ok, n_components} <- Validate.positive_integer(n_components) do
      {n_samples, n_features} = Nx.shape(data)

      if n_components <= min(n_samples, n_features) do
        center = Keyword.get(opts, :center, true)
        scale = Keyword.get(opts, :scale, false)

        try do
          # Preprocessing
          {processed_data, mean} = preprocess_data(data, center, scale)

          # SVD-based PCA
          # For numerical stability, we use SVD on the data matrix directly
          scale_factor = :math.sqrt(max(n_samples - 1, 1))
          scaled_data = Nx.divide(processed_data, scale_factor)

          {_u, s, vt} = Backend.svd(scaled_data)

          # Extract components (right singular vectors)
          components = Nx.transpose(vt)[[0..-1//1, 0..(n_components - 1)]]

          # Explained variance ratio
          total_var = Nx.sum(Nx.pow(s, 2))
          component_var = Nx.pow(s[0..(n_components - 1)], 2)
          explained_var_ratio = Nx.divide(component_var, total_var)

          pca_model = %__MODULE__{
            components: components,
            mean: mean,
            explained_variance_ratio: explained_var_ratio,
            singular_values: s[0..(n_components - 1)],
            n_components: n_components
          }

          {:ok, pca_model}
        rescue
          e -> {:error, "PCA fitting failed: #{Exception.message(e)}"}
        end
      else
        {:error, "n_components (#{n_components}) must be <= min(n_samples, n_features) = #{min(n_samples, n_features)}"}
      end
    end
  end

  @doc """
  Transform data using fitted PCA model.

  ## Parameters

  - `model` - Fitted PCA model
  - `data` - Data to transform [n_samples, n_features]

  """
  @spec transform(t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def transform(%__MODULE__{} = model, data) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_rank(data, 2),
         {:ok, data} <- Validate.tensor_finite(data) do
      {_n_samples, n_features} = Nx.shape(data)
      {comp_features, _n_components} = Nx.shape(model.components)

      if n_features == comp_features do
        try do
          # Apply same preprocessing as during fit
          processed_data =
            if model.mean do
              Nx.subtract(data, model.mean)
            else
              data
            end

          # Project onto principal components
          transformed = Nx.dot(processed_data, model.components)
          {:ok, transformed}
        rescue
          e -> {:error, "PCA transformation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Data features (#{n_features}) must match model features (#{comp_features})"}
      end
    end
  end

  @doc """
  Fit and transform data in one step.

  """
  @spec fit_transform(Nx.t(), pos_integer(), keyword()) :: {:ok, {t(), Nx.t()}} | {:error, String.t()}
  def fit_transform(data, n_components, opts \\ []) do
    with {:ok, model} <- fit(data, n_components, opts),
         {:ok, transformed} <- transform(model, data) do
      {:ok, {model, transformed}}
    end
  end

  @doc """
  Inverse transform data from PCA space back to original space.

  """
  @spec inverse_transform(t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def inverse_transform(%__MODULE__{} = model, transformed_data) do
    with {:ok, transformed} <- Validate.tensor(transformed_data),
         {:ok, transformed} <- Validate.tensor_rank(transformed, 2),
         {:ok, transformed} <- Validate.tensor_finite(transformed) do
      try do
        # Reconstruct in original space
        reconstructed = Nx.dot(transformed, Nx.transpose(model.components))

        # Add back the mean if it was subtracted during fit
        final_data =
          if model.mean do
            Nx.add(reconstructed, model.mean)
          else
            reconstructed
          end

        {:ok, final_data}
      rescue
        e -> {:error, "PCA inverse transformation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Get the cumulative explained variance ratio.

  """
  @spec cumulative_explained_variance(t()) :: Nx.t()
  def cumulative_explained_variance(%__MODULE__{} = model) do
    Nx.cumulative_sum(model.explained_variance_ratio)
  end

  @doc """
  Compute reconstruction error for data.

  Returns the mean squared error between original and reconstructed data.

  """
  @spec reconstruction_error(t(), Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def reconstruction_error(%__MODULE__{} = model, data) do
    with {:ok, transformed} <- transform(model, data),
         {:ok, reconstructed} <- inverse_transform(model, transformed) do
      try do
        error_matrix = Nx.subtract(data, reconstructed)
        mse = error_matrix |> Nx.pow(2) |> Nx.mean() |> Nx.to_number()
        {:ok, mse}
      rescue
        e -> {:error, "Reconstruction error computation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Find optimal number of components based on explained variance threshold.

  ## Parameters

  - `data` - Training data
  - `variance_threshold` - Minimum cumulative explained variance (0.0 to 1.0)
  - `max_components` - Maximum number of components to try

  """
  @spec optimal_components(Nx.t(), number(), pos_integer()) :: {:ok, pos_integer()} | {:error, String.t()}
  def optimal_components(data, variance_threshold, max_components \\ 50) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_rank(data, 2),
         {:ok, variance_threshold} <- Validate.number_range(variance_threshold, 0.0, 1.0),
         {:ok, max_components} <- Validate.positive_integer(max_components) do
      {n_samples, n_features} = Nx.shape(data)
      max_possible = Enum.min([n_samples, n_features, max_components])

      try do
        # Fit with maximum possible components to get all explained variance ratios
        {:ok, full_model} = fit(data, max_possible)
        cumulative_var = cumulative_explained_variance(full_model)

        # Find first component where threshold is exceeded
        cumulative_list = Nx.to_list(cumulative_var)
        optimal_n =
          cumulative_list
          |> Enum.with_index(1)
          |> Enum.find_value(fn {var, idx} ->
            if var >= variance_threshold, do: idx
          end)

        case optimal_n do
          nil -> {:error, "Variance threshold #{variance_threshold} not reachable with #{max_possible} components"}
          n -> {:ok, n}
        end
      rescue
        e -> {:error, "Optimal components search failed: #{Exception.message(e)}"}
      end
    end
  end

  # Helper functions

  defp preprocess_data(data, center, scale) do
    # Center the data
    {processed, mean} =
      if center do
        mean = Nx.mean(data, axes: [0], keep_axes: true)
        centered = Nx.subtract(data, mean)
        {centered, mean}
      else
        {data, nil}
      end

    # Scale the data (unit variance)
    processed =
      if scale do
        std = Nx.standard_deviation(processed, axes: [0], keep_axes: true)
        std_safe = Nx.select(Nx.equal(std, 0), Nx.broadcast(1.0, Nx.shape(std)), std)
        Nx.divide(processed, std_safe)
      else
        processed
      end

    {processed, mean}
  end
end
