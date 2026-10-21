defmodule PrismaticOsintNetwork.DNS.InetResolver do
  @moduledoc """
  `PrismaticOsintNetwork.DNS.Resolver` backed by the OTP resolver.

  Uses `:inet_res.resolve/4` instead of `:inet_res.lookup/3`, because `lookup/3`
  returns `[]` for NXDOMAIN, an empty answer, a timeout and a refusing server
  alike. The answer section is filtered with `:inet_dns.msg/2` and
  `:inet_dns.rr/2` the same way `lookup/3` filters it, so a successful answer
  yields the same record data.

  Options for `:inet_res.resolve/4` (`:nameservers`, `:timeout`, `:retry`, ...)
  are read from `config :prismatic_osint_network, :inet_res_options` and default
  to `[]`, the node's OTP resolver configuration.
  """

  @behaviour PrismaticOsintNetwork.DNS.Resolver

  @impl true
  def resolve(name, class, type) when is_list(name) and is_atom(class) and is_atom(type) do
    options = Application.get_env(:prismatic_osint_network, :inet_res_options, [])

    case :inet_res.resolve(name, class, type, options) do
      {:ok, message} -> {:ok, answers(message, class, type)}
      # A server error that carries the reply (`{:refused, msg}`,
      # `{:servfail, msg}`, ...); the reply itself is not needed.
      {:error, {reason, _message}} -> {:error, reason}
      {:error, reason} -> {:error, reason}
    end
  end

  defp answers(message, class, type) do
    for record <- :inet_dns.msg(message, :anlist),
        :inet_dns.rr(record, :type) == type,
        :inet_dns.rr(record, :class) == class do
      :inet_dns.rr(record, :data)
    end
  end
end
