defmodule PrismaticIsds.Soap.Envelope do
  @moduledoc """
  Builds SOAP 1.1 envelopes for ISDS v20 operations.
  """

  @doc """
  Wraps operation body XML in a SOAP envelope with ISDS namespace.
  """
  @spec build(String.t(), String.t()) :: String.t()
  def build(operation, body_xml) do
    """
    <?xml version="1.0" encoding="UTF-8"?>\
    <soap:Envelope xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/" \
    xmlns:isds="http://isds.czechpoint.cz/v20">\
    <soap:Body>\
    <isds:#{xml_escape(operation)}>#{body_xml}</isds:#{xml_escape(operation)}>\
    </soap:Body>\
    </soap:Envelope>\
    """
    |> String.trim()
  end

  @doc """
  Builds an empty SOAP envelope for operations with no input (e.g. DummyOperation).
  """
  @spec build_empty(String.t()) :: String.t()
  def build_empty(operation) do
    build(operation, "")
  end

  @doc "Escapes special XML characters in text content."
  @spec xml_escape(String.t()) :: String.t()
  def xml_escape(text) when is_binary(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&apos;")
  end

  @doc "Wraps a value in an ISDS XML element."
  @spec element(String.t(), String.t() | nil) :: String.t()
  def element(_name, nil), do: ""
  def element(name, value) do
    "<isds:#{name}>#{xml_escape(to_string(value))}</isds:#{name}>"
  end

  @doc "Wraps a value in an ISDS element with attributes."
  @spec element(String.t(), [{String.t(), String.t()}], String.t() | nil) :: String.t()
  def element(_name, _attrs, nil), do: ""
  def element(name, attrs, value) do
    attr_str = Enum.map_join(attrs, " ", fn {k, v} -> "#{k}=\"#{xml_escape(v)}\"" end)
    "<isds:#{name} #{attr_str}>#{xml_escape(to_string(value))}</isds:#{name}>"
  end
end
