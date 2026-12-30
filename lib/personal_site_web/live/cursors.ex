defmodule PersonalSiteWeb.Live.Cursors do
  @moduledoc """
  The cursors context.
  """

  use PersonalSiteWeb, :live_component

  def render(assigns) do
    ~H"""
    <div id="cursors" phx-hook="TrackClientCursor">
      <div
        :for={user <- Enum.filter(@users, &(&1.x && &1.y))}
        style={"color: #{user.hsl}; left: #{user.x}%; top: #{user.y}%"}
        class="fixed z-50 flex items-center gap-1 -translate-x-[5px] -translate-y-1/2 pointer-events-none whitespace-nowrap"
      >
        <svg
          width="10"
          height="10"
          class="shrink-0"
          xmlns="http://www.w3.org/2000/svg"
          viewBox="0 0 10 10"
        >
          <circle cx="5" cy="5" r="5" fill="currentColor" />
        </svg>
        <span
          style={"background-color: #{user.hsl};"}
          class="h-[10px] px-1 text-[10px] leading-[10px] text-white"
        >
          {user.name}
        </span>
      </div>
    </div>
    """
  end
end
