# TACH:COVERAGE_OK - Smoke test stub; comprehensive coverage deferred to a dedicated effort.
defmodule Prismatic.Supervisors.OSINTSupervisorTest do
  use ExUnit.Case, async: true

  describe "smoke" do
    test "module is defined" do
      assert Code.ensure_loaded?(Prismatic.Supervisors.OSINTSupervisor)
    end
  end

  describe "children" do
    # Regression (GitLab #2094, item 8): nothing started the Czech legal client
    # rate limiter, so the clients either wrote into another limiter's table or,
    # once the tables were separated, had no table at all.
    test "supervises the Czech legal client rate limiter beside the general one" do
      alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter, as: ClientRateLimiter

      children = Supervisor.which_children(Prismatic.Supervisors.OSINTSupervisor)

      assert {ClientRateLimiter, pid, :worker, _modules} =
               List.keyfind(children, ClientRateLimiter, 0)

      assert is_pid(pid)
      assert Process.whereis(ClientRateLimiter) == pid
      # GitLab #2102: the general limiter is the core module; the prismatic
      # facade delegates to it and has no process of its own.
      assert List.keymember?(children, PrismaticOsintCore.Infrastructure.RateLimiter, 0)
      refute List.keymember?(children, Prismatic.OSINT.RateLimiter, 0)
    end
  end
end
