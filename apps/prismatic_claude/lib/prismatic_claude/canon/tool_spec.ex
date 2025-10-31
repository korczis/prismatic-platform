defmodule PrismaticClaude.Canon.ToolSpec do
  @moduledoc false
  @enforce_keys [:uid, :slug, :name]
  defstruct [:uid, :slug, :name, :kind, :config, :stub?, :source_ref]
end
