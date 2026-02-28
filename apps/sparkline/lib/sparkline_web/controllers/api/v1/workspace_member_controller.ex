defmodule SparklineWeb.Api.V1.WorkspaceMemberController do
  @moduledoc """
  Controller for workspace member management.
  """
  use SparklineWeb, :controller
  alias SparklineWeb.JsonUtils

  action_fallback SparklineWeb.FallbackController

  def index(conn, _params) do
    JsonUtils.safe_json(conn, %{data: []})
  end

  def show(conn, %{"id" => _id}) do
    JsonUtils.safe_json(conn, %{data: %{}})
  end

  def create(conn, _params) do
    conn
    |> put_status(:created)
    |> JsonUtils.safe_json(%{data: %{}})
  end

  def update(conn, _params) do
    JsonUtils.safe_json(conn, %{data: %{}})
  end

  def delete(conn, _params) do
    send_resp(conn, :no_content, "")
  end
end
