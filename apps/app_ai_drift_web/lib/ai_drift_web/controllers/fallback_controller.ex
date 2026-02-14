defmodule AppAiDriftWeb.FallbackController do
  @moduledoc """
  Fallback controller for handling errors in API endpoints.

  Uses the unified ErrorJSON module to ensure consistent error responses
  across all AI Drift controllers.
  """

  use AppAiDriftWeb, :controller

  alias AppAiDriftWeb.ErrorJSON

  def call(conn, {:error, reason}) do
    ErrorJSON.render_error(conn, reason)
  end
end
