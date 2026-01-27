defmodule SparklineWeb.Plugs.JwtAuth do
  @moduledoc """
  JWT authentication plug for API endpoints.
  """
  use Guardian.Plug.Pipeline,
    otp_app: :sparkline,
    error_handler: SparklineWeb.AuthErrorHandler,
    module: Sparkline.Auth.Guardian

  plug Guardian.Plug.VerifyHeader, scheme: "Bearer"
  plug Guardian.Plug.EnsureAuthenticated
  plug Guardian.Plug.LoadResource
end
