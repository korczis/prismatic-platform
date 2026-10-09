defmodule PrismaticOsintSocialMedia.ProviderTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSocialMedia.{Provider, Providers.MockFixture}

  @callbacks [
    capabilities: 0,
    supported_transports: 0,
    observe: 3,
    search: 4,
    publish: 4,
    report: 4
  ]

  test "the behaviour declares exactly the documented callbacks" do
    assert Enum.sort(Provider.behaviour_info(:callbacks)) == Enum.sort(@callbacks)
    assert Provider.behaviour_info(:optional_callbacks) == []
  end

  test "MockFixture declares the behaviour and implements every callback" do
    behaviours =
      MockFixture.module_info(:attributes) |> Keyword.get_values(:behaviour) |> List.flatten()

    assert Provider in behaviours

    Code.ensure_loaded!(MockFixture)

    for {name, arity} <- @callbacks do
      assert function_exported?(MockFixture, name, arity), "#{name}/#{arity} missing"
    end
  end

  test "MockFixture's static callbacks return the documented shapes" do
    assert [_ | _] = caps = MockFixture.capabilities()
    assert Enum.all?(caps, &is_binary/1)
    assert [_ | _] = transports = MockFixture.supported_transports()
    assert Enum.all?(transports, &is_atom/1)
  end
end
