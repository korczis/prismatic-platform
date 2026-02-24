defmodule AiDrift.Application do
  @moduledoc """
  OTP Application for AI Drift Calibrated Decision Layer.

  Starts a minimal supervision tree. The core pipeline is stateless
  and does not require any running processes. The application entry
  point exists for OTP compliance and optional future ETS caching.
  """

  use Application

  @impl true
  @spec start(Application.start_type(), term()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    children = [
      AiDrift.Repo
    ]

    opts = [strategy: :one_for_one, name: AiDrift.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
