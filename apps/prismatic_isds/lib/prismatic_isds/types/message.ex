defmodule PrismaticIsds.Types.Message do
  @moduledoc "Represents an ISDS data message."

  defstruct [
    :id,
    :sender_id,
    :sender_name,
    :sender_address,
    :sender_type,
    :recipient_id,
    :recipient_name,
    :recipient_address,
    :recipient_type,
    :subject,
    :personal_delivery,
    :to_hands,
    :status,
    :sent_at,
    :delivered_at,
    :accepted_at,
    :attachments,
    :size,
    :hash,
    :raw
  ]

  @type t :: %__MODULE__{
          id: String.t() | nil,
          sender_id: String.t() | nil,
          sender_name: String.t() | nil,
          sender_address: String.t() | nil,
          sender_type: String.t() | nil,
          recipient_id: String.t() | nil,
          recipient_name: String.t() | nil,
          recipient_address: String.t() | nil,
          recipient_type: String.t() | nil,
          subject: String.t() | nil,
          personal_delivery: boolean(),
          to_hands: String.t() | nil,
          status: non_neg_integer() | nil,
          sent_at: DateTime.t() | nil,
          delivered_at: DateTime.t() | nil,
          accepted_at: DateTime.t() | nil,
          attachments: [PrismaticIsds.Types.Attachment.t()],
          size: non_neg_integer() | nil,
          hash: String.t() | nil,
          raw: map() | nil
        }
end
