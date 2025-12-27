defmodule PrismaticWeb.HawkeyeLandingHTML do
  @moduledoc """
  HTML module for HAWKEYE Landing Controller

  Handles rendering of the controller-based (non-LiveView) landing page.
  Eliminates LiveView refresh loops by using plain controller-rendered HEEx templates.
  """
  use PrismaticWeb, :html

  embed_templates "hawkeye_landing_html/*"
end
