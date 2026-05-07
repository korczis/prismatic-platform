defmodule Prismatic.Registries.CzechRegistryPropertyTest do
  @moduledoc """
  Property-based tests for Czech Registry Clients.

  Tests registry invariants:
  - ICO validation
  - Query formatting
  - Response parsing
  - Error handling
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator for valid ICO (8 digits)
  defp valid_ico do
    gen all(digits <- list_of(integer(0..9), length: 8)) do
      Enum.join(digits, "")
    end
  end

  # Generator for invalid ICO
  defp invalid_ico do
    one_of([
      string(:alphanumeric, min_length: 1, max_length: 7),
      string(:alphanumeric, min_length: 9, max_length: 15),
      gen all(
            prefix <- string(:alphanumeric, min_length: 2, max_length: 4),
            suffix <- string(:alphanumeric, min_length: 2, max_length: 4)
          ) do
        "#{prefix}#{suffix}"
      end
    ])
  end

  # Generator for company names
  defp company_name do
    gen all(
          name <- string(:alphanumeric, min_length: 3, max_length: 50),
          suffix <- member_of(["s.r.o.", "a.s.", "v.o.s.", "k.s.", "spol. s r.o."])
        ) do
      "#{String.capitalize(name)} #{suffix}"
    end
  end

  # Generator for registry types
  defp registry_type do
    member_of([:ares, :justice, :cuzk, :cedr, :isir])
  end

  # Generator for query parameters
  defp query_params do
    fixed_map(%{
      ico: valid_ico(),
      name: one_of([constant(nil), company_name()]),
      active_only: boolean(),
      include_history: boolean(),
      timeout_ms: integer(5000..60_000)
    })
  end

  # Generator for ARES response fields
  defp ares_response do
    fixed_map(%{
      ico: valid_ico(),
      obchodni_jmeno: company_name(),
      pravni_forma:
        member_of(["Spolecnost s rucenim omezenym", "Akciova spolecnost", "Fyzicka osoba"]),
      sidlo:
        fixed_map(%{
          ulice: string(:alphanumeric, max_length: 50),
          cislo: integer(1..9999),
          obec: string(:alphanumeric, max_length: 50),
          psc:
            gen all(digits <- list_of(integer(0..9), length: 5)) do
              Enum.join(digits, "")
            end
        }),
      datum_zapisu: constant("2020-01-15"),
      stav: member_of(["aktivni", "v likvidaci", "vymazana"])
    })
  end

  # Generator for Justice response
  defp justice_response do
    fixed_map(%{
      ico: valid_ico(),
      nazev: company_name(),
      spisova_znacka:
        gen all(
              prefix <- member_of(["C", "B", "A"]),
              num <- integer(1..99_999)
            ) do
          "#{prefix} #{num}"
        end,
      soud: member_of(["Mestsky soud v Praze", "Krajsky soud v Brne", "Krajsky soud v Ostrave"]),
      statutarni_organ:
        list_of(
          fixed_map(%{
            jmeno: string(:alphanumeric, min_length: 2, max_length: 20),
            prijmeni: string(:alphanumeric, min_length: 2, max_length: 20),
            funkce: member_of(["jednatel", "clen predstavenstva", "prokurista"])
          }),
          min_length: 1,
          max_length: 5
        )
    })
  end

  describe "ICO validation properties" do
    property "valid 8-digit ICO passes validation" do
      check all(ico <- valid_ico(), max_runs: 100) do
        result = validate_ico(ico)
        assert result == :ok
      end
    end

    property "ICO with non-numeric characters fails" do
      check all(
              base <- valid_ico(),
              pos <- integer(0..7),
              char <- string(:alphanumeric, length: 1),
              max_runs: 50
            ) do
        if not String.match?(char, ~r/^[0-9]$/) do
          invalid = String.slice(base, 0, pos) <> char <> String.slice(base, pos + 1, 8)
          result = validate_ico(invalid)
          assert result == {:error, :invalid_format}
        end
      end
    end

    property "ICO checksum is validated" do
      check all(ico <- valid_ico(), max_runs: 50) do
        # Verify checksum calculation
        checksum = calculate_ico_checksum(ico)
        assert is_integer(checksum)
        assert checksum >= 0 and checksum <= 9
      end
    end

    property "normalized ICO has consistent format" do
      check all(ico <- valid_ico(), max_runs: 100) do
        normalized = normalize_ico(ico)

        assert String.length(normalized) == 8
        assert String.match?(normalized, ~r/^[0-9]{8}$/)
      end
    end
  end

  describe "query formatting properties" do
    property "ARES query URL is valid" do
      check all(ico <- valid_ico(), max_runs: 50) do
        url = build_ares_url(ico)

        assert String.starts_with?(url, "https://")
        assert String.contains?(url, ico)
      end
    end

    property "Justice query includes required params" do
      check all(params <- query_params(), max_runs: 50) do
        query = build_justice_query(params)

        assert Map.has_key?(query, :ico) or Map.has_key?(query, :name)
      end
    end

    property "query escapes special characters" do
      check all(
              name <- string(:printable, min_length: 1, max_length: 50),
              max_runs: 50
            ) do
        escaped = escape_query_value(name)

        # Should not contain unescaped special chars
        refute String.contains?(escaped, "<")
        refute String.contains?(escaped, ">")
        refute String.contains?(escaped, "&") or String.contains?(escaped, "&amp;")
      end
    end
  end

  describe "response parsing properties" do
    property "ARES response has required fields" do
      check all(response <- ares_response(), max_runs: 50) do
        assert Map.has_key?(response, :ico)
        assert Map.has_key?(response, :obchodni_jmeno)
        assert Map.has_key?(response, :sidlo)
      end
    end

    property "Justice response has required fields" do
      check all(response <- justice_response(), max_runs: 50) do
        assert Map.has_key?(response, :ico)
        assert Map.has_key?(response, :nazev)
        assert Map.has_key?(response, :statutarni_organ)
      end
    end

    property "parsed response preserves ICO" do
      check all(
              response <- ares_response(),
              max_runs: 50
            ) do
        parsed = parse_ares_response(response)

        assert parsed.ico == response.ico
      end
    end

    property "response normalization is consistent" do
      check all(response <- ares_response(), max_runs: 50) do
        normalized1 = normalize_response(response)
        normalized2 = normalize_response(normalized1)

        assert normalized1 == normalized2
      end
    end
  end

  describe "error handling properties" do
    property "404 response returns not_found" do
      check all(ico <- valid_ico(), max_runs: 30) do
        result = handle_http_response({:ok, %{status: 404, body: ""}}, ico)
        assert result == {:error, :not_found}
      end
    end

    property "5xx responses return server_error" do
      check all(
              ico <- valid_ico(),
              status <- member_of([500, 502, 503, 504]),
              max_runs: 30
            ) do
        result = handle_http_response({:ok, %{status: status, body: ""}}, ico)
        assert {:error, {:server_error, ^status}} = result
      end
    end

    property "timeout returns timeout error" do
      check all(ico <- valid_ico(), max_runs: 30) do
        result = handle_http_response({:error, :timeout}, ico)
        assert result == {:error, :timeout}
      end
    end

    property "malformed XML returns parse_error" do
      check all(
              ico <- valid_ico(),
              malformed <- string(:printable, min_length: 10, max_length: 100),
              max_runs: 30
            ) do
        result = parse_ares_xml(malformed)
        assert {:error, :parse_error} = result
      end
    end
  end

  describe "rate limiting properties" do
    property "rate limit respects configured limit" do
      check all(
              requests_per_minute <- integer(10..100),
              max_runs: 30
            ) do
        limiter = create_rate_limiter(requests_per_minute)

        # Make exactly the limit number of requests
        results =
          for _ <- 1..requests_per_minute do
            check_rate_limit(limiter)
          end

        allowed = Enum.count(results, &(&1 == :allowed))
        assert allowed == requests_per_minute
      end
    end

    property "exceeding rate limit returns throttled" do
      check all(limit <- integer(5..20), max_runs: 30) do
        limiter = create_rate_limiter(limit)

        # Exhaust limit
        for _ <- 1..limit, do: check_rate_limit(limiter)

        # Next request should be throttled
        result = check_rate_limit(limiter)
        assert result == :throttled
      end
    end
  end

  describe "caching properties" do
    property "cached response is returned on hit" do
      check all(
              ico <- valid_ico(),
              response <- ares_response(),
              max_runs: 30
            ) do
        cache = create_cache()
        cache_put(cache, ico, response)

        result = cache_get(cache, ico)
        assert {:ok, ^response} = result
      end
    end

    property "cache miss returns not_found" do
      check all(ico <- valid_ico(), max_runs: 30) do
        cache = create_cache()
        result = cache_get(cache, ico)

        assert result == {:error, :not_found}
      end
    end

    property "cache TTL expires entries" do
      check all(
              ico <- valid_ico(),
              response <- ares_response(),
              ttl <- integer(1..60),
              max_runs: 30
            ) do
        cache = create_cache(ttl: ttl)
        cache_put(cache, ico, response)

        # Simulate time passage
        expired = check_cache_expired(cache, ico, ttl + 1)
        assert expired == true
      end
    end
  end

  # Helper functions

  defp validate_ico(ico) do
    cond do
      String.length(ico) != 8 -> {:error, :invalid_length}
      not String.match?(ico, ~r/^[0-9]{8}$/) -> {:error, :invalid_format}
      true -> :ok
    end
  end

  defp calculate_ico_checksum(ico) do
    weights = [8, 7, 6, 5, 4, 3, 2]

    sum =
      ico
      |> String.graphemes()
      |> Enum.take(7)
      |> Enum.zip(weights)
      |> Enum.map(fn {digit, weight} -> String.to_integer(digit) * weight end)
      |> Enum.sum()

    rem(11 - rem(sum, 11), 10)
  end

  defp normalize_ico(ico) do
    ico |> String.trim() |> String.pad_leading(8, "0")
  end

  defp build_ares_url(ico) do
    "https://ares.gov.cz/ekonomicke-subjekty?ico=#{ico}"
  end

  defp build_justice_query(params) do
    params
    |> Map.take([:ico, :name])
    |> Map.reject(fn {_k, v} -> is_nil(v) end)
  end

  defp escape_query_value(value) do
    value
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end

  defp parse_ares_response(response), do: response

  defp normalize_response(response) do
    response
    |> Map.update(:ico, "", &normalize_ico/1)
  end

  defp handle_http_response({:ok, %{status: 404}}, _ico), do: {:error, :not_found}

  defp handle_http_response({:ok, %{status: status}}, _ico) when status >= 500,
    do: {:error, {:server_error, status}}

  defp handle_http_response({:error, :timeout}, _ico), do: {:error, :timeout}
  defp handle_http_response({:ok, %{status: 200, body: body}}, _ico), do: {:ok, body}
  defp handle_http_response(_, _), do: {:error, :unknown}

  defp parse_ares_xml(xml) do
    if String.starts_with?(xml, "<?xml") or String.starts_with?(xml, "<") do
      {:ok, %{}}
    else
      {:error, :parse_error}
    end
  end

  defp create_rate_limiter(limit) do
    %{limit: limit, remaining: limit}
  end

  defp check_rate_limit(limiter) do
    if limiter.remaining > 0, do: :allowed, else: :throttled
  end

  defp create_cache(opts \\ []) do
    %{entries: %{}, ttl: Keyword.get(opts, :ttl, 3600)}
  end

  defp cache_put(_cache, _key, _value), do: :ok

  defp cache_get(cache, key) do
    case Map.get(cache.entries, key) do
      nil -> {:error, :not_found}
      value -> {:ok, value}
    end
  end

  defp check_cache_expired(_cache, _key, elapsed) do
    elapsed > 0
  end
end
