defmodule PersonalSite.MixProject do
  use Mix.Project

  def project do
    [
      app: :personal_site,
      version: "0.1.0",
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      listeners: [Phoenix.CodeReloader],
      compilers: [:phoenix_live_view] ++ Mix.compilers()
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {PersonalSite.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      {:lazy_html, ">= 0.1.7", only: :test},
      {:phoenix, "~> 1.8.0"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      {:phoenix_live_view, "~> 1.2", override: true},
      {:floki, ">= 0.30.0", only: :test},
      {:esbuild, "~> 0.7", runtime: Mix.env() == :dev},
      {:tailwind, "~> 0.5.3", runtime: Mix.env() == :dev},
      {:heroicons,
       github: "tailwindlabs/heroicons",
       tag: "v2.2.0",
       sparse: "optimized",
       app: false,
       compile: false,
       depth: 1},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:jason, "~> 1.4"},
      {:plug_cowboy, "~> 2.5"},
      {:mnemonic_slugs, "~> 0.0.3"},
      {:bandit, "~> 1.0-pre"},
      {:nimble_publisher, "~> 2.1"},
      {:yaml_front_matter, "~> 1.0.0"},
      {:mdex, "~> 0.14.0"},
      {:mdex_native, "~> 0.3.4"},
      {:lumis, "~> 0.9.0"},
      {:lumis_wasm_bash, "~> 0.26.0"},
      {:lumis_wasm_commonlisp, "~> 0.26.0"},
      {:lumis_wasm_diff, "~> 0.26.0"},
      {:lumis_wasm_elixir, "~> 0.26.0"},
      {:lumis_wasm_go, "~> 0.26.0"},
      {:lumis_wasm_json, "~> 0.26.0"},
      {:lumis_wasm_markdown, "~> 0.26.0"},
      {:lumis_wasm_markdown_inline, "~> 0.26.0"},
      {:lumis_wasm_python, "~> 0.26.0"},
      {:lumis_wasm_rust, "~> 0.26.0"},
      {:lumis_wasm_swift, "~> 0.26.0"},
      {:lumis_wasm_typescript, "~> 0.26.0"},
      {:slugify, "~> 1.3"},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:redix, "~> 1.1"},
      {:castore, ">= 0.0.0"},
      {:timex, "~> 3.7"},
      {:atomex, "0.5.1"},
      {:hackney, "~> 1.25"},
      {:tzdata, "~> 1.1"},
      {:hammer, "~> 7.0"},
      {:tesla, "~> 1.12"},
      {:req, "~> 0.7"},
      {:dotenvy, "~> 1.2.0"},
      {:earmark, "1.5.0-pre1", override: true},
      {:sentry, "~> 13.0"},
      {:opentelemetry, "~> 1.5"},
      {:opentelemetry_api, "~> 1.4"},
      {:opentelemetry_exporter, "~> 1.0"},
      {:opentelemetry_semantic_conventions, "~> 1.27"},
      {:opentelemetry_phoenix, "~> 2.0"},
      {:opentelemetry_bandit, "~> 0.1"}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  # For example, to install project dependencies and perform other setup tasks, run:
  #
  #     $ mix setup
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      setup: ["deps.get", "assets.setup", "assets.build"],
      "assets.setup": ["tailwind.install --if-missing", "esbuild.install --if-missing"],
      "assets.build": ["tailwind default", "esbuild default"],
      "assets.deploy": [
        "tailwind default --minify",
        "esbuild default --minify",
        "feed",
        "phx.digest"
      ],
      open: [fn _ -> Mix.shell().cmd("open http://localhost:4000") end],
      server: ["phx.server"]
    ]
  end
end
