defmodule PrismaticOsintSocialMedia.TestFixtures do
  @moduledoc """
  Defaults the governance constructors no longer invent.

  `AuthorizationContext.new/1` and `RestrictedEngagement.new/1` require an
  explicit validity window and a non-empty `target_scope` (`["*"]` is the
  explicit admit-all; `[]` is refused). These helpers supply exactly those
  required fields and nothing else; keys given by the test win. In particular
  `engagement/1` grants nothing: `capability_grants` keeps its `[]` default,
  which admits nothing, so a test that needs a grant passes it explicitly.
  """

  @doc "A window open from a minute ago for an hour."
  def window do
    now = DateTime.utc_now()
    %{valid_from: DateTime.add(now, -60, :second), valid_until: DateTime.add(now, 3600, :second)}
  end

  @doc "AuthorizationContext attributes: open window and unrestricted target_scope, then `attrs`."
  def auth(attrs), do: window() |> Map.put(:target_scope, ["*"]) |> Map.merge(attrs)

  @doc """
  RestrictedEngagement attributes: the required window (`start_at`/`expires_at`,
  open from a minute ago for an hour) and an unrestricted `target_scope`, then
  `attrs`. No capability is granted.
  """
  def engagement(attrs) do
    %{valid_from: from, valid_until: until} = window()
    Map.merge(%{start_at: from, expires_at: until, target_scope: ["*"]}, attrs)
  end
end

# 🚀 BUILD ACCELERATION: Optimized parallel test execution
ExUnit.start(
  # Enable maximum parallelism - utilize all CPU cores
  max_cases: System.schedulers_online() * 2,
  # Optimize for large test suites
  timeout: 60_000,
  # Better test reporting
  formatters: [ExUnit.CLIFormatter],
  # Capture logs for debugging
  capture_log: true
)
