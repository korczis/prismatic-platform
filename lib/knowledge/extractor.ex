defmodule Knowledge.Extractor do
  @moduledoc """
  Behaviour every knowledge extractor implements.

  An extractor turns one class of source artifact (Markdown documents,
  Elixir modules, ExDoc metadata, ...) into `Knowledge.Node` and
  `Knowledge.Edge` structs. Extraction happens exactly once per sync; the
  resolver and renderers work only from the extractors' output.

  Phase 1 ships `Knowledge.Extractor.Markdown` (implemented).
  Phase 2 will add `Knowledge.Extractor.Elixir` (AST/compiler-metadata based,
  NOT regex) and `Knowledge.Extractor.ExDoc` — see `docs/architecture/decisions/`
  for the follow-up ADR once written. Both are stubbed here as `@behaviour`
  implementers with `{:error, :not_implemented}` bodies so the pipeline's
  `Knowledge.Graph.build/1` can already iterate over the full extractor list
  without special-casing Phase 1 vs Phase 2.
  """

  alias Knowledge.{Node, Edge}

  @doc "Machine-readable name of this extractor, used in manifest/provenance."
  @callback name() :: String.t()

  @doc """
  Discover the source paths (relative to `root`) this extractor is
  responsible for. Discovery and extraction are separate steps so the
  manifest/incremental layer can hash sources without running full
  extraction on unchanged files.
  """
  @callback discover(root :: String.t(), opts :: keyword()) :: [String.t()]

  @doc """
  Extract nodes/edges from one source path. Returns `{:ok, nodes, edges}` or
  `{:error, reason}` — a single bad file must not abort the whole sync.
  """
  @callback extract(root :: String.t(), relative_path :: String.t(), opts :: keyword()) ::
              {:ok, [Node.t()], [Edge.t()]} | {:error, term()}
end
