defmodule PrismaticDetectionEngine.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
<<<<<<< HEAD
    # Setup telemetry handlers for Detection Engine monitoring
    PrismaticDetectionEngine.Telemetry.setup_handlers()

=======
>>>>>>> gh/main
    # Setup telemetry handlers for Detection Engine monitoring
    PrismaticDetectionEngine.Telemetry.setup_handlers()

    children = [
