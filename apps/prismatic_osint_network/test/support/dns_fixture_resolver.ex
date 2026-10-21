defmodule PrismaticOsintNetwork.Test.DNSFixtureResolver do
  @moduledoc """
  Static `PrismaticOsintNetwork.DNS.Resolver` for offline DNS tests.

  `install/1` makes `PrismaticOsintNetwork.DNS` resolve through this module and
  returns a function that restores the previous configuration, to be passed to
  `ExUnit.Callbacks.on_exit/1`:

      on_exit(DNSFixtureResolver.install(%{
        records: %{{"fixture.example", :a} => [{192, 0, 2, 10}]},
        errors: %{"down.example" => :timeout}
      }))

  The fixture is kept in the application env because brute-force probes resolve
  from `Task` processes; tests that install it must run with `async: false`.

  Fixture keys (names are compared lowercased):

  - `:records` - `%{{name, type} => [answer]}`, answers in the shape
    `:inet_dns.rr(rr, :data)` returns (`{192, 0, 2, 10}` for A, `{10, ~c"mx"}`
    for MX, ...)
  - `:errors` - `%{{name, type} => reason}` or `%{name => reason}` (every type);
    the lookup returns `{:error, reason}`
  - `:default` - the outcome for a name not listed anywhere (default
    `{:error, :nxdomain}`); `{:error, :timeout}` simulates a dead resolver

  A name listed in `:records` exists: a type it has no entry for answers
  `{:ok, []}`.
  """

  @behaviour PrismaticOsintNetwork.DNS.Resolver

  @app :prismatic_osint_network
  @fixture_key __MODULE__

  @doc "Installs `fixture` and returns the function that restores the previous env."
  @spec install(map()) :: (-> :ok)
  def install(fixture) when is_map(fixture) do
    previous = Enum.map([:dns_resolver, @fixture_key], &{&1, Application.fetch_env(@app, &1)})

    Application.put_env(@app, :dns_resolver, __MODULE__)
    Application.put_env(@app, @fixture_key, fixture)

    fn -> Enum.each(previous, &restore/1) end
  end

  @impl true
  def resolve(name, _class, type) when is_list(name) and is_atom(type) do
    fixture = Application.get_env(@app, @fixture_key, %{})
    name = name |> to_string() |> String.downcase()
    errors = Map.get(fixture, :errors, %{})
    records = Map.get(fixture, :records, %{})

    cond do
      Map.has_key?(errors, {name, type}) -> {:error, Map.fetch!(errors, {name, type})}
      Map.has_key?(errors, name) -> {:error, Map.fetch!(errors, name)}
      Map.has_key?(records, {name, type}) -> {:ok, Map.fetch!(records, {name, type})}
      known_name?(records, name) -> {:ok, []}
      true -> Map.get(fixture, :default, {:error, :nxdomain})
    end
  end

  defp known_name?(records, name), do: Enum.any?(records, fn {{n, _}, _} -> n == name end)

  defp restore({key, {:ok, value}}), do: Application.put_env(@app, key, value)
  defp restore({key, :error}), do: Application.delete_env(@app, key)
end
