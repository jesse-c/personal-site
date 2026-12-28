defmodule PersonalSiteWeb.Presence do
  @moduledoc """
  Provides presence tracking to channels and processes.

  See the [`Phoenix.Presence`](https://hexdocs.pm/phoenix/Phoenix.Presence.html)
  docs for more details.
  """
  use Phoenix.Presence,
    otp_app: :personal_site,
    pubsub_server: PersonalSite.PubSub

  require Logger

  alias PersonalSite.Cursors

  def initialise(socket, pid) do
    Logger.debug("initialising presence")

    key = socket.id

    name =
      case get_by_key(Cursors.topic(), key) do
        %{metas: [%{name: name} | _]} when is_binary(name) -> name
        _ -> MnemonicSlugs.generate_slug()
      end

    track(pid, Cursors.topic(), key, %{
      x: nil,
      y: nil,
      name: name,
      socket_id: socket.id
    })

    %{user: name, users: users()}
  end

  @doc """
  Returns the current users as public cursor views.
  """
  def users do
    Cursors.topic()
    |> list()
    |> Enum.map(fn {key, %{metas: [meta | _]}} -> Cursors.view(meta, key) end)
  end

  def combine_presence_changes(users, joins, leaves) do
    users
    |> combine_presence_leaves(leaves)
    |> combine_presence_joins(joins)
  end

  defp combine_presence_joins(users, joins) do
    Enum.reduce(joins, users, fn {key, %{metas: [meta | _]}}, acc ->
      merge_user(acc, key, Cursors.view(meta, key))
    end)
  end

  defp merge_user(users, key, view) do
    case Enum.find(users, &(&1.socket_id == key)) do
      nil -> [view | users]
      user -> Enum.map(users, &if(&1 == user, do: view, else: &1))
    end
  end

  defp combine_presence_leaves(users, leaves) do
    Enum.reduce(leaves, users, fn {key, %{metas: [_ | _]}}, acc ->
      Enum.reject(acc, &(&1.socket_id == key))
    end)
  end
end
