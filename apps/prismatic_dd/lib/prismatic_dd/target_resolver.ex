# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticDd.TargetResolver do
  @moduledoc """
  Resolves arbitrary input into a typed investigation target.

  Handles input parsing, type detection, and identifier extraction for
  any subject that can be investigated: persons, companies, domains,
  IPs, emails, and raw queries.

  ## Target Types

  - `:company` - Czech ICO, company name, or business identifier
  - `:person` - Person name or personal identifier
  - `:domain` - Internet domain name
  - `:ip` - IP address (v4 or v6)
  - `:email` - Email address
  - `:query` - Untyped free-text query

  ## Usage

      iex> TargetResolver.resolve("12345678")
      {:ok, %{type: :company, query: "12345678", identifiers: %{"ico" => "12345678"}}}

      iex> TargetResolver.resolve("example.com")
      {:ok, %{type: :domain, query: "example.com", identifiers: %{}}} # REAL:DOCTEST_OK - documentation/test example

      iex> TargetResolver.resolve("Jan Novak", type: :person)
      {:ok, %{type: :person, query: "Jan Novak", identifiers: %{}}}
  """

  @type target_type :: :company | :person | :domain | :ip | :email | :query

  @type resolved_target :: %{
          type: target_type(),
          query: String.t(),
          identifiers: %{optional(String.t()) => String.t()},
          display_name: String.t()
        }

  @ico_regex ~r/^\d{8}$/
  @email_regex ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/
  @domain_regex ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/

  @doc """
  Resolves an arbitrary input string into a typed investigation target.

  ## Parameters

  - `input` - The raw input string (name, ICO, domain, email, etc.)
  - `opts` - Options to control resolution

  ## Options

  - `:type` - Force a specific target type instead of auto-detecting
  - `:identifiers` - Additional identifiers to attach (e.g., `%{"ico" => "12345678"}`)

  ## Returns

  - `{:ok, resolved_target}` - Successfully resolved target
  - `{:error, reason}` - Resolution failed
  """
  @spec resolve(String.t(), keyword()) :: {:ok, resolved_target()} | {:error, term()}
  def resolve(input, opts \\ [])

  def resolve(nil, _opts), do: {:error, :empty_input}
  def resolve("", _opts), do: {:error, :empty_input}

  def resolve(input, opts) when is_binary(input) do
    input = String.trim(input)

    if input == "" do
      {:error, :empty_input}
    else
      forced_type = Keyword.get(opts, :type)
      extra_identifiers = Keyword.get(opts, :identifiers, %{})

      {detected_type, identifiers} =
        if forced_type do
          {forced_type, detect_identifiers(input, forced_type)}
        else
          detect_type_and_identifiers(input)
        end

      merged_identifiers = Map.merge(identifiers, extra_identifiers)

      target = %{
        type: detected_type,
        query: input,
        identifiers: merged_identifiers,
        display_name: build_display_name(input, detected_type, merged_identifiers)
      }

      {:ok, target}
    end
  end

  def resolve(_input, _opts), do: {:error, :invalid_input}

  @doc """
  Detects the target type from an input string without resolving fully.

  ## Examples

      iex> TargetResolver.detect_type("12345678")
      :company

      iex> TargetResolver.detect_type("user@example.com")
      :email
  """
  @spec detect_type(String.t()) :: target_type()
  def detect_type(input) when is_binary(input) do
    input = String.trim(input)
    {type, _identifiers} = detect_type_and_identifiers(input)
    type
  end

  @doc """
  Returns the entity type that should be created for a given target type.

  Maps investigation target types to DD entity types.
  """
  @spec entity_type_for(target_type()) :: PrismaticDd.Entity.entity_type()
  def entity_type_for(:company), do: :company
  def entity_type_for(:person), do: :person
  def entity_type_for(:domain), do: :domain
  def entity_type_for(:ip), do: :asset
  def entity_type_for(:email), do: :person
  def entity_type_for(:query), do: :document

  @doc """
  Returns available target types for display in the UI.
  """
  @spec available_types() :: [{target_type(), String.t()}]
  def available_types do
    [
      {:company, "Company (ICO or name)"},
      {:person, "Person (name)"},
      {:domain, "Domain"},
      {:email, "Email address"},
      {:ip, "IP address"},
      {:query, "Free-text query"}
    ]
  end

  # -- Private --

  @spec detect_type_and_identifiers(String.t()) :: {target_type(), map()}
  defp detect_type_and_identifiers(input) do
    cond do
      ico?(input) ->
        {:company, %{"ico" => input}}

      ip_address?(input) ->
        {:ip, %{}}

      email?(input) ->
        {:email, %{"email" => input}}

      domain?(input) ->
        {:domain, %{"domain" => input}}

      true ->
        # Heuristic: if input looks like it could be a company name
        # (contains typical company suffixes), treat as company
        if company_name?(input) do
          {:company, %{}}
        else
          {:query, %{}}
        end
    end
  end

  @spec detect_identifiers(String.t(), target_type()) :: map()
  defp detect_identifiers(input, :company) do
    if ico?(input), do: %{"ico" => input}, else: %{}
  end

  defp detect_identifiers(input, :email) do
    %{"email" => input}
  end

  defp detect_identifiers(input, :domain) do
    %{"domain" => input}
  end

  defp detect_identifiers(_input, _type), do: %{}

  @spec ico?(String.t()) :: boolean()
  defp ico?(input), do: Regex.match?(@ico_regex, input)

  @spec ip_address?(String.t()) :: boolean()
  defp ip_address?(input) do
    case :inet.parse_address(String.to_charlist(input)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @spec email?(String.t()) :: boolean()
  defp email?(input), do: Regex.match?(@email_regex, input)

  @spec domain?(String.t()) :: boolean()
  defp domain?(input), do: Regex.match?(@domain_regex, input)

  @company_suffixes ~w(s.r.o. a.s. v.o.s. k.s. s.p. corp inc ltd gmbh ag sro)

  @spec company_name?(String.t()) :: boolean()
  defp company_name?(input) do
    lower = String.downcase(input)
    Enum.any?(@company_suffixes, fn suffix -> String.contains?(lower, suffix) end)
  end

  @spec build_display_name(String.t(), target_type(), map()) :: String.t()
  defp build_display_name(_input, :company, %{"ico" => ico}),
    do: "Company ICO #{ico}"

  defp build_display_name(input, :email, _identifiers),
    do: input

  defp build_display_name(input, :domain, _identifiers),
    do: input

  defp build_display_name(input, :ip, _identifiers),
    do: "IP #{input}"

  defp build_display_name(input, _type, _identifiers),
    do: input
end
