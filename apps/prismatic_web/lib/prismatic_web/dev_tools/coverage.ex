defmodule PrismaticWeb.DevTools.Coverage do
  @moduledoc """
  Coverage developer tool — implements `PrismaticWeb.DevTool` behaviour.

  Delegates data access to `Coverage.DataLoader` which reads `.coverdata`
  files via the Erlang `:cover` API.
  """

  use PrismaticWeb.DevTool

  alias PrismaticWeb.DevTools.Coverage.DataLoader

  register_tool(%{
    slug: "coverage",
    title: "Test Coverage",
    icon: "hero-shield-check",
    description: "Line-level test coverage analysis across all umbrella apps",
    route: "/dev/coverage"
  })

  @impl true
  def get_summary do
    DataLoader.get_summary()
  end

  @impl true
  def refresh do
    DataLoader.reload()
  end
end
