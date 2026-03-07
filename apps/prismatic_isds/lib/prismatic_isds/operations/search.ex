defmodule PrismaticIsds.Operations.Search do
  @moduledoc """
  ISDS data box search operations (/DS/df endpoint).
  """

  import SweetXml

  alias PrismaticIsds.Config
  alias PrismaticIsds.Soap.{Client, Envelope, Parser}
  alias PrismaticIsds.Types.DataBox

  @spec find_data_box(keyword()) :: {:ok, [DataBox.t()]} | {:error, term()}
  def find_data_box(criteria) do
    body_xml = build_find_body(criteria)

    case Client.call(Config.search_url(), "FindDataBox", body_xml) do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)

        if Parser.success?(code) do
          {:ok, parse_data_boxes(doc)}
        else
          {:error, {:isds_error, code, message}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec check_data_box(String.t()) :: {:ok, map()} | {:error, term()}
  def check_data_box(box_id) do
    body_xml = Envelope.element("dbID", box_id)

    case Client.call(Config.search_url(), "CheckDataBox", body_xml) do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)

        if Parser.success?(code) do
          {:ok, %{
            state: Parser.extract_local(doc, "dbState"),
            active: Parser.extract_local(doc, "dbState") == "1",
            effective_ovm: Parser.extract_local(doc, "dbEffectiveOVM") == "true",
            open_addressing: Parser.extract_local(doc, "dbOpenAddressing") == "true"
          }}
        else
          {:error, {:isds_error, code, message}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec isds_search(String.t(), keyword()) :: {:ok, [DataBox.t()]} | {:error, term()}
  def isds_search(query, opts \\ []) do
    page_size = Keyword.get(opts, :page_size, 20)
    page_num = Keyword.get(opts, :page, 1)

    body_xml =
      Envelope.element("searchText", query) <>
        Envelope.element("pageSize", page_size) <>
        Envelope.element("pageNumber", page_num)

    case Client.call(Config.search_url(), "ISDSSearch3", body_xml) do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)

        if Parser.success?(code) do
          {:ok, parse_data_boxes(doc)}
        else
          {:error, {:isds_error, code, message}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private

  defp build_find_body(criteria) do
    elements =
      [
        Envelope.element("dbType", Keyword.get(criteria, :type)),
        Envelope.element("dbID", Keyword.get(criteria, :id)),
        Envelope.element("firmName", Keyword.get(criteria, :name)),
        Envelope.element("ic", Keyword.get(criteria, :ico)),
        Envelope.element("pnLastName", Keyword.get(criteria, :last_name)),
        Envelope.element("pnFirstName", Keyword.get(criteria, :first_name)),
        build_birth_date(Keyword.get(criteria, :birth_date)),
        Envelope.element("adCity", Keyword.get(criteria, :city)),
        Envelope.element("adZipCode", Keyword.get(criteria, :zip))
      ]
      |> Enum.reject(&(&1 == ""))
      |> Enum.join()

    "<isds:dbOwnerInfo>#{elements}</isds:dbOwnerInfo>"
  end

  defp build_birth_date(nil), do: ""
  defp build_birth_date(%Date{} = date), do: Envelope.element("biDate", Date.to_iso8601(date))
  defp build_birth_date(date_str) when is_binary(date_str), do: Envelope.element("biDate", date_str)

  defp parse_data_boxes(doc) do
    doc
    |> xpath(~x"//*[local-name()='dbOwnerInfo']"le)
    |> Enum.map(&parse_single_box/1)
  end

  defp parse_single_box(node) do
    %DataBox{
      id: local_text(node, "dbID"),
      type: local_text(node, "dbType") |> DataBox.parse_type(),
      name: extract_name(node),
      ico: local_text(node, "ic") |> nilify(),
      address_street: local_text(node, "adStreet") |> nilify(),
      address_city: local_text(node, "adCity") |> nilify(),
      address_zip: local_text(node, "adZipCode") |> nilify(),
      address_state: local_text(node, "adState") |> nilify(),
      nationality: local_text(node, "nationality") |> nilify(),
      email: local_text(node, "email") |> nilify(),
      active: local_text(node, "dbState") == "1",
      open_addressing: local_text(node, "dbOpenAddressing") == "true"
    }
  end

  defp extract_name(node) do
    firm = local_text(node, "firmName")

    if firm != "" do
      firm
    else
      first = local_text(node, "pnFirstName")
      last = local_text(node, "pnLastName")
      String.trim("#{first} #{last}")
    end
  end

  defp local_text(node, name) do
    node |> xpath(sigil_x("./*[local-name()='#{name}']/text()", ~c"s"))
  end

  defp nilify(""), do: nil
  defp nilify(val), do: val
end
