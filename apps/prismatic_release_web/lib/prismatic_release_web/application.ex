defmodule PrismaticReleaseWeb.Application do
  @moduledoc """
  OTP Application for the release management web interface.

  This is a library application providing LiveView modules for
  release management. Mount the LiveView pages in your main
  PrismaticWeb router.
  """
  use Application

  @impl true
  def start(_type, _args) do
    children = []
    opts = [strategy: :one_for_one, name: PrismaticReleaseWeb.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
