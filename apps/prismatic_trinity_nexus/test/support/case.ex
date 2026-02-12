defmodule PrismaticTrinityNexus.Case do
  @moduledoc """
  Test case template for Trinity Nexus tests.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      import PrismaticTrinityNexus.TestHelpers
    end
  end
end
