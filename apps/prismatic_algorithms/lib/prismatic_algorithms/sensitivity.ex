defmodule PrismaticAlgorithms.Sensitivity do
  @moduledoc """
  Sensitivity analysis algorithms for understanding model behavior.
  """

  alias PrismaticAlgorithms.Core.Validate

  @doc """
  Finite difference sensitivity analysis.

  Computes the sensitivity of a model function with respect to input features
  using finite differences approximation.

  ## Parameters

  - `model_fn` - Function that takes input and returns scalar output
  - `input` - Input point for sensitivity analysis [n_features]
  - `opts` - Options:
    - `:epsilon` - Perturbation size (default: 1e-5)
    - `:method` - :forward, :backward, or :central (default: :central)

  """
  @spec finite_diff_sensitivity(function(), Nx.t(), keyword()) ::
          {:ok, Nx.t()} | {:error, String.t()}
  def finite_diff_sensitivity(model_fn, input, opts \\ []) do
    with {:ok, input} <- Validate.tensor(input),
         {:ok, input} <- Validate.tensor_finite(input) do
      epsilon = Keyword.get(opts, :epsilon, 1.0e-5)
      method = Keyword.get(opts, :method, :central)

      try do
        sensitivity = compute_finite_diff_sensitivity(model_fn, input, epsilon, method)
        {:ok, sensitivity}
      rescue
        e -> {:error, "Sensitivity computation failed: #{Exception.message(e)}"}
      end
    end
  end

  # Placeholder implementation - replace with full finite difference computation
  defp compute_finite_diff_sensitivity(model_fn, input, epsilon, method) do
    _n_features = Nx.axis_size(input, 0)
    input_list = Nx.to_list(input)

    sensitivities = Enum.with_index(input_list)
                   |> Enum.map(fn {_val, idx} ->
      case method do
        :forward ->
          perturbed = List.replace_at(input_list, idx, Enum.at(input_list, idx) + epsilon)
          perturbed_tensor = Nx.tensor(perturbed)
          original_output = model_fn.(input)
          perturbed_output = model_fn.(perturbed_tensor)
          (perturbed_output - original_output) / epsilon

        :central ->
          forward_perturbed = List.replace_at(input_list, idx, Enum.at(input_list, idx) + epsilon)
          backward_perturbed = List.replace_at(input_list, idx, Enum.at(input_list, idx) - epsilon)
          forward_tensor = Nx.tensor(forward_perturbed)
          backward_tensor = Nx.tensor(backward_perturbed)
          forward_output = model_fn.(forward_tensor)
          backward_output = model_fn.(backward_tensor)
          (forward_output - backward_output) / (2 * epsilon)
      end
    end)

    Nx.tensor(sensitivities)
  end
end
