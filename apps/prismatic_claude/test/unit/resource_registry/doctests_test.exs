defmodule PrismaticClaude.ResourceRegistry.DoctestsTest do
  @moduledoc """
  Runs the documentation examples (doctests) for the pure, side-effect-free parts of the
  ResourceRegistry incremental cache. Doctests double as living, always-verified docs.
  """
  use ExUnit.Case, async: true

  doctest PrismaticClaude.ResourceRegistry.Fingerprint
  doctest PrismaticClaude.ResourceRegistry.Tables
  # Only the reconciler-shared helpers carry runnable examples; scan_directory/2's
  # illustrative `...` snippets are not doctests.
  doctest PrismaticClaude.ResourceRegistry.Loader, only: [resource_type: 2, resource_id: 1]
end
