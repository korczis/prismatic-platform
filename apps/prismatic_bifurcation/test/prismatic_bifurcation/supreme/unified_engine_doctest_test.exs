defmodule PrismaticBifurcation.Supreme.UnifiedEngineDoctest do
  @moduledoc """
  Doctest runner for UnifiedEngine.

  This module executes all doctest examples embedded in the UnifiedEngine module
  documentation, verifying that all documented examples work as described.
  """

  use ExUnit.Case, async: false

  doctest PrismaticBifurcation.Supreme.UnifiedEngine, import: true

  @moduletag :doctest
end
