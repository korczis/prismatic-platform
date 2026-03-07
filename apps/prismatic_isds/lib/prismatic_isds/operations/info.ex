defmodule PrismaticIsds.Operations.Info do
  @moduledoc """
  ISDS account/info operations (/DS/DsManage endpoint).

  Provides owner info, user info, and password management.
  """

  alias PrismaticIsds.Config
  alias PrismaticIsds.Soap.{Client, Parser}
  alias PrismaticIsds.Types.{DataBox, OwnerInfo}

  @spec get_owner_info_from_login() :: {:ok, OwnerInfo.t()} | {:error, term()}
  def get_owner_info_from_login do
    case Client.call_empty(Config.account_url(), "GetOwnerInfoFromLogin") do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)

        if Parser.success?(code) do
          info = parse_owner_info(doc)
          {:ok, info}
        else
          {:error, {:isds_error, code, message}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec get_password_info() :: {:ok, map()} | {:error, term()}
  def get_password_info do
    case Client.call_empty(Config.account_url(), "GetPasswordInfo") do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)

        if Parser.success?(code) do
          {:ok, %{expiration: Parser.extract_local(doc, "pswExpDate"), status_code: code, status_message: message}}
        else
          {:error, {:isds_error, code, message}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec get_user_info_from_login() :: {:ok, map()} | {:error, term()}
  def get_user_info_from_login do
    case Client.call_empty(Config.account_url(), "GetUserInfoFromLogin") do
      {:ok, doc} ->
        {code, message} = Parser.extract_status(doc)

        if Parser.success?(code) do
          {:ok, %{
            user_type: Parser.extract_local(doc, "userType"),
            first_name: Parser.extract_local(doc, "pnFirstName"),
            last_name: Parser.extract_local(doc, "pnLastName"),
            user_id: Parser.extract_local(doc, "dbID"),
            status_code: code,
            status_message: message
          }}
        else
          {:error, {:isds_error, code, message}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_owner_info(doc) do
    %OwnerInfo{
      databox_id: Parser.extract_local(doc, "dbID"),
      databox_type: Parser.extract_local(doc, "dbType") |> DataBox.parse_type(),
      ico: Parser.extract_local(doc, "ic") |> nilify(),
      firm_name: Parser.extract_local(doc, "firmName") |> nilify(),
      first_name: Parser.extract_local(doc, "pnFirstName") |> nilify(),
      last_name: Parser.extract_local(doc, "pnLastName") |> nilify(),
      middle_name: Parser.extract_local(doc, "pnMiddleName") |> nilify(),
      address_street: Parser.extract_local(doc, "adStreet") |> nilify(),
      address_city: Parser.extract_local(doc, "adCity") |> nilify(),
      address_zip: Parser.extract_local(doc, "adZipCode") |> nilify(),
      address_state: Parser.extract_local(doc, "adState") |> nilify(),
      nationality: Parser.extract_local(doc, "nationality") |> nilify(),
      email: Parser.extract_local(doc, "email") |> nilify(),
      phone: Parser.extract_local(doc, "telNumber") |> nilify(),
      registry_code: Parser.extract_local(doc, "registryCode") |> nilify()
    }
  end

  defp nilify(""), do: nil
  defp nilify(val), do: val
end
