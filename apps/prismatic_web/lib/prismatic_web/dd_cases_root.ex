defmodule PrismaticWeb.DdCasesRoot do
  @moduledoc """
  Location of the local DD case tree (`<slug>/manifest.json`, `<slug>/index.html`, ...).

  Cases name the people and companies investigated, so they are never committed: the tree
  lives only in the untracked `cases/` directory of a local checkout. `PublicCasesLive`,
  `DdStaticCasesApiController` and the `/cases` `Plug.Static` mount all read it through
  `path/0`; tests point `:dd_cases_root` at the anonymised fixtures in
  `apps/prismatic_dd/test/fixtures/cases`.
  """

  # __DIR__ is apps/prismatic_web/lib/prismatic_web; four levels up is the umbrella root.
  @default Path.expand("../../../../cases", __DIR__)

  @doc """
  Configured `:dd_cases_root`, else `<umbrella root>/cases` as compiled. Never the working
  directory: a server started elsewhere must not serve whatever `cases/` it finds there.
  """
  @spec path() :: Path.t()
  def path, do: Application.get_env(:prismatic_web, :dd_cases_root) || @default
end
