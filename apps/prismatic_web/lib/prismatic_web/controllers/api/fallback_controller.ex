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

  @doc """
  Handles Ecto changeset errors.
  """
  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    conn
    |> put_status(:unprocessable_entity)
    |> put_view(json: PrismaticWeb.API.ErrorJSON)
    |> render(:error, changeset: changeset)
  end

  @doc """
  Handles not found errors.
  """
  def call(conn, {:error, :not_found}) do
    conn
    |> put_status(:not_found)
    |> put_view(json: PrismaticWeb.API.ErrorJSON)
    |> render(:"404")
  end

  @doc """
  Handles unauthorized errors.
  """
  def call(conn, {:error, :unauthorized}) do
    conn
    |> put_status(:unauthorized)
    |> put_view(json: PrismaticWeb.API.ErrorJSON)
    |> render(:"401")
  end

  @doc """
  Handles forbidden errors.
  """
  def call(conn, {:error, :forbidden}) do
    conn
    |> put_status(:forbidden)
    |> put_view(json: PrismaticWeb.API.ErrorJSON)
    |> render(:"403")
  end

  @doc """
  Handles generic error messages.
  """
  def call(conn, {:error, message}) when is_binary(message) do
    conn
    |> put_status(:bad_request)
    |> put_view(json: PrismaticWeb.API.ErrorJSON)
    |> render(:error, message: message)
  end
end
