defmodule Prismatic.GoldenPath.InputNormalizer do
  @moduledoc """
  Normalizes and classifies input for Golden Path investigations.

  Detects identifier types (email, domain, ICO, etc.) and normalizes
  them for consistent processing through the intelligence pipeline.
  """

  @type identifier_type :: :email | :domain | :ico | :phone | :ip | :person
  @type normalized_result ::
          {:ok,
           %{
             type: identifier_type(),
             value: String.t(),
             domain: String.t() | nil,
             metadata: map()
           }}
          | {:error, term()}

  @doc """
  Normalizes the input and detects its type.

  ## Examples

      iex> InputNormalizer.normalize("jan@company.cz")
      {:ok, %{type: :email, value: "jan@company.cz"}}

      iex> InputNormalizer.normalize("12345678")
      {:ok, %{type: :ico, value: "12345678"}}
  """
  @spec normalize(String.t()) :: normalized_result()
  def normalize(input) when is_binary(input) do
    input = String.trim(input)

    cond do
      email?(input) ->
        email_domain = extract_email_domain(input)

        {:ok,
         %{
           type: :email,
           value: String.downcase(input),
           domain: email_domain,
           metadata: %{original: input}
         }}

      ico?(input) ->
        {:ok,
         %{type: :ico, value: normalize_ico(input), domain: nil, metadata: %{original: input}}}

      domain?(input) ->
        {:ok,
         %{
           type: :domain,
           value: String.downcase(input),
           domain: String.downcase(input),
           metadata: %{original: input}
         }}

      ip?(input) ->
        {:ok, %{type: :ip, value: input, domain: nil, metadata: %{original: input}}}

      phone?(input) ->
        {:ok,
         %{type: :phone, value: normalize_phone(input), domain: nil, metadata: %{original: input}}}

      true ->
        # Default to person/general search
        {:ok, %{type: :person, value: input, domain: nil, metadata: %{original: input}}}
    end
  end

  def normalize(_), do: {:error, :invalid_input}

  # Detection helpers
  defp email?(input), do: String.contains?(input, "@") and String.contains?(input, ".")

  defp ico?(input) do
    cleaned = String.replace(input, ~r/\s+/, "")
    String.match?(cleaned, ~r/^\d{8}$/)
  end

  defp domain?(input) do
    not String.contains?(input, "@") and
      String.contains?(input, ".") and
      String.match?(
        input,
        ~r/^[a-zA-Z0-9]([a-zA-Z0-9\-]*[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9\-]*[a-zA-Z0-9])?)+$/
      )
  end

  defp ip?(input) do
    case :inet.parse_address(String.to_charlist(input)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  defp phone?(input) do
    cleaned = String.replace(input, ~r/[\s\-\(\)]+/, "")
    String.match?(cleaned, ~r/^\+?\d{9,15}$/)
  end

  # Normalization helpers
  defp normalize_ico(input), do: String.replace(input, ~r/\s+/, "")

  defp normalize_phone(input), do: String.replace(input, ~r/[\s\-\(\)]+/, "")

  defp extract_email_domain(email) do
    case String.split(email, "@") do
      [_, domain] -> String.downcase(domain)
      _ -> nil
    end
  end
end
