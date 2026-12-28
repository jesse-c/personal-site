defmodule PersonalSite.Shoutbox.Shout do
  @moduledoc """
  A single shout stored in Redis and rendered in the UI.
  """

  @enforce_keys [:name, :message, :timestamp]
  defstruct [:name, :message, :timestamp]

  @max_name_length 64
  @max_message_length 256

  @type t :: %__MODULE__{
          name: String.t(),
          message: String.t(),
          timestamp: DateTime.t()
        }

  @doc """
  Builds a shout from user input, returning `:error` when the message is empty
  or the input is invalid.
  """
  @spec new(term(), term(), term()) :: {:ok, t()} | :error
  def new(name, timestamp, message)
      when is_binary(name) and is_binary(message) and is_struct(timestamp, DateTime) do
    message = message |> String.trim() |> String.slice(0, @max_message_length)
    name = name |> String.trim() |> String.slice(0, @max_name_length)

    if message == "" do
      :error
    else
      {:ok, %__MODULE__{name: name, message: message, timestamp: timestamp}}
    end
  end

  def new(_name, _timestamp, _message), do: :error

  @doc """
  Decodes a shout previously encoded by `encode/1`.

  Uses string keys and returns `:error` for malformed payloads; never
  creates atoms from untrusted input.
  """
  @spec decode(term()) :: {:ok, t()} | :error
  def decode(json) when is_binary(json) do
    with {:ok, %{"name" => name, "message" => message, "timestamp" => timestamp}} <-
           Jason.decode(json),
         {:ok, timestamp, _offset} <- DateTime.from_iso8601(timestamp),
         true <- is_binary(name) and is_binary(message) do
      {:ok, %__MODULE__{name: name, message: message, timestamp: timestamp}}
    else
      _ -> :error
    end
  end

  def decode(_), do: :error

  @spec encode(t()) :: {:ok, String.t()} | {:error, term()}
  def encode(%__MODULE__{} = shout) do
    Jason.encode(%{
      "name" => shout.name,
      "message" => shout.message,
      "timestamp" => DateTime.to_iso8601(shout.timestamp)
    })
  end
end
