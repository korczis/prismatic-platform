defmodule Sparkline.Application do
  @moduledoc """
  Placeholder OTP Application for Sparkline.

  This is a temporary placeholder that will be replaced with the actual
  application module from /sparkline/lib/sparkline/application.ex in Phase 2.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = []

    opts = [strategy: :one_for_one, name: Sparkline.Supervisor]
    Supervisor.start_link(children, opts)
  end
end