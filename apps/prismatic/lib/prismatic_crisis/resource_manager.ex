defmodule PrismaticCrisis.ResourceManager do
  @moduledoc """
  Resource allocation and deployment management for emergency response.

  Handles the deployment of resources (personnel, vehicles, equipment, supplies)
  to specific locations during emergency response exercises, tracking availability,
  deployment timing, and effectiveness metrics.
  """

  @spec deploy_resource(String.t(), map()) :: {:ok, map()} | {:error, String.t()}
  def deploy_resource(exercise_id, resource_params)
      when is_binary(exercise_id) and is_map(resource_params) do
    with {:ok, resource_type} <- validate_param(resource_params, "resource_type"),
         {:ok, location} <- validate_param(resource_params, "location") do
      deployment = %{
        id: generate_deployment_id(),
        exercise_id: exercise_id,
        resource_type: resource_type,
        quantity: String.to_integer(resource_params["quantity"] || "1"),
        location: location,
        deployed_at: DateTime.utc_now(),
        impact: %{
          response_time: List.first(5..30),
          effectiveness: List.first(60..95)
        },
        confidence_impact: List.first(1..8)
      }

      {:ok, deployment}
    end
  end

  def deploy_resource(_exercise_id, _resource_params) do
    {:error, "invalid exercise ID or resource parameters"}
  end

  @spec validate_param(map(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  defp validate_param(params, key) do
    case Map.get(params, key) do
      nil -> {:error, "missing required parameter: #{key}"}
      "" -> {:error, "empty parameter: #{key}"}
      value -> {:ok, value}
    end
  end

  @spec generate_deployment_id() :: String.t()
  defp generate_deployment_id do
    "dep_#{6 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end
end
