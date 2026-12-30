defmodule PersonalSiteWeb.Live.InstagramDupeChecker.PredictionClient do
  @moduledoc """
  Client for the Instagram dupe checker prediction service.
  """

  require Logger

  # The checker is a Railway Serverless service. The first request wakes it and
  # Railway may return a 502 while the container starts, so every attempt needs
  # to leave enough time for the service's S3 and model warm-up.
  @timeout_ms 120_000
  @max_retries 3
  @max_file_size 12_000_000

  def max_file_size, do: @max_file_size

  @doc """
  Human-readable upload size cap, e.g. "12 MB".
  """
  def max_file_size_label do
    "#{@max_file_size / 1_000_000} MB"
  end

  @doc """
  Validates that `data` is a non-empty JPEG payload within the upload cap.
  """
  @spec verify_jpeg(binary()) :: :ok | {:error, :invalid_image}
  def verify_jpeg(data) when is_binary(data) and byte_size(data) in 1..@max_file_size do
    case data do
      <<0xFF, 0xD8, 0xFF, _::binary>> -> :ok
      _ -> {:error, :invalid_image}
    end
  end

  def verify_jpeg(_), do: {:error, :invalid_image}

  @spec similar_images(binary(), String.t()) :: {:ok, [map()]} | {:error, String.t() | atom()}
  def similar_images(data, filename) when is_binary(data) and byte_size(data) > 0 do
    with :ok <- verify_jpeg(data) do
      multipart =
        Tesla.Multipart.new()
        |> Tesla.Multipart.add_file_content(data, filename, name: "image")

      post_with_retry(multipart)
    end
  end

  @doc false
  def client do
    case Application.get_env(:personal_site, __MODULE__, [])[:client] do
      nil -> Tesla.client(middleware(), adapter())
      client -> client
    end
  end

  @doc false
  def endpoint do
    config = Application.get_env(:personal_site, PersonalSite.InstagramDupeChecker) || []

    case {Keyword.get(config, :url), Keyword.get(config, :port)} do
      {url, port} when is_binary(url) and not is_nil(port) ->
        "http://#{url}:#{port}/predict"

      _ ->
        raise "InstagramDupeChecker url/port not configured"
    end
  end

  defp post_with_retry(multipart, attempt \\ 1) do
    case Tesla.post(client(), endpoint(), multipart) do
      {:ok, %Tesla.Env{status: 200, body: body}} ->
        decode(body)

      {:ok, %Tesla.Env{status: status}} when status in [502, 503] and attempt <= @max_retries ->
        Logger.info("Wake-up request to InstagramDupeChecker returned #{status}; retrying")
        Process.sleep(backoff(attempt))
        post_with_retry(multipart, attempt + 1)

      {:ok, %Tesla.Env{status: status}} when status in [502, 503] ->
        {:error, "Request failed with status #{status}"}

      {:ok, %Tesla.Env{status: status}} ->
        {:error, "Request failed with status #{status}"}

      {:error, error} when attempt <= @max_retries ->
        Logger.info("InstagramDupeChecker connection failed; retrying: #{inspect(error)}")
        Process.sleep(backoff(attempt))
        post_with_retry(multipart, attempt + 1)

      {:error, error} ->
        {:error, "Request failed: #{inspect(error)}"}
    end
  end

  defp backoff(attempt), do: 1_000 * attempt

  @doc false
  def middleware do
    [
      Tesla.Middleware.Logger,
      {Tesla.Middleware.Timeout, timeout: @timeout_ms}
    ]
  end

  @doc false
  def adapter do
    {Tesla.Adapter.Hackney,
     transport_opts: [inet6: true], recv_timeout: @timeout_ms, connect_timeout: 5_000}
  end

  defp decode(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, %{"similar_images" => similar_images}} when is_list(similar_images) ->
        {:ok, similar_images}

      {:ok, _} ->
        {:error, "Unexpected response payload"}

      {:error, _} ->
        {:error, "Failed to parse response JSON"}
    end
  end

  defp decode(_), do: {:error, "Failed to parse response JSON"}
end
