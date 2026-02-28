defmodule PrismaticTraits.Application do
  @moduledoc """
  OTP Application for the PrismaticTraits system.

  This module starts the supervision tree for the trait management system,
  providing runtime coordination for trait behaviors, registries, and protocols.

  ## Examples

      # Application is automatically started via OTP
      iex> :application.get_application(PrismaticTraits.Application)
      {:ok, :prismatic_traits}

      # Check supervisor status
      iex> Supervisor.which_children(PrismaticTraits.Supervisor)
      []

  ## Architecture

  The application follows OTP principles with a supervisor managing
  trait-related processes in a fault-tolerant manner.
  """

  use Application

  @impl true
  @doc """
  Starts the PrismaticTraits application.

  Initializes the supervision tree for trait management processes.

  ## Parameters

    * `_type` - Application start type (typically `:normal`)
    * `_args` - Application start arguments

  ## Returns

    * `{:ok, pid}` - Success with supervisor PID
    * `{:error, reason}` - Failure reason

  ## Examples

      iex> {:ok, pid} = PrismaticTraits.Application.start(:normal, [])
      iex> Process.alive?(pid)
      true

  """
  @spec start(Application.start_type(), term()) ::
          {:ok, pid()} | {:error, {:already_started, pid()} | term()}
  def start(_type, _args) do
    children = [
      # Starts a worker by calling: PrismaticTraits.Worker.start_link(arg)
      # {PrismaticTraits.Worker, arg}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticTraits.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
