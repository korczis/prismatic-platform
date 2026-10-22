defmodule PrismaticOsintNetwork.DNS.Resolver do
  @moduledoc """
  Behaviour of the resolver that `PrismaticOsintNetwork.DNS` queries.

  An implementation answers one question (name, class, type) and keeps the
  outcomes that `:inet_res.lookup/3` collapses into `[]` apart:

  - `{:ok, answers}` - the server answered; `answers` holds the record data of
    the requested class and type and is `[]` when the name exists but has no
    such record
  - `{:error, :nxdomain}` - the name does not exist
  - `{:error, reason}` - no answer was read (`:timeout`, `:refused`,
    `:servfail`, a socket error, ...)

  The resolver in use is read from
  `config :prismatic_osint_network, :dns_resolver, Module` and defaults to
  `PrismaticOsintNetwork.DNS.InetResolver`.
  """

  @typedoc "Record data as `:inet_dns.rr(rr, :data)` returns it."
  @type answer :: term()

  @callback resolve(name :: charlist(), class :: atom(), type :: atom()) ::
              {:ok, [answer()]} | {:error, term()}
end
