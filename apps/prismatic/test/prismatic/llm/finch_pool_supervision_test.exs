defmodule Prismatic.LLM.FinchPoolSupervisionTest do
  @moduledoc """
  Regression test, from the LLM clients' side, for a defect that made every
  canonical OpenAI call fail inside the running application while every unit
  test passed.

  `Prismatic.Finch` is the connection pool named directly by
  `Prismatic.LLM.Clients.OpenAI`, `Clients.OpenRouter`, `Prismatic.Health`, the
  OSINT orchestrator, the autocrawler fetch worker and GitLab writeback. Only
  `Req.Finch` was ever added to the supervision tree, so each of those call sites
  raised `ArgumentError: unknown registry: Prismatic.Finch` at runtime.

  It stayed invisible for two compounding reasons:

    * unit and contract tests started their own Finch instance, so they never
      exercised the supervised one;
    * the execution engine catches a crashing provider call and converts it into
      a typed `:provider_error`, so the symptom read as "the provider returned an
      error" rather than "our HTTP pool does not exist".

  Ownership of the pool (which supervisor starts it, exactly once) is asserted in
  `Prismatic.Supervisors.InfrastructureSupervisorTest`. This file asserts what an
  LLM client observes: a request dialled through the pool name resolves.
  """

  use ExUnit.Case, async: true

  test "a request dialled through Prismatic.Finch resolves instead of raising" do
    # Deliberately points at a closed local port: we are asserting that the POOL
    # resolves, not that any server answers. A missing pool raises ArgumentError
    # (unknown registry) before any connection is attempted; a present pool
    # returns a transport error, which is the outcome we want to see. Finch 0.23
    # (mix.lock) wraps it as %Finch.TransportError{source: %Mint.TransportError{}},
    # defined in deps/finch/lib/finch/transport_error.ex; the reason is left open
    # because a sandboxed network may report something other than :econnrefused.
    result =
      :get
      |> Finch.build("http://127.0.0.1:1/")
      |> Finch.request(Prismatic.Finch, receive_timeout: 1_000)

    assert {:error, %Finch.TransportError{}} = result,
           "expected a transport error from a closed port, got: #{inspect(result)}"
  end
end
