defmodule PrismaticIsds.Types.DataBox do
  @moduledoc "Represents an ISDS data box (datova schranka)."

  defstruct [
    :id,
    :type,
    :name,
    :ico,
    :birth_date,
    :address_street,
    :address_city,
    :address_zip,
    :address_state,
    :nationality,
    :email,
    :phone,
    :active,
    :open_addressing,
    :raw
  ]

  @type box_type :: :OVM | :PO | :PFO | :FO

  @type t :: %__MODULE__{
          id: String.t() | nil,
          type: box_type() | nil,
          name: String.t() | nil,
          ico: String.t() | nil,
          birth_date: Date.t() | nil,
          address_street: String.t() | nil,
          address_city: String.t() | nil,
          address_zip: String.t() | nil,
          address_state: String.t() | nil,
          nationality: String.t() | nil,
          email: String.t() | nil,
          phone: String.t() | nil,
          active: boolean() | nil,
          open_addressing: boolean() | nil,
          raw: map() | nil
        }

  @doc "Parses a box type string into an atom."
  @spec parse_type(String.t() | nil) :: box_type() | nil
  def parse_type("OVM"), do: :OVM
  def parse_type("PO"), do: :PO
  def parse_type("PFO"), do: :PFO
  def parse_type("FO"), do: :FO
  def parse_type(_), do: nil
end
