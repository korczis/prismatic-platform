defmodule PrismaticDarkWeb.SyntheticController do
  @moduledoc """
  Controller for synthetic data generation API endpoints.
  EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE
  """
  use PrismaticDarkWeb, :controller

  def generate(conn, _params) do
    dataset_id = UUID.uuid4()
    json(conn, %{
      dataset_id: dataset_id,
      status: "generated",
      message: "Synthetic educational data generated"
    })
  end

  def show(conn, %{"dataset_id" => dataset_id}) do
    json(conn, %{
      dataset_id: dataset_id,
      status: "available",
      data_type: "synthetic_educational",
      message: "Synthetic dataset available"
    })
  end
end
