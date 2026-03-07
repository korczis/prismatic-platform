defmodule PrismaticIsds.Soap.Namespaces do
  @moduledoc "ISDS SOAP namespace constants."

  @soap_ns "http://schemas.xmlsoap.org/soap/envelope/"
  @isds_ns "http://isds.czechpoint.cz/v20"

  def soap, do: @soap_ns
  def isds, do: @isds_ns
end
