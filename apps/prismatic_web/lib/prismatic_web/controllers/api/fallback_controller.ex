defmodule PrismaticWeb.API.FallbackController do
  @moduledoc """
  Translates controller action results into valid HTTP responses.

  Handles common error cases:
  - Ecto changesets (validation errors)
  - Not found errors
  - Unauthorized access
  - Other error tuples
  """
  use PrismaticWeb, :controller

  alias PrismaticWeb.API.ErrorJSON

  @doc """
  Handles various error types and translates them to HTTP responses.

  Supported error types:
  - Ecto changeset errors (422 unprocessable entity)
  - Not found errors (404)
  - Unauthorized errors (401)
  - Forbidden errors (403)
  - Generic error messages (400 bad request)
  """
  @spec call(term(), term(), term()) :: term()
  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    conn
    |> put_status(:unprocessable_entity)
    |> put_view(json: ErrorJSON)
    |> render(:error, changeset: changeset)
  end

  @spec call(term(), term(), term()) :: term()
  def call(conn, {:error, :not_found}) do
    conn
    |> put_status(:not_found)
    |> put_view(json: ErrorJSON)
    |> render(:"404")
  end

  @spec call(term(), term(), term()) :: term()
  def call(conn, {:error, :unauthorized}) do
    conn
    |> put_status(:unauthorized)
    |> put_view(json: ErrorJSON)
    |> render(:"401")
  end

  @spec call(term(), term(), term()) :: term()
  def call(conn, {:error, :forbidden}) do
    conn
    |> put_status(:forbidden)
    |> put_view(json: ErrorJSON)
    |> render(:"403")
  end

  @spec call(term(), term(), term()) :: term()
  def call(conn, {:error, message}) when is_binary(message) do
    conn
    |> put_status(:bad_request)
    |> put_view(json: ErrorJSON)
    |> render(:error, message: message)
  end
end
