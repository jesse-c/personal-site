defmodule PersonalSite.Shoutbox do
  @moduledoc """
  A shoutbox in the spirit of the early 2000s.

  Shouts are persisted in Redis and cached in the GenServer, bounded by the
  configured `:max` size. Persistence and notifications are handled
  defensively so malformed input or downstream failures cannot crash the
  server.
  """

  use GenServer

  require Logger

  alias PersonalSite.Redis
  alias PersonalSite.Shoutbox.Shout

  @topic "shoutbox"
  @connection_topic "shoutbox:connection"
  @health_check_interval 5_000

  def topic, do: @topic
  def connection_topic, do: @connection_topic

  # Client

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stores a new shout. Invalid or empty messages are ignored.
  """
  @spec new(term(), term(), term()) :: :ok
  def new(name, timestamp, message) do
    case Shout.new(name, timestamp, message) do
      {:ok, shout} -> GenServer.call(__MODULE__, {:new, shout})
      :error -> :ok
    end
  end

  @doc """
  Lists the currently cached shouts, newest first.
  """
  @spec list() :: [Shout.t()]
  def list(), do: GenServer.call(__MODULE__, :list)

  @doc """
  Checks whether Redis is connected.
  """
  @spec connected?() :: boolean()
  def connected?(), do: GenServer.call(__MODULE__, :connected?)

  @doc """
  Clears all shouts from Redis and the cache.
  """
  @spec clear() :: :ok
  def clear(), do: GenServer.call(__MODULE__, :clear)

  # Server (callbacks)

  @impl true
  def init(_opts) do
    schedule_health_check()

    {:ok, %{shouts: [], connected?: false}, {:continue, {:load, 0}}}
  end

  @impl true
  def handle_continue({:load, attempt_n}, state) do
    if attempt_n < connection_attempts() do
      case Redis.command(["LRANGE", "shouts", 0, -1]) do
        {:ok, value} ->
          shouts = value |> decode_shouts() |> Enum.take(max_shouts())
          broadcast_connection_status(true)

          {:noreply, %{state | shouts: shouts, connected?: true}}

        {:error, error} ->
          Logger.debug("failed to load shouts: #{inspect(error)}")
          {:noreply, state, {:continue, {:load, attempt_n + 1}}}
      end
    else
      Logger.debug("load attempt threshold reached")
      broadcast_connection_status(false)
      {:noreply, state}
    end
  end

  @impl true
  def handle_call({:new, shout}, _from, state) do
    persist(shout)
    notify(shout)

    shouts = [shout | state.shouts]
    if length(shouts) > max_shouts(), do: trim()
    shouts = Enum.take(shouts, max_shouts())

    {:reply, :ok, %{state | shouts: shouts}}
  end

  @impl true
  def handle_call(:list, _from, state), do: {:reply, state.shouts, state}

  @impl true
  def handle_call(:connected?, _from, state), do: {:reply, state.connected?, state}

  @impl true
  def handle_call(:clear, _from, state) do
    case Redis.command(["DEL", "shouts"]) do
      {:ok, _} -> :ok
      {:error, error} -> Logger.debug("failed to clear shouts in Redis: #{inspect(error)}")
    end

    {:reply, :ok, %{state | shouts: []}}
  end

  @impl true
  def handle_info(:health_check, state) do
    connected? =
      case Redis.command(["PING"]) do
        {:ok, "PONG"} -> true
        _ -> false
      end

    if connected? != state.connected? do
      broadcast_connection_status(connected?)
    end

    schedule_health_check()
    {:noreply, %{state | connected?: connected?}}
  end

  defp decode_shouts(values) do
    Enum.flat_map(values, fn value ->
      case Shout.decode(value) do
        {:ok, shout} ->
          [shout]

        :error ->
          Logger.warning("skipping malformed shout in Redis")
          []
      end
    end)
  end

  defp persist(shout) do
    with {:ok, json} <- Shout.encode(shout) do
      case Redis.command(["LPUSH", "shouts", json]) do
        {:ok, _} -> :ok
        {:error, error} -> Logger.debug("failed to store shout in Redis: #{inspect(error)}")
      end
    end
  end

  defp trim do
    case Redis.command(["LTRIM", "shouts", 0, max_shouts() - 1]) do
      {:ok, _} -> :ok
      {:error, error} -> Logger.debug("failed to trim shouts: #{inspect(error)}")
    end
  end

  defp notify(shout) do
    message =
      "shout sent from #{shout.name} at #{DateTime.to_iso8601(shout.timestamp)}: #{shout.message}"

    Logger.debug(message)

    pushover = Application.get_env(:personal_site, PersonalSiteWeb.Pushover) || []

    if Keyword.get(pushover, :enabled, false) do
      payload = %{
        token: Keyword.get(pushover, :api_key),
        user: Keyword.get(pushover, :user_key),
        message: message
      }

      case Task.Supervisor.start_child(PersonalSite.TaskSupervisor, fn ->
             Req.post("https://api.pushover.net/1/messages.json", json: payload)
           end) do
        {:ok, _pid} -> :ok
        {:error, reason} -> Logger.warning("failed to notify Pushover: #{inspect(reason)}")
      end
    end

    :ok
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  defp broadcast_connection_status(connected?) do
    Phoenix.PubSub.broadcast(
      PersonalSite.PubSub,
      @connection_topic,
      {:connection_status, connected?}
    )
  end

  defp max_shouts, do: Application.get_env(:personal_site, __MODULE__)[:max]

  defp connection_attempts,
    do: Application.get_env(:personal_site, PersonalSite.Redis)[:connection_attempts] || 0
end
