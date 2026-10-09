defmodule PrismaticOsintSocialMedia.TargetRegistry do
  @moduledoc """
  Canonical Target Resolution and Scope Boundary Verifier.

  URL targets are parsed with `URI` and classified by their **host**, never by a
  substring of the whole string: `https://evil.com/?x=lab.internal.security` is
  a public source, not a lab fixture. Hosts are normalized before comparison:
  lower-cased, with one trailing `.` removed.

    * `:social_profile` — `https` on host `www.linkedin.com` or `linkedin.com`
      with exactly one path segment after `/in/` (a trailing `/` is allowed).
      `https://www.linkedin.com/in/a/in/b` is not a profile.
    * `:lab_fixture` — a host equal to a configured lab domain, or ending in
      `.` + a configured lab domain (a dot boundary: `xlab.internal.security`
      does not match). The domains come from the `:lab_fixture_domains`
      application env of `:prismatic_osint_social_media` (default
      `#{inspect(["lab.internal.security"])}`, the SecurityLab fixture host). The
      name alone earns no trust: any other `*.internal` host is `:unresolved`.
    * `:public_source` — any other `http(s)` URL with a host and no userinfo.
    * `:pentest_target` — a bare IPv4 address or CIDR block, in strict dotted
      decimal: octets `0`–`255` with no leading zeros (`010.0.0.1` is
      ambiguous — octal to some parsers — and is `:unresolved`), prefix `0`–`32`.
    * `:unresolved` — anything else, including IPv6 hosts (bare or bracketed):
      they are not supported yet.

  An invalid `:lab_fixture_domains` value (not a list of non-empty strings)
  makes no domain a lab fixture, rather than falling back to a default.
  """

  require Logger

  @app :prismatic_osint_social_media

  @type target_class ::
          :pentest_target
          | :social_profile
          | :public_source
          | :lab_fixture
          | :unresolved

  @linkedin_hosts ["www.linkedin.com", "linkedin.com"]
  @default_lab_domains ["lab.internal.security"]
  @ipv4 ~r/\A(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})(?:\/(\d{1,2}))?\z/
  @hostname ~r/\A[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)*\z/

  @doc """
  Resolves a raw target string into a canonical target object with classification and normalization.
  """
  @spec resolve(String.t()) :: {:ok, map()} | {:error, atom()}
  def resolve(raw_target) when is_binary(raw_target) do
    trimmed = String.trim(raw_target)

    cond do
      trimmed == "" ->
        {:error, :empty_target}

      String.contains?(trimmed, "://") ->
        resolve_url(trimmed, URI.parse(trimmed))

      ipv4?(trimmed) ->
        {:ok, %{canonical: trimmed, class: :pentest_target, identifier: trimmed, host: trimmed}}

      true ->
        resolve_bare_host(trimmed, normalize_host(trimmed))
    end
  end

  def resolve(_), do: {:error, :invalid_target_type}

  @doc "The configured lab fixture domains, normalized (see the moduledoc)."
  @spec lab_fixture_domains() :: [String.t()]
  def lab_fixture_domains do
    case Application.get_env(@app, :lab_fixture_domains, @default_lab_domains) do
      domains when is_list(domains) and domains != [] ->
        if Enum.all?(domains, &(is_binary(&1) and &1 != "")) do
          Enum.map(domains, &normalize_host/1)
        else
          invalid_domains(domains)
        end

      other ->
        invalid_domains(other)
    end
  end

  defp invalid_domains(value) do
    Logger.error("[TARGET REGISTRY] Invalid :lab_fixture_domains #{inspect(value)}; none trusted")
    []
  end

  defp resolve_bare_host(raw, host) do
    if Regex.match?(@hostname, host) and lab_host?(host),
      do: {:ok, %{canonical: host, class: :lab_fixture, identifier: host, host: host}},
      else: unresolved(raw)
  end

  defp resolve_url(raw, %URI{scheme: scheme, host: host, userinfo: nil} = uri)
       when scheme in ["http", "https"] and is_binary(host) and host != "" do
    host = normalize_host(host)

    cond do
      # URI strips the brackets of an IPv6 literal; a ":" in a host is IPv6.
      String.contains?(host, ":") ->
        unresolved(raw)

      scheme == "https" and host in @linkedin_hosts and profile_slug(uri.path) != nil ->
        slug = profile_slug(uri.path)

        {:ok,
         %{
           canonical: "https://www.linkedin.com/in/#{slug}/",
           class: :social_profile,
           identifier: slug,
           host: "linkedin.com"
         }}

      lab_host?(host) ->
        {:ok, %{canonical: raw, class: :lab_fixture, identifier: raw, host: host}}

      internal_host?(host) ->
        unresolved(raw)

      true ->
        {:ok, %{canonical: raw, class: :public_source, identifier: raw, host: host}}
    end
  end

  defp resolve_url(raw, _uri), do: unresolved(raw)

  defp unresolved(raw),
    do: {:ok, %{canonical: raw, class: :unresolved, identifier: raw, host: "unknown"}}

  # "/in/<slug>" or "/in/<slug>/" — exactly one segment after "in".
  defp profile_slug(path) when is_binary(path) do
    case path |> String.trim_trailing("/") |> String.split("/") do
      ["", "in", slug] when slug not in ["", ".", ".."] -> slug
      _ -> nil
    end
  end

  defp profile_slug(_path), do: nil

  defp normalize_host(host) do
    host = String.downcase(host)
    if String.ends_with?(host, "."), do: binary_part(host, 0, byte_size(host) - 1), else: host
  end

  defp lab_host?(host) do
    Enum.any?(lab_fixture_domains(), &(host == &1 or dot_suffix?(host, &1)))
  end

  # `host` ends in `domain` on a label boundary.
  defp dot_suffix?(host, domain) do
    offset = byte_size(host) - byte_size(domain) - 1
    offset >= 0 and binary_part(host, offset, 1) == "." and String.ends_with?(host, domain)
  end

  defp internal_host?(host), do: host == "internal" or String.ends_with?(host, ".internal")

  # Strict dotted decimal: no leading zeros, octets <= 255, prefix <= 32.
  defp ipv4?(target) do
    case Regex.run(@ipv4, target, capture: :all_but_first) do
      [_, _, _, _ | _] = parts ->
        {octets, prefix} = Enum.split(parts, 4)
        Enum.all?(octets, &number?(&1, 255)) and Enum.all?(prefix, &number?(&1, 32))

      _ ->
        false
    end
  end

  defp number?("0", _max), do: true
  defp number?("0" <> _rest, _max), do: false
  defp number?(digits, max), do: String.to_integer(digits) <= max
end
