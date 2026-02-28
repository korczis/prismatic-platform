defmodule PrismaticPerimeterWeb.Security.Token do
  @moduledoc """
  JWT Token configuration for Prismatic Perimeter.
  """

  use Joken.Config

  @impl true
  def token_config do
    default_claims(default_exp: 3600, skip: [:aud])
  end
end
