defmodule PrismaticClaude.Canon.Types do
  @moduledoc """
  Kanonické datové struktury pro agent/flow/tool/prompt/policy/eval/traits/modalities.
  Nezávislé na Prismatic.*. Tohle je „single source of truth" u bridge.
  """
  @derive {Jason.Encoder, only: [:uid, :slug, :name, :meta]}
  defstruct uid: nil, slug: nil, name: nil, meta: %{}

  @type uid :: String.t()
  @type slug :: String.t()
  @type json :: map()
end
