defmodule PrismaticVisitorIntelligence.SafeCandidate do
  @moduledoc """
  Stub module for safe candidate data extraction.

  Provides type-safe accessors for candidate data with nil handling.
  """

  @doc "Extracts LinkedIn URL from candidate data safely."
  @spec linkedin_url(map() | nil) :: String.t() | nil
  def linkedin_url(nil), do: nil
  def linkedin_url(%{linkedin_url: url}) when is_binary(url), do: url
  def linkedin_url(%{"linkedin_url" => url}) when is_binary(url), do: url
  def linkedin_url(_), do: nil

  @doc "Extracts email from candidate data safely."
  @spec email(map() | nil) :: String.t() | nil
  def email(nil), do: nil
  def email(%{email: email}) when is_binary(email), do: email
  def email(%{"email" => email}) when is_binary(email), do: email
  def email(_), do: nil

  @doc "Extracts phone from candidate data safely."
  @spec phone(map() | nil) :: String.t() | nil
  def phone(nil), do: nil
  def phone(%{phone: phone}) when is_binary(phone), do: phone
  def phone(%{"phone" => phone}) when is_binary(phone), do: phone
  def phone(_), do: nil
end
