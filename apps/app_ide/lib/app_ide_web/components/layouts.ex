defmodule AppIdeWeb.Layouts do
  @moduledoc """
  Layout components for AppIde.

  Provides the root and app layouts used by all IDE pages.
  """

  use AppIdeWeb, :html

  embed_templates "layouts/*"
end
