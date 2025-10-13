defmodule PrismaticTest.PropertyGenerators do
  @moduledoc """
  Property-based test data generators for storage core testing.
  """

  import StreamData

  @doc "Generates valid storage keys"
  def storage_key do
    frequency([
      {3, string(:alphanumeric, min_length: 1, max_length: 50)},
      {2,
       bind(
         list_of(string(:alphanumeric, min_length: 1, max_length: 20),
           min_length: 2,
           max_length: 3
         ),
         fn parts ->
           constant(Enum.join(parts, ":"))
         end
       )},
      {1,
       bind(integer(1..999_999), fn id ->
         constant("id_#{id}")
       end)}
    ])
  end

  @doc "Generates valid storage values"
  def storage_value do
    frequency([
      {3, string(:printable, max_length: 100)},
      {2, map_of(string(:alphanumeric, min_length: 1, max_length: 10), term(), max_length: 5)},
      {2, integer()},
      {1, float()},
      {1, boolean()},
      {1, list_of(term(), max_length: 10)},
      {1, constant(nil)}
    ])
  end

  @doc "Generates key-value pairs"
  def key_value_pair do
    tuple({storage_key(), storage_value()})
  end

  @doc "Generates batch of key-value pairs"
  def key_value_batch(opts \\ []) do
    min_length = Keyword.get(opts, :min_length, 1)
    max_length = Keyword.get(opts, :max_length, 20)
    list_of(key_value_pair(), min_length: min_length, max_length: max_length)
  end

  @doc "Generates batch of storage items (alias for key_value_batch)"
  def storage_batch(opts \\ []) do
    min_size = Keyword.get(opts, :min_size, 1)
    max_size = Keyword.get(opts, :max_size, 20)
    key_value_batch(min_length: min_size, max_length: max_size)
  end
end
