defmodule PrismaticHawkeyeWeb.Layouts do
  @moduledoc """
  Layouts for Hawkeye Web application.

  Provides basic HTML layouts for Hawkeye interface.
  """

  use PrismaticHawkeyeWeb, :html

  embed_templates("layouts/*")
end
