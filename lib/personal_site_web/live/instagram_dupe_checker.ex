defmodule PersonalSiteWeb.Live.InstagramDupeChecker do
  @moduledoc """
  The app page for the Instagram dupe checker.
  """

  use PersonalSiteWeb, :live_view

  require Logger

  alias PersonalSiteWeb.Live.InstagramDupeChecker.PredictionClient
  alias PersonalSiteWeb.Live.InstagramDupeChecker.PushoverClient

  def inner_mount(_params, _session, socket) do
    {
      :ok,
      socket
      |> assign(response: nil, predicting: false)
      |> assign(page_title: "Instagram Dupe Checker")
      |> allow_upload(
        :candidate,
        accept: ~w(.jpg .jpeg),
        max_entries: 1,
        max_file_size: PredictionClient.max_file_size()
      )
    }
  end

  @impl Phoenix.LiveView
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} users={@users}>
      <div class="space-y-3 md:w-1/2 md:max-w-1/2">
        <h1 class="text-lg">Instagram dupe checker</h1>
        <p class="text-sm">
          Upload an image to find the likelihood of me having a posted a picture like this, including similar photos.
        </p>
        <div
          class="lg:w-1/2 font-normal mb-8 p-3 rounded-sm border border-black dark:border-white"
          phx-drop-target={@uploads.candidate.ref}
        >
          <form id="upload-form" phx-submit="save" phx-change="validate" class="space-y-3">
            <.live_file_input
              upload={@uploads.candidate}
              disabled={@predicting}
              class="rounded-sm text-sm block"
            />

            <button
              type="submit"
              disabled={@predicting or length(@uploads.candidate.entries) == 0}
              class="border border-solid rounded-sm border-black dark:border-white hover:bg-black dark:hover:bg-white text-black dark:text-white hover:text-white dark:hover:text-black transition-colors py-1 px-1 text-xs max-w-fit disabled:opacity-50 disabled:cursor-not-allowed"
            >
              Upload
            </button>
            <%= if length(@uploads.candidate.entries) > 0 do %>
              <div class="text-sm space-y-3">
                <hr class="border-dashed" />
                <h2 class="text-md">Candidate</h2>
                <%= for entry <- @uploads.candidate.entries do %>
                  <div class="gap-3 text-sm flex flex-col md:flex-row">
                    <div class="w-100 lg:w-50">
                      <span>{String.slice(entry.client_name, 0..9)}&hellip;</span>
                    </div>
                    <div class="w-100 lg:w-50">
                      <progress value={entry.progress} max="100">{entry.progress}%</progress>
                      <button
                        type="button"
                        phx-click="cancel-upload"
                        phx-value-ref={entry.ref}
                        aria-label="cancel"
                      >
                        &times;
                      </button>
                    </div>
                  </div>
                  <%= for err <- upload_errors(@uploads.candidate, entry) do %>
                    <p class="alert alert-danger">{error_to_string(err)}</p>
                  <% end %>
                  <figure>
                    <.live_img_preview entry={entry} />
                  </figure>
                <% end %>
                <%= for err <- upload_errors(@uploads.candidate) do %>
                  <p class="alert alert-danger">{error_to_string(err)}</p>
                <% end %>
              </div>
            <% end %>
          </form>
        </div>
        <p :if={@predicting} role="status" class="text-sm">Checking for similar images…</p>
        <%= if @response do %>
          <h2 class="text-md">Results</h2>
          <%= case @response do %>
            <% [{:ok, similar_images}] -> %>
              <div class="gap-3 text-sm flex flex-col md:flex-row">
                <%= for image <- similar_images do %>
                  <div class="w-full lg:w-1/5 p-3 rounded-sm border border-dashed border-black dark:border-white space-y-3">
                    <span>#{image["rank"]}</span>
                    <img
                      src={"data:image/jpeg;base64,#{image["image_base64"]}"}
                      class="object-contain"
                    />
                  </div>
                <% end %>
              </div>
            <% [{:error, message}] -> %>
              <p class="alert alert-danger">Error: {message}</p>
            <% [] -> %>
              <p class="text-sm">No results</p>
          <% end %>
        <% end %>
      </div>
    </Layouts.app>
    """
  end

  @impl Phoenix.LiveView
  def handle_event("validate", _params, socket) do
    {:noreply, socket}
  end

  @impl Phoenix.LiveView
  def handle_event("cancel-upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :candidate, ref)}
  end

  @impl Phoenix.LiveView
  def handle_event("save", _params, %{assigns: %{predicting: true}} = socket) do
    {:noreply, socket}
  end

  def handle_event("save", _params, socket) do
    if rate_limited?(socket) do
      socket =
        socket
        |> clear_flash()
        |> put_flash(:error, "Try again later!")

      {:noreply, socket}
    else
      # Consume the upload while its temporary file exists. Only the bytes and
      # filename cross into the task; LiveView owns cleanup of the upload file.
      candidates =
        consume_uploaded_entries(socket, :candidate, fn %{path: path}, _entry ->
          {:ok, read_candidate(path)}
        end)

      case candidates do
        [{:ok, data, filename}] ->
          {:noreply,
           socket
           |> assign(predicting: true, response: nil)
           |> start_async(:prediction, fn -> PredictionClient.similar_images(data, filename) end)}

        [{:error, _reason} = error] ->
          {:noreply, assign(socket, :response, [error])}

        [] ->
          {:noreply, socket}
      end
    end
  end

  @impl Phoenix.LiveView
  def handle_async(:prediction, {:ok, response}, socket) do
    PushoverClient.notify("Prediction returned")
    print_prediction(response)
    {:noreply, assign(socket, predicting: false, response: [response])}
  end

  def handle_async(:prediction, {:exit, reason}, socket) do
    Logger.warning("Prediction task failed: #{inspect(reason)}")

    {:noreply,
     assign(socket,
       predicting: false,
       response: [{:error, "Prediction failed. Please try again."}]
     )}
  end

  defp rate_limited?(socket) do
    case socket.assigns[:client_ip] do
      ip when is_binary(ip) ->
        match?(
          {:deny, _ms_until_next_window},
          PersonalSite.RateLimit.hit("dupe_check:#{ip}", :timer.minutes(10), 10)
        )

      _ ->
        true
    end
  end

  defp read_candidate(path) do
    with {:ok, data} <- File.read(path),
         :ok <- PredictionClient.verify_jpeg(data) do
      {:ok, data, Path.basename(path)}
    else
      {:error, :invalid_image} ->
        {:error, "File must be a JPEG under #{PredictionClient.max_file_size_label()}"}

      {:error, reason} ->
        {:error, "Could not read upload: #{inspect(reason)}"}
    end
  end

  defp print_prediction(response)

  defp print_prediction({:ok, similar_images}) do
    IO.puts("Successfully retrieved similar images:")

    Enum.each(similar_images, fn image ->
      IO.puts("Rank: #{image["rank"]}")
      IO.puts("Filename: #{image["filename"]}")
      IO.puts("Similarity: #{image["similarity_percentage"]}%")
      IO.puts("Base64: #{String.slice(image["image_base64"], 0, 10)}")
      IO.puts("---")
    end)
  end

  defp print_prediction({:error, message}) do
    IO.puts("Error: #{message}")
  end

  defp error_to_string(error)
  defp error_to_string(:too_large), do: "Too large"
  defp error_to_string(:too_many_files), do: "You have selected too many files"
  defp error_to_string(:not_accepted), do: "You have selected an unacceptable file type"
end
