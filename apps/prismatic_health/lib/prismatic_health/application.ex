defmodule PrismaticHealth.Application do
  @moduledoc """
  Universal Health Check System - OTP Application

  Starts the health check system as a supervised application with automatic
  core checker registration and fault-tolerant monitoring.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Main health check GenStatem
      {PrismaticHealth, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticHealth.Supervisor]
    Supervisor.start_link(children, opts)
  end
end