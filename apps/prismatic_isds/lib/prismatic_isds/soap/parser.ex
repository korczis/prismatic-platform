defmodule PrismaticIsds.Soap.Parser do
  @moduledoc """
  Parses ISDS SOAP responses using SweetXml.

  Note: Production ISDS uses `p:` as namespace prefix for the ISDS namespace.
  All XPath queries must use `p:` prefix with add_namespace binding.
  """

  import SweetXml

  alias PrismaticIsds.Soap.Fault


  @spec parse_response(String.t()) :: {:ok, term()} | {:error, term()}
  def parse_response(xml_string) when is_binary(xml_string) do
    try do
      doc = parse(xml_string)

      case check_for_fault(doc) do
        {:fault, fault} -> {:error, {:soap_fault, fault}}
        :ok -> {:ok, doc}
      end
    rescue
      e -> {:error, {:xml_parse_error, Exception.message(e)}}
    catch
      :exit, reason -> {:error, {:xml_parse_error, inspect(reason)}}
    end
  end

  @doc """
  Extracts ISDS status from a parsed response.

  Tries both dmStatus (message ops) and dbStatus (data box ops)
  since different ISDS endpoints use different element names.
  Uses local-name() for namespace-agnostic matching.
  """
  @spec extract_status(term()) :: {String.t(), String.t()}
  def extract_status(doc) do
    # Try dmStatus first (message operations)
    dm_code = extract_local(doc, "dmStatusCode")

    if dm_code != "" do
      dm_message = extract_local(doc, "dmStatusMessage")
      {dm_code, dm_message}
    else
      # Try dbStatus (data box / account operations)
      db_code = extract_local(doc, "dbStatusCode")
      db_message = extract_local(doc, "dbStatusMessage")
      {db_code, db_message}
    end
  end

  @spec success?(String.t()) :: boolean()
  def success?(status_code) when status_code in ["0000", "0003"], do: true
  def success?(_), do: false

  @doc "Extracts text using local-name() for namespace-agnostic matching."
  @spec extract_text(term(), String.t()) :: String.t()
  def extract_text(doc, element_name) do
    extract_local(doc, element_name)
  end

  @doc "Extracts a list of elements using local-name()."
  @spec extract_list(term(), String.t()) :: [term()]
  def extract_list(doc, element_name) do
    doc |> xpath(sigil_x("//*[local-name()='#{element_name}']", ~c"le"))
  end

  @doc "Extracts multiple fields from an element."
  @spec extract_map(term(), keyword()) :: map()
  def extract_map(doc, fields) do
    Map.new(fields, fn {key, element_name} ->
      {key, extract_local(doc, element_name)}
    end)
  end

  @doc "Extracts text from the first matching element by local-name."
  @spec extract_local(term(), String.t()) :: String.t()
  def extract_local(doc, element_name) do
    doc |> xpath(sigil_x("//*[local-name()='#{element_name}']/text()", ~c"s"))
  end

  # Private

  defp check_for_fault(doc) do
    fault_code =
      doc
      |> xpath(~x"//*[local-name()='Fault']/*[local-name()='faultcode']/text()"os)

    case fault_code do
      nil -> :ok
      "" -> :ok

      code ->
        fault_string =
          doc |> xpath(~x"//*[local-name()='Fault']/*[local-name()='faultstring']/text()"os)

        detail =
          doc |> xpath(~x"//*[local-name()='Fault']/*[local-name()='detail']/text()"os)

        {:fault, %Fault{fault_code: code, fault_string: fault_string, detail: detail}}
    end
  end
end
