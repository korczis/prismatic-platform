defmodule AppAiDriftWeb.FallbackController do
  @moduledoc """
  Fallback controller for handling errors in API endpoints.
  """

  use AppAiDriftWeb, :controller

  def call(conn, {:error, :not_found}) do
    conn
    |> put_status(:not_found)
    |> put_view(json: %{error: "Resource not found"})
  end

  def call(conn, {:error, reason}) do
    conn
    |> put_status(:bad_request)
    |> put_view(json: %{error: reason})
  end
end
