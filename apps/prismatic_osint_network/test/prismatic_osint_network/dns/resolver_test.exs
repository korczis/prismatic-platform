defmodule PrismaticOsintNetwork.DNS.ResolverTest do
  @moduledoc """
  Contract of the `PrismaticOsintNetwork.DNS.Resolver` behaviour (GitLab #1263).

  `PrismaticOsintNetwork.DNS` calls `resolve/3` on whatever module
  `:dns_resolver` names, so the callback set and the implementations that
  declare it are pinned here. What each outcome means is tested through
  `InetResolverTest` (real OTP resolver) and `DNSResolverErrorsTest` (fixture).
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.DNS.InetResolver
  alias PrismaticOsintNetwork.DNS.Resolver
  alias PrismaticOsintNetwork.Test.DNSFixtureResolver

  test "the behaviour has exactly one callback, resolve/3" do
    assert Resolver.behaviour_info(:callbacks) == [resolve: 3]
  end

  test "InetResolver and the test fixture implement the behaviour" do
    for module <- [InetResolver, DNSFixtureResolver] do
      behaviours = Keyword.get_values(module.module_info(:attributes), :behaviour)
      assert Resolver in List.flatten(behaviours), "#{inspect(module)} lacks @behaviour"
      assert function_exported?(module, :resolve, 3)
    end
  end
end
