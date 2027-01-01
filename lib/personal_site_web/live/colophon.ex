defmodule PersonalSiteWeb.Live.Colophon do
  @moduledoc """
  The colophon context page.
  """

  use PersonalSiteWeb, :live_view

  def inner_mount(_params, _session, socket) do
    socket = assign(socket, page_title: "Colophon")

    {:ok, socket}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} users={@users}>
      <h1 class="text-lg">Colophon</h1>
      <h2 class="text-md">Everything about this website</h2>
      <div>
        <p class="text-sm">This will be expanded upon!</p>
      </div>
    </Layouts.app>
    """
  end
end
