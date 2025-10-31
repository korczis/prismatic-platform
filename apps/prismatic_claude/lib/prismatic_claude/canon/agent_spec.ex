defmodule PrismaticClaude.Canon.AgentSpec do
  @moduledoc false
  @enforce_keys [:uid, :slug, :name, :prompt]
  defstruct [
    :uid,
    :slug,
    :name,
    :description,
    :provider_hint,
    :model_hint,
    :traits,
    :modality_profile,
    :tools,
    :policy,
    :eval,
    :prompt,
    :source_ref
  ]
end
