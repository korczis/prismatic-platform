defmodule Prismatic.AIBridge.ProviderTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Provider

  defmodule PartialAdapter do
    @moduledoc false
    # Deliberately implements only part of the behaviour: this is the shape of a
    # misconfigured adapter that implemented_by?/1 exists to catch.
    def provider_name, do: :partial
    def capabilities, do: []
  end

  test "recognises a complete adapter" do
    assert Provider.implemented_by?(Prismatic.AIBridge.Provider.MockClaude)
    assert Provider.implemented_by?(Prismatic.AIBridge.Provider.MockOpenAI)
  end

  test "rejects an adapter missing callbacks" do
    # The orchestrator fails fast on this rather than calling execute/2 on a
    # module that does not export it.
    refute Provider.implemented_by?(PartialAdapter)
  end

  test "rejects a module that does not exist" do
    refute Provider.implemented_by?(:no_such_module_anywhere)
  end
end
