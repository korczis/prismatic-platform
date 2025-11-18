defmodule PrismaticWeb.FallbackController do
  @moduledoc """
  Translates controller action results into valid `Plug.Conn` responses.

  See `Phoenix.Controller.action_fallback/1` for more details.
  """
  use PrismaticWeb, :controller

  # This clause handles errors returned by Ecto's insert/update/delete.
  @spec call(term(), term(), term()) :: term()
  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    conn
    |> put_status(:unprocessable_entity)
    |> put_view(json: PrismaticWeb.ChangesetJSON)
    |> render(:error, changeset: changeset)
  end

  # This clause is an example of how to handle resources that cannot be found.
  @spec call(term(), term(), term()) :: term()
  def call(conn, {:error, :not_found}) do
    conn
    |> put_status(:not_found)
    |> put_view(html: PrismaticWeb.ErrorHTML, json: PrismaticWeb.ErrorJSON)
    |> render(:"404")
  end

  # Handle unauthorized access
  @spec call(term(), term(), term()) :: term()
  def call(conn, {:error, :unauthorized}) do
    conn
    |> put_status(:unauthorized)
    |> put_view(html: PrismaticWeb.ErrorHTML, json: PrismaticWeb.ErrorJSON)
    |> render(:"401")
  end

  # Handle forbidden access
  @spec call(term(), term(), term()) :: term()
  def call(conn, {:error, :forbidden}) do
    conn
    |> put_status(:forbidden)
    |> put_view(html: PrismaticWeb.ErrorHTML, json: PrismaticWeb.ErrorJSON)
    |> render(:"403")
  end

  # Handle bad request
  @spec call(term(), term(), term()) :: term()
  def call(conn, {:error, :bad_request}) do
    conn
    |> put_status(:bad_request)
    |> put_view(html: PrismaticWeb.ErrorHTML, json: PrismaticWeb.ErrorJSON)
    |> render(:"400")
  end

  # Handle internal server errors
  @spec call(term(), term(), term()) :: term()
  def call(conn, {:error, reason}) when is_atom(reason) do
    conn
    |> put_status(:internal_server_error)
    |> put_view(html: PrismaticWeb.ErrorHTML, json: PrismaticWeb.ErrorJSON)
    |> render(:"500")
  end

  # Handle any other error format
  @spec call(term(), term(), term()) :: term()
  def call(conn, {:error, _reason}) do
    conn
    |> put_status(:internal_server_error)
    |> put_view(html: PrismaticWeb.ErrorHTML, json: PrismaticWeb.ErrorJSON)
    |> render(:"500")
  end
end
