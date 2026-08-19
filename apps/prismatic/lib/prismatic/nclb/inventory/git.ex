# TACH:EXEMPT - Infrastructure module, not business logic
# DOCS:NO_DOCTEST_OK - Functions shell out to git and depend on repo state
defmodule Prismatic.NCLB.Inventory.Git do
  @moduledoc """
  Git provenance for the canonical platform inventory.

  Answers "which repository state produced this inventory?" so a JSON payload
  can be attributed to a commit. Without provenance an inventory is an
  unattributable snapshot.

  ## Fail-closed semantics

  When git metadata cannot be determined the result is
  `%{status: :unavailable, reason: ...}`. This module never invents a branch
  name, never guesses `"main"`, and never returns a partially-filled map that
  reads as success.

  ## Security

  Only counts and identifiers are recorded. Diff content, file names from the
  working tree, and environment variables are never captured, so the payload
  cannot leak staged secrets.
  """

  @type t :: %{
          required(:status) => :ok | :unavailable,
          optional(:head) => String.t(),
          optional(:head_short) => String.t(),
          optional(:branch) => String.t() | nil,
          optional(:dirty) => boolean(),
          optional(:dirty_changed_count) => non_neg_integer(),
          optional(:dirty_untracked_count) => non_neg_integer(),
          optional(:reason) => String.t()
        }

  @doc """
  Collect git provenance for `root`.

  Returns `%{status: :ok, head: ..., dirty: ...}` or
  `%{status: :unavailable, reason: ...}`.
  """
  @spec provenance(String.t()) :: t()
  def provenance(root) when is_binary(root) do
    with {:ok, head} <- git(root, ["rev-parse", "HEAD"]),
         {:ok, porcelain} <- git(root, ["status", "--porcelain"]) do
      {changed, untracked} = tally(porcelain)

      %{
        status: :ok,
        head: head,
        head_short: String.slice(head, 0, 12),
        branch: branch(root),
        dirty: changed + untracked > 0,
        dirty_changed_count: changed,
        dirty_untracked_count: untracked
      }
    else
      {:error, reason} -> %{status: :unavailable, reason: reason}
    end
  end

  # A detached HEAD has no branch. That is a legitimate state, not a failure,
  # so it is reported as nil rather than degrading the whole provenance block.
  defp branch(root) do
    case git(root, ["rev-parse", "--abbrev-ref", "HEAD"]) do
      {:ok, "HEAD"} -> nil
      {:ok, name} -> name
      {:error, _} -> nil
    end
  end

  # Untracked entries are marked "??"; everything else is a tracked change.
  defp tally(porcelain) do
    porcelain
    |> String.split("\n", trim: true)
    |> Enum.reduce({0, 0}, fn line, {changed, untracked} ->
      if String.starts_with?(line, "??") do
        {changed, untracked + 1}
      else
        {changed + 1, untracked}
      end
    end)
  end

  defp git(root, args) do
    case System.cmd("git", ["-C", root | args], stderr_to_stdout: true) do
      {out, 0} -> {:ok, String.trim(out)}
      {out, code} -> {:error, "git #{Enum.join(args, " ")} exited #{code}: #{String.trim(out)}"}
    end
  rescue
    e in ErlangError -> {:error, "git unavailable: #{inspect(e.original)}"}
  end
end
