defmodule PersonalSiteWeb.Live.InstagramDupeCheckerTest do
  use ExUnit.Case, async: false

  alias PersonalSiteWeb.Live.InstagramDupeChecker.PredictionClient
  alias PersonalSiteWeb.Live.InstagramDupeChecker.PushoverClient

  @jpeg <<0xFF, 0xD8, 0xFF, 0xE0, "rest of image">>

  defp stub_client(fun), do: Tesla.client([], fun)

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

      Req.Test.stub(PushoverClient, fn conn ->
        Req.Test.transport_error(conn, :timeout)
      end)

      assert :ok = PushoverClient.notify("Prediction returned")
    end
  end
end
