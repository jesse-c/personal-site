defmodule PersonalSiteWeb.Live.AppsIndex do
  @moduledoc """
  The apps context index.
  """

  use PersonalSiteWeb, :live_view

  def inner_mount(_params, _session, socket) do
    {:ok, socket}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} users={@users}>
      <h1 class="text-lg">Apps</h1>
      <div class="space-y-3 md:w-1/2 md:max-w-1/2">
        <div class="text-sm">
          <.link href={~p"/apps/instagram-dupe-checker"}>
            <p class="text-md">Instagram Dupe Checker</p>
          </.link>
          <.link href={~p"/apps/kopya"}>
            <p class="text-md">Kopya</p>
          </.link>
          <.link href="https://brewfile.app" target="_blank" rel="noopener noreferrer">
            <p class="text-md">Brewfile</p>
          </.link>
          <.link href={~p"/apps/shoutbox"}>
            <p class="text-md">Shoutbox</p>
          </.link>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
