defmodule Prismatic.Dev.Validation.GitEnv do
  @moduledoc """
  Git environment hygiene for every subprocess the validation graph spawns.

  Git exports `GIT_DIR` (and friends) into hooks when a push originates from a
  linked worktree. Those variables override repository discovery for every
  child `git` process, which is how the merge-result gate once validated a
  pristine `origin/main` while claiming to validate the pushed branch
  (GitLab #1929), and how a shared repository got flipped bare (#1935).

  The canonical rule, inherited from `scripts/ci/quality-merge-result.sh` and
  the `test/scripts/` harness conventions: any spawned process that may touch
  git gets these variables explicitly unset.
  """

  @scrubbed_vars ~w(
    GIT_DIR
    GIT_WORK_TREE
    GIT_INDEX_FILE
    GIT_OBJECT_DIRECTORY
    GIT_COMMON_DIR
    GIT_ALTERNATE_OBJECT_DIRECTORIES
  )

  @doc """
  Environment entries that unset every discovery-overriding git variable.

  Suitable for the `:env` option of `System.cmd/3` / `Port.open/2` (a `nil`
  value unsets the variable in the child environment).

  ## Examples

      iex> {"GIT_DIR", nil} in Prismatic.Dev.Validation.GitEnv.scrubbed()
      true
  """
  @spec scrubbed() :: [{String.t(), nil}]
  def scrubbed, do: Enum.map(@scrubbed_vars, &{&1, nil})

  @doc """
  The scrub list merged with caller-supplied environment entries.

  ## Examples

      iex> env = Prismatic.Dev.Validation.GitEnv.merged(%{"MIX_ENV" => "test"})
      iex> {"MIX_ENV", "test"} in env and {"GIT_DIR", nil} in env
      true
  """
  @spec merged(%{optional(String.t()) => String.t() | nil}) :: [{String.t(), String.t() | nil}]
  def merged(extra) when is_map(extra) do
    scrubbed() ++ Enum.to_list(extra)
  end

  @doc """
  Names of the variables this module scrubs.

  ## Examples

      iex> "GIT_DIR" in Prismatic.Dev.Validation.GitEnv.scrubbed_names()
      true
  """
  @spec scrubbed_names() :: [String.t()]
  def scrubbed_names, do: @scrubbed_vars
end
