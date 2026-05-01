# TACH:EXEMPT - behaviour module; tested via runner_test.exs which exercises
# AlwaysPassScenario, AlwaysFailScenario, ConsoleErrorScenario, Http500Scenario
# implementations of this behaviour.
defmodule PrismaticBrowser.E2E.Scenario do
  @moduledoc """
  Behaviour for end-to-end browser scenarios.

  A scenario is a discrete test case that drives the browser (or HTTP client)
  against a running Phoenix server, captures evidence, and asserts invariants
  about the response.

  Scenarios are pure data + a `run/2` function: they are not ExUnit tests,
  so they can run in dev/staging/production smoke contexts as well.

  ## Example

      defmodule MyScenario do
        @behaviour PrismaticBrowser.E2E.Scenario

        @impl true
        def name, do: "my_scenario"

        @impl true
        def description, do: "Drives /something and asserts X"

        @impl true
        def run(ctx, opts) do
          # ctx contains :base_url, :artifact_dir, :driver
          # return {:ok, evidence_map} or {:error, reason}
        end
      end
  """

  @typedoc "Per-run context passed to every scenario"
  @type ctx :: %{
          base_url: String.t(),
          artifact_dir: String.t(),
          driver: module(),
          run_id: String.t()
        }

  @typedoc "Evidence collected by a scenario"
  @type evidence :: %{
          optional(:url) => String.t(),
          optional(:status) => non_neg_integer(),
          optional(:title) => String.t(),
          optional(:assertions) => [%{ok: boolean(), label: String.t(), detail: String.t() | nil}],
          optional(:screenshot_path) => String.t(),
          optional(:dom_path) => String.t(),
          optional(:console_log_path) => String.t(),
          optional(:network_log_path) => String.t(),
          optional(:duration_ms) => non_neg_integer(),
          optional(:notes) => String.t()
        }

  @callback name() :: String.t()
  @callback description() :: String.t()
  @callback run(ctx(), keyword()) :: {:ok, evidence()} | {:error, term()}
end
