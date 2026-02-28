defmodule SparklineWeb.Api.V1.AuthHTML do
  @moduledoc """
  HTML rendering for authentication-related pages.
  Used for user-facing pages like email confirmation.
  """
  use SparklineWeb, :html

  embed_templates "auth_html/*"
end
