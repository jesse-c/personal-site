defmodule PersonalSiteWeb.Live.InstagramDupeChecker.PushoverClient do
  @moduledoc """
  Asynchronously sends Pushover notifications.
  """

  require Logger

  @url "https://api.pushover.net/1/messages.json"

  @doc """
  Sends `message` to Pushover if notifications are enabled.

  Runs in a supervised task with non-bang `Req.post/2` so latency or errors
  never block or crash the caller.
  """
  @spec notify(String.t()) :: :ok
  def notify(message) when is_binary(message) do
    config = Application.get_env(:personal_site, PersonalSiteWeb.Pushover) || []

    if Keyword.get(config, :enabled, false) do
      payload = %{
        token: Keyword.get(config, :api_key),
        user: Keyword.get(config, :user_key),
        message: message
      }

      start_notification(payload)
    else
      :ok
    end
  end

  defp start_notification(payload) do
    case Task.Supervisor.start_child(PersonalSite.TaskSupervisor, fn ->
           post(payload)
         end) do
      {:ok, _pid} ->
        :ok

      {:error, reason} ->
        Logger.warning("Failed to start Pushover notification: #{inspect(reason)}")
        :ok
    end
  end

  defp post(payload) do
    case Req.post(@url, json: payload) do
      {:ok, %{status: status}} when status in 200..299 ->
        :ok

      {:ok, %{status: status}} ->
        Logger.warning("Pushover notification failed with status #{status}")

      {:error, reason} ->
        Logger.warning("Pushover notification error: #{inspect(reason)}")
    end
  end
end
