defmodule PrismaticIsds.Types.DeliveryInfo do
  @moduledoc "Represents delivery confirmation information for an ISDS message."

  defstruct [:message_id, :recipient_id, :status, :events, :hash, :timestamp]

  @type event :: %{
          time: DateTime.t() | nil,
          description: String.t() | nil
        }

  @type t :: %__MODULE__{
          message_id: String.t() | nil,
          recipient_id: String.t() | nil,
          status: non_neg_integer() | nil,
          events: [event()],
          hash: String.t() | nil,
          timestamp: DateTime.t() | nil
        }
end
