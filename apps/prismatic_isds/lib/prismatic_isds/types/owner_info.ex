defmodule PrismaticIsds.Types.OwnerInfo do
  @moduledoc "Represents data box owner information."

  defstruct [
    :databox_id,
    :databox_type,
    :ico,
    :firm_name,
    :first_name,
    :last_name,
    :middle_name,
    :birth_date,
    :address_street,
    :address_city,
    :address_zip,
    :address_state,
    :nationality,
    :email,
    :phone,
    :identifier,
    :registry_code,
    :effective_ovm
  ]

  @type t :: %__MODULE__{
          databox_id: String.t() | nil,
          databox_type: atom() | nil,
          ico: String.t() | nil,
          firm_name: String.t() | nil,
          first_name: String.t() | nil,
          last_name: String.t() | nil,
          middle_name: String.t() | nil,
          birth_date: Date.t() | nil,
          address_street: String.t() | nil,
          address_city: String.t() | nil,
          address_zip: String.t() | nil,
          address_state: String.t() | nil,
          nationality: String.t() | nil,
          email: String.t() | nil,
          phone: String.t() | nil,
          identifier: String.t() | nil,
          registry_code: String.t() | nil,
          effective_ovm: boolean() | nil
        }
end
