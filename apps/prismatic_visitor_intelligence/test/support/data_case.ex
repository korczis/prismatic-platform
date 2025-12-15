defmodule PrismaticVisitorIntelligence.DataCase do
  @moduledoc """
  This module defines the setup for tests requiring
  access to the application's data layer.

  You may define functions here to be used as helpers in
  your tests.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      import PrismaticVisitorIntelligence.DataCase
      import PrismaticVisitorIntelligence.TestHelpers

      alias PrismaticVisitorIntelligence.Context
      alias PrismaticVisitorIntelligence.Cache
    end
  end

  setup _tags do
    # Start cache if not already started
    if Process.whereis(PrismaticVisitorIntelligence.Cache) == nil do
      {:ok, _} = PrismaticVisitorIntelligence.Cache.start_link([])
    end

    # Setup test tables
    PrismaticVisitorIntelligence.TestHelpers.setup_test_tables()

    # Clean up after test
    on_exit(fn ->
      PrismaticVisitorIntelligence.TestHelpers.cleanup_test_tables()
    end)

    :ok
  end
end