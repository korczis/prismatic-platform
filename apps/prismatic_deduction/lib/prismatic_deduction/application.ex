defmodule PrismaticDeduction.Application do
  @moduledoc """
  OTP Application for Prismatic Deduction.

  Starts the supervision tree including:
  - Storage system initialization
  - Blackboard adapter for cross-agent communication
  - Default deduction server (optional)
  """

  use Application

  @impl true
  def start(_type, _args) do
    # Initialize storage system
    PrismaticDeduction.Storage.init()

    children = [
      # Blackboard adapter for cross-platform integration
      {PrismaticDeduction.BlackboardAdapter, []}
    ]

    # Optionally add default deduction server if configured
    children =
      if Application.get_env(:prismatic_deduction, :start_default_server, false) do
        children ++
          [
            {PrismaticDeduction.Server,
             [
               name: PrismaticDeduction.DefaultServer,
               auto_persist: Application.get_env(:prismatic_deduction, :auto_persist, false)
             ]}
          ]
      else
        children
      end

    opts = [strategy: :one_for_one, name: PrismaticDeduction.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
