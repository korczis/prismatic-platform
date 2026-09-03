defmodule Prismatic.Registries.ReqOptions do
  @moduledoc """
  The single injection point for the HTTP options every Czech-registry client
  (`AresClient`, `CuzkClient`, `JusticeClient`) hands to `Req`.

  In production `merge/1` returns the client's options unchanged. Tests set

      Application.put_env(:prismatic, :registries_req_options,
        plug: {Req.Test, Prismatic.Registries}, retry: false)

  so every client request is served by a `Req.Test` stub and no socket is
  opened — the same seam `Prismatic.Issues.Adapters.GitLab` exposes through
  `config[:req_options]`. Injected keys override the client's own (that is
  how `retry: false` replaces `retry: :transient`).
  """

  @env_key :registries_req_options

  @doc "Client options merged with the application-configured overrides."
  @spec merge(keyword()) :: keyword()
  def merge(options) when is_list(options) do
    Keyword.merge(options, Application.get_env(:prismatic, @env_key, []))
  end
end
