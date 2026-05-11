defmodule PrismaticIssueIntel.Renderer do
  @moduledoc """
  Behaviour for canonical issue rendering.

  All adapters (GitLab, GitHub, Jira, Linear, bash wrapper) MUST consume the
  same Renderer to ensure consistency. Adapters are NOT permitted to
  construct issue bodies independently.

  ## Callbacks

    * `to_markdown/2` — renders the canonical 22-section markdown body
    * `to_json/2` — emits the machine-readable JSON payload (validates
      against `priv/schemas/issue-intelligence.json`)
    * `to_kg_node/2` — builds the KuzuDB node + edges payload for graph
      persistence (Phase 3.B+)

  ## Optional callback

    * `to_provider_markdown/3` — provider-specific tweaks (e.g., GitLab
      task lists, GitHub `## H2` headers)

  ## Default implementation

  See `PrismaticIssueIntel.Renderer.Default`.
  """

  alias PrismaticIssueIntel.Issue

  @callback to_markdown(Issue.t(), opts :: keyword()) :: String.t()
  @callback to_json(Issue.t(), opts :: keyword()) :: map()
  @callback to_kg_node(Issue.t(), opts :: keyword()) :: %{node: map(), edges: [map()]}

  @callback to_provider_markdown(Issue.t(), provider :: atom(), opts :: keyword()) :: String.t()
  @optional_callbacks to_provider_markdown: 3
end
