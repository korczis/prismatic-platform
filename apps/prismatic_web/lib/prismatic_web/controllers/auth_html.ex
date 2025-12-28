defmodule PrismaticWeb.AuthHTML do
  @moduledoc """
  This module contains auth pages rendered by AuthController.

  See the `auth_html` directory for all templates available.
  """
  use PrismaticWeb, :html

  embed_templates "auth_html/*"
end
