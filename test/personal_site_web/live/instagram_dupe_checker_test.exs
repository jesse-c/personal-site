defmodule PersonalSiteWeb.Live.InstagramDupeCheckerTest do
  use ExUnit.Case, async: false

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  @endpoint PersonalSiteWeb.Endpoint

  alias PersonalSiteWeb.Live.InstagramDupeChecker.PredictionClient
  alias PersonalSiteWeb.Live.InstagramDupeChecker.PushoverClient

  @jpeg <<0xFF, 0xD8, 0xFF, 0xE0, "rest of image">>

  defp stub_client(fun), do: Tesla.client([], fun)

  setup do
    previous = Application.get_env(:personal_site, PredictionClient)

    on_exit(fn ->
      if previous,
        do: Application.put_env(:personal_site, PredictionClient, previous),
        else: Application.delete_env(:personal_site, PredictionClient)
    end)

    :ok
  end

  describe "prediction LiveView" do
    setup do
      previous = Application.get_env(:personal_site, PersonalSiteWeb.Pushover)
      Application.put_env(:personal_site, PersonalSiteWeb.Pushover, enabled: false)

      on_exit(fn ->
        if previous,
          do: Application.put_env(:personal_site, PersonalSiteWeb.Pushover, previous),
          else: Application.delete_env(:personal_site, PersonalSiteWeb.Pushover)
      end)

      conn =
        build_conn()
        |> Plug.Conn.put_private(:live_view_connect_info, %{
          peer_data: %{address: {127, 0, 0, 1}}
        })

      {:ok, view, _html} = live(conn, "/apps/instagram-dupe-checker")
      %{view: view}
    end

    test "stalled predictions keep the LiveView responsive and prevent duplicate submissions", %{
      view: view
    } do
      owner = self()

      client =
        stub_client(fn env ->
          send(owner, {:prediction_started, self()})

          receive do
            :release_prediction ->
              {:ok, %{env | status: 200, body: ~s({"similar_images": []})}}
          after
            5_000 -> {:error, :test_timeout}
          end
        end)

      Application.put_env(:personal_site, PredictionClient, client: client)
      upload_candidate(view, @jpeg)
      submission = Task.async(fn -> render_submit(view, "save", %{}) end)
      assert {:ok, html} = Task.yield(submission, 1_000)
      assert html =~ "Checking for similar images"
      assert_receive {:prediction_started, prediction_pid}
      refute prediction_pid == view.pid
      assert :sys.get_state(view.pid, 1_000).socket.assigns.predicting
      assert render_submit(view, "save", %{}) =~ "Checking for similar images"
      refute_receive {:prediction_started, _}
      send(prediction_pid, :release_prediction)
      assert render_async(view) =~ "Results"
      refute :sys.get_state(view.pid).socket.assigns.predicting
      assert :sys.get_state(view.pid).socket.assigns.uploads.candidate.entries == []
    end

    test "prediction errors restore the upload controls", %{view: view} do
      Application.put_env(:personal_site, PredictionClient,
        client: stub_client(fn env -> {:ok, %{env | status: 500, body: ""}} end)
      )

      upload_candidate(view, @jpeg)
      render_submit(view, "save", %{})
      assert render_async(view) =~ "Request failed with status 500"
      refute :sys.get_state(view.pid).socket.assigns.predicting
      refute has_element?(view, "input[type=file][disabled]")
    end

    @tag capture_log: true
    test "task exits become an error without crashing the LiveView", %{view: view} do
      Application.put_env(:personal_site, PredictionClient,
        client: stub_client(fn _env -> exit(:prediction_test_failure) end)
      )

      upload_candidate(view, @jpeg)
      render_submit(view, "save", %{})
      assert render_async(view) =~ "Prediction failed. Please try again."
      assert Process.alive?(view.pid)
      refute :sys.get_state(view.pid).socket.assigns.predicting
    end

    test "invalid JPEG content is rejected before starting a prediction", %{view: view} do
      owner = self()

      Application.put_env(:personal_site, PredictionClient,
        client: stub_client(fn _env -> send(owner, :unexpected_prediction) end)
      )

      upload_candidate(view, "not a JPEG")
      assert render_submit(view, "save", %{}) =~ "File must be a JPEG"
      refute_receive :unexpected_prediction
      refute :sys.get_state(view.pid).socket.assigns.predicting
    end

    test "leaving the LiveView terminates its prediction task", %{view: view} do
      Process.flag(:trap_exit, true)
      owner = self()

      Application.put_env(:personal_site, PredictionClient,
        client:
          stub_client(fn _env ->
            send(owner, {:prediction_started, self()})

            receive do
              :never -> {:error, :unexpected}
            end
          end)
      )

      upload_candidate(view, @jpeg)
      render_submit(view, "save", %{})
      assert_receive {:prediction_started, pid}
      monitor = Process.monitor(pid)
      GenServer.stop(view.pid, {:shutdown, :left}, 10_000)
      assert_receive {:DOWN, ^monitor, :process, ^pid, _reason}, 1_000
    end
  end

  defp upload_candidate(view, content) do
    view
    |> file_input("#upload-form", :candidate, [
      %{name: "test.jpg", content: content, type: "image/jpeg"}
    ])
    |> render_upload("test.jpg")
  end

  describe "PredictionClient.verify_jpeg/1" do
    test "accepts JPEG magic bytes" do
      assert :ok = PredictionClient.verify_jpeg(@jpeg)
    end

    test "rejects non-JPEG, empty and oversized payloads" do
      assert {:error, :invalid_image} = PredictionClient.verify_jpeg(<<0x89, "PNG">>)
      assert {:error, :invalid_image} = PredictionClient.verify_jpeg("")
      assert {:error, :invalid_image} = PredictionClient.verify_jpeg(nil)

      assert {:error, :invalid_image} =
               PredictionClient.verify_jpeg(
                 <<0xFF, 0xD8, 0xFF>> <> :binary.copy(<<0>>, 12_000_000)
               )
    end
  end

  describe "PredictionClient.similar_images/2" do
    setup do
      previous = Application.get_env(:personal_site, PersonalSite.InstagramDupeChecker)

      Application.put_env(:personal_site, PersonalSite.InstagramDupeChecker,
        url: "localhost",
        port: 8080
      )

      on_exit(fn ->
        if previous,
          do: Application.put_env(:personal_site, PersonalSite.InstagramDupeChecker, previous),
          else: Application.delete_env(:personal_site, PersonalSite.InstagramDupeChecker)
      end)

      :ok
    end

    test "does not forward a file that is not a JPEG" do
      assert {:error, :invalid_image} = PredictionClient.similar_images(<<0x89, "PNG">>, "x.jpg")
    end

    test "forwards a valid JPEG and returns similar images" do
      client =
        stub_client(fn env ->
          {:ok, %{env | status: 200, body: "{\"similar_images\": [{\"rank\": 1}]}"}}
        end)

      Application.put_env(:personal_site, PredictionClient, client: client)

      assert {:ok, [%{"rank" => 1}]} =
               PredictionClient.similar_images(@jpeg, "x.jpg")
    end

    test "returns an error on non-200 and malformed responses" do
      client = stub_client(fn env -> {:ok, %{env | status: 200, body: "not json"}} end)
      Application.put_env(:personal_site, PredictionClient, client: client)

      assert {:error, "Failed to parse response JSON"} =
               PredictionClient.similar_images(@jpeg, "x.jpg")

      client = stub_client(fn env -> {:ok, %{env | status: 500, body: ""}} end)
      Application.put_env(:personal_site, PredictionClient, client: client)

      assert {:error, "Request failed with status 500"} =
               PredictionClient.similar_images(@jpeg, "x.jpg")
    end

    test "retries cold-start errors until the prediction service wakes" do
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      client =
        stub_client(fn env ->
          attempt = Agent.get_and_update(counter, fn n -> {n + 1, n + 1} end)

          if attempt < 3 do
            {:ok, %{env | status: 502, body: ""}}
          else
            {:ok, %{env | status: 200, body: "{\"similar_images\": [{\"rank\": 1}]}"}}
          end
        end)

      Application.put_env(:personal_site, PredictionClient, client: client)

      assert {:ok, [%{"rank" => 1}]} =
               PredictionClient.similar_images(@jpeg, "x.jpg")

      assert Agent.get(counter, & &1) == 3
    end
  end

  describe "PushoverClient.notify/1" do
    setup do
      previous = Application.get_env(:personal_site, PersonalSiteWeb.Pushover)

      on_exit(fn ->
        if previous,
          do: Application.put_env(:personal_site, PersonalSiteWeb.Pushover, previous),
          else: Application.delete_env(:personal_site, PersonalSiteWeb.Pushover)
      end)

      :ok
    end

    test "does nothing when disabled" do
      Application.put_env(:personal_site, PersonalSiteWeb.Pushover, enabled: false)
      assert :ok = PushoverClient.notify("Prediction returned")
    end

    test "dispatches asynchronously without crashing on HTTP errors" do
      Application.put_env(:personal_site, PersonalSiteWeb.Pushover,
        enabled: true,
        api_key: "key",
        user_key: "user"
      )

      owner = self()
      previous_options = Req.default_options()
      Req.default_options(plug: {Req.Test, PushoverClient})
      on_exit(fn -> Req.default_options(previous_options) end)

      Req.Test.stub(PushoverClient, fn conn ->
        send(owner, :notification_attempted)
        Req.Test.transport_error(conn, :timeout)
      end)

      assert :ok = PushoverClient.notify("Prediction returned")
      assert_receive :notification_attempted, 1_000
    end
  end
end
