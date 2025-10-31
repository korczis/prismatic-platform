defmodule PrismaticClaude.Canon.FlowSpec do
  @moduledoc false
  @enforce_keys [:uid, :slug, :name, :steps]
  defstruct [:uid, :slug, :name, :description, :steps, :policy, :eval, :source_ref]
end
