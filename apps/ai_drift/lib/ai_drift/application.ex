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
    children =
      if repo_configured?() do
        [AiDrift.Repo]
      else
        []
      end

    opts = [strategy: :one_for_one, name: AiDrift.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @spec repo_configured?() :: boolean()
  defp repo_configured? do
    config = Application.get_env(:ai_drift, AiDrift.Repo, [])
    Keyword.has_key?(config, :database) or Keyword.has_key?(config, :url)
  end
end
