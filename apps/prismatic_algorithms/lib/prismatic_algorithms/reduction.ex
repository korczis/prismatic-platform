defmodule PrismaticAlgorithms.Reduction do
  @moduledoc """
  Dimensionality reduction algorithms.
  """

  alias PrismaticAlgorithms.Backend
  alias PrismaticAlgorithms.Core.Validate

  @doc """
  Truncated SVD for dimensionality reduction.

  Computes the top k singular vectors and values.

  ## Parameters

  - `matrix` - Input matrix [m, n]
  - `k` - Number of components to keep (must be <= min(m, n))

  ## Returns

  `{:ok, %{u: u_k, s: s_k, vt: vt_k}}` where:
  - `u_k` - Left singular vectors [m, k]
  - `s_k` - Singular values [k]
  - `vt_k` - Right singular vectors transposed [k, n]

  """
  @spec svd_truncated(Nx.t(), pos_integer()) ::
          {:ok, %{u: Nx.t(), s: Nx.t(), vt: Nx.t()}} | {:error, String.t()}
  def svd_truncated(matrix, k) do
    with {:ok, matrix} <- Validate.tensor(matrix),
         {:ok, matrix} <- Validate.tensor_rank(matrix, 2),
         {:ok, matrix} <- Validate.tensor_finite(matrix),
         {:ok, k} <- Validate.positive_integer(k) do
      {m, n} = Nx.shape(matrix)
      max_k = min(m, n)

      if k <= max_k do
        try do
          {u, s, vt} = Backend.svd(matrix)

          # Truncate to k components
          u_k = u[[0..-1//1, 0..(k - 1)]]
          s_k = s[0..(k - 1)]
          vt_k = vt[[0..(k - 1), 0..-1//1]]

          {:ok, %{u: u_k, s: s_k, vt: vt_k}}
        rescue
          e -> {:error, "SVD computation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "k (#{k}) must be <= min(m, n) = #{max_k}"}
      end
    end
  end

  @doc """
  Principal Component Analysis (PCA) dimensionality reduction.

  ## Parameters

  - `data` - Input data matrix [n_samples, n_features]
  - `n_components` - Number of principal components to keep
  - `center` - Whether to center the data (default: true)

  ## Returns

  `{:ok, %{transformed: transformed_data, components: components, explained_variance: variance}}`

  """
  @spec pca_reduce(Nx.t(), pos_integer(), keyword()) ::
          {:ok, %{transformed: Nx.t(), components: Nx.t(), explained_variance: Nx.t()}}
          | {:error, String.t()}
  def pca_reduce(data, n_components, opts \\ []) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_rank(data, 2),
         {:ok, data} <- Validate.tensor_finite(data),
         {:ok, n_components} <- Validate.positive_integer(n_components) do
      {n_samples, n_features} = Nx.shape(data)

      if n_components <= min(n_samples, n_features) do
        center = Keyword.get(opts, :center, true)

        try do
          # Center the data if requested
          centered_data =
            if center do
              mean = Nx.mean(data, axes: [0], keep_axes: true)
              Nx.subtract(data, mean)
            else
              data
            end

          # Compute covariance matrix
          # For numerical stability, we use SVD on the data matrix directly
          # instead of computing the covariance matrix explicitly

          # Scale by sqrt(n_samples - 1) for proper covariance computation
          scale = :math.sqrt(n_samples - 1)
          scaled_data = Nx.divide(centered_data, scale)

          # SVD of scaled data
          {_u, s, vt} = Backend.svd(scaled_data)

          # Principal components are the right singular vectors
          components = Nx.transpose(vt)[[0..-1//1, 0..(n_components - 1)]]

          # Transform data to PC space
          transformed = Nx.dot(centered_data, components)

          # Explained variance is the squared singular values
          # divided by (n_samples - 1)
          total_var = Nx.sum(Nx.pow(s, 2))
          explained_var = s[0..(n_components - 1)]
          explained_var = Nx.pow(explained_var, 2)
          explained_var_ratio = Nx.divide(explained_var, total_var)

          {:ok, %{
            transformed: transformed,
            components: components,
            explained_variance: explained_var_ratio
          }}
        rescue
          e -> {:error, "PCA computation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "n_components (#{n_components}) must be <= min(n_samples, n_features) = #{min(n_samples, n_features)}"}
      end
    end
  end

  @doc """
  Apply pre-computed PCA transformation to new data.

  ## Parameters

  - `data` - New data to transform [n_samples, n_features]
  - `components` - PCA components from previous fit [n_features, n_components]
  - `mean` - Mean vector from training data (optional, for centering)

  """
  @spec pca_transform(Nx.t(), Nx.t(), Nx.t() | nil) :: {:ok, Nx.t()} | {:error, String.t()}
  def pca_transform(data, components, mean \\ nil) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_rank(data, 2),
         {:ok, data} <- Validate.tensor_finite(data),
         {:ok, components} <- Validate.tensor(components),
         {:ok, components} <- Validate.tensor_rank(components, 2),
         {:ok, components} <- Validate.tensor_finite(components) do
      {_n_samples, n_features} = Nx.shape(data)
      {comp_features, _n_components} = Nx.shape(components)

      if n_features == comp_features do
        try do
          # Center the data if mean is provided
          centered_data =
            if mean do
              with {:ok, mean} <- Validate.tensor(mean),
                   {:ok, mean} <- Validate.tensor_finite(mean) do
                Nx.subtract(data, mean)
              else
                _ -> {:error, "Invalid mean vector"}
              end
            else
              data
            end

          case centered_data do
            {:error, reason} -> {:error, reason}
            centered ->
              transformed = Nx.dot(centered, components)
              {:ok, transformed}
          end
        rescue
          e -> {:error, "PCA transformation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Data features (#{n_features}) must match component features (#{comp_features})"}
      end
    end
  end

  @doc """
  Compute explained variance ratio for PCA components.

  ## Parameters

  - `singular_values` - Singular values from SVD [k]
  - `n_samples` - Number of samples used in original data

  """
  @spec explained_variance_ratio(Nx.t(), pos_integer()) :: {:ok, Nx.t()} | {:error, String.t()}
  def explained_variance_ratio(singular_values, n_samples) do
    with {:ok, s} <- Validate.tensor(singular_values),
         {:ok, s} <- Validate.tensor_rank(s, 1),
         {:ok, s} <- Validate.tensor_finite(s),
         {:ok, n_samples} <- Validate.positive_integer(n_samples) do
      try do
        # Variance = s^2 / (n_samples - 1)
        variance = Nx.divide(Nx.pow(s, 2), n_samples - 1)
        total_variance = Nx.sum(variance)
        ratio = Nx.divide(variance, total_variance)
        {:ok, ratio}
      rescue
        e -> {:error, "Explained variance ratio computation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Reconstruct data from PCA components.

  ## Parameters

  - `transformed_data` - Data in PC space [n_samples, n_components]
  - `components` - PCA components [n_features, n_components]
  - `mean` - Original data mean (optional, for de-centering)

  """
  @spec pca_inverse_transform(Nx.t(), Nx.t(), Nx.t() | nil) :: {:ok, Nx.t()} | {:error, String.t()}
  def pca_inverse_transform(transformed_data, components, mean \\ nil) do
    with {:ok, transformed} <- Validate.tensor(transformed_data),
         {:ok, transformed} <- Validate.tensor_rank(transformed, 2),
         {:ok, transformed} <- Validate.tensor_finite(transformed),
         {:ok, components} <- Validate.tensor(components),
         {:ok, components} <- Validate.tensor_rank(components, 2),
         {:ok, components} <- Validate.tensor_finite(components) do
      {_n_samples, n_components_trans} = Nx.shape(transformed)
      {_n_features, n_components_comp} = Nx.shape(components)

      if n_components_trans == n_components_comp do
        try do
          # Inverse transform: X_reconstructed = X_transformed @ components.T
          reconstructed = Nx.dot(transformed, Nx.transpose(components))

          # Add back the mean if provided
          final_data =
            if mean do
              with {:ok, mean} <- Validate.tensor(mean),
                   {:ok, mean} <- Validate.tensor_finite(mean) do
                Nx.add(reconstructed, mean)
              else
                _ -> {:error, "Invalid mean vector"}
              end
            else
              reconstructed
            end

          case final_data do
            {:error, reason} -> {:error, reason}
            result -> {:ok, result}
          end
        rescue
          e -> {:error, "PCA inverse transformation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Component dimensions must match: #{n_components_trans} vs #{n_components_comp}"}
      end
    end
  end
end
