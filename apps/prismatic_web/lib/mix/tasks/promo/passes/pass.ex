defmodule Mix.Tasks.Promo.Passes.Pass do
  @moduledoc """
  Behavior for `mix promo.fix_links` passes.

  Each pass is a separate module that detects + fixes one class of
  link issue: absolute-style links, section-path typos, anchor
  mismatches, Phoenix-only routes, or broken `@/` references.

  A pass receives a list of file paths + options, returns either
  `{:ok, rewrite_count}` (passive autofix) or `{:violations, list}`
  (CI check mode where no writes happened).
  """

  @typedoc "Per-violation report row used by `--check` mode."
  @type violation :: %{
          file: String.t(),
          check: String.t(),
          message: String.t(),
          pass: atom()
        }

  @typedoc "Result of running a single pass over one file or batch."
  @type result ::
          {:ok, rewrites :: non_neg_integer()}
          | {:violations, [violation()]}

  @typedoc "Options threaded through every pass call."
  @type opts :: keyword()

  @doc """
  Run the pass against `files` (list of absolute paths).

  Options shared by all passes:
    * `:content_root` — absolute path to `apps/prismatic_web/priv/content`
    * `:check` — boolean; when true the pass MUST NOT write to disk and
      returns `{:violations, ...}` instead of `{:ok, ...}`
    * `:quiet` — boolean; suppress per-file output
  """
  @callback run(files :: [String.t()], opts) :: result()

  @doc "Human-readable name for reporting (e.g. `\"ABSOLUTE_STYLE\"`)."
  @callback name() :: String.t()

  @doc "Pass identifier atom (e.g. `:absolute_style`)."
  @callback id() :: atom()
end
