defmodule PrismaticCrisis.CommunicationHub do
  @moduledoc """
  Inter-agency communication management and coordination.

  Manages message routing between agencies during emergency response exercises,
  including message creation, priority handling, and delivery status tracking.
  """

  @spec send_message(String.t(), map()) :: {:ok, map()} | {:error, String.t()}
  def send_message(exercise_id, message_params)
      when is_binary(exercise_id) and is_map(message_params) do
    case Map.get(message_params, "content") do
      nil ->
        {:error, "message content is required"}

      "" ->
        {:error, "message content cannot be empty"}

      content ->
        message = %{
          id: generate_message_id(),
          exercise_id: exercise_id,
          from_agency: message_params["from"],
          to_agency: message_params["to"],
          content: content,
          priority: message_params["priority"] || "normal",
          sent_at: DateTime.utc_now(),
          delivery_status: :delivered
        }

        {:ok, message}
    end
  end

  def send_message(_exercise_id, _message_params) do
    {:error, "invalid exercise ID or message parameters"}
  end

  @spec generate_message_id() :: String.t()
  defp generate_message_id do
    "msg_#{6 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end
end
