defmodule Prismatic.Validation.Adapters.ReferenceNablaAdapter.Parser do
  @moduledoc """
  Parser for epistemic claims in Nabla style.

  Supports basic epistemic modalities:
  - knows: Strong epistemic commitment
  - believes: Belief with less certainty
  - doubts: Weak belief or uncertainty
  """

  @type claim :: {subject :: String.t(), modality :: atom(), proposition :: String.t()}

  @doc """
  Parse an epistemic claim.

  ## Examples

      iex> parse_claim("Alice knows that P")
      {"Alice", :knows, "P"}

      iex> parse_claim("Bob believes that the sky is blue")
      {"Bob", :believes, "the sky is blue"}

      iex> parse_claim("Carol doubts that Q")
      {"Carol", :doubts, "Q"}
  """
  @spec parse_claim(String.t()) :: claim()
  def parse_claim(claim_string) when is_binary(claim_string) do
    claim_string = String.trim(claim_string)

    # Match: Subject modality that Proposition
    modalities = ["knows", "believes", "doubts"]

    modality_found =
      Enum.find(modalities, fn mod ->
        String.contains?(claim_string, " #{mod} that ")
      end)

    case modality_found do
      nil ->
        raise ArgumentError, "Invalid claim format: #{claim_string}"

      modality ->
        pattern = " #{modality} that "

        case String.split(claim_string, pattern, parts: 2) do
          [subject, proposition] ->
            # SECURITY: Map string to whitelisted atom to prevent atom table exhaustion
            modality_atom =
              case modality do
                "knows" -> :knows
                "believes" -> :believes
                "doubts" -> :doubts
              end

            {String.trim(subject), modality_atom, String.trim(proposition)}

          _ ->
            raise ArgumentError, "Invalid claim format: #{claim_string}"
        end
    end
  end
end
