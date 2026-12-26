defmodule Backpex.Metric do
  @config_schema [
    module: [
      doc: "The metric module, which implements the `Backpex.Metric` behaviour.",
      type: :atom,
      required: true
    ],
    aggregate: [
      doc: """
      The aggregate to compute, e.g. `:count` or `{:sum, :quantity}`, see the [Aggregates](#module-aggregates)
      section. Required unless the metric module implements `c:data/3` or the metric has a `:select`.
      """,
      type: :any
    ],
    where: [
      doc: """
      An expression that limits the items, e.g. `[published: true]` or `expr(likes > 10)`, see `Backpex.Expr`.
      """,
      type: :any
    ],
    ignore_filters: [
      doc:
        "The names of filters of the index view that don't limit the items, see the [Filters](#module-filters) section.",
      type: {:list, :atom}
    ],
    select: [
      doc: """
      Only for `Backpex.Adapters.Ecto`: a `dynamic` expression to select instead of an `:aggregate`, usually an
      aggregate function.
      """,
      type: :any
    ]
  ]

  @moduledoc """
  Behaviour implemented by all metrics.

  Metrics are info boxes for your resources displaying key indicators prominently on the index view in your application.
  An example could be to show the current total of all orders received today. You may create your own metrics by
  implementing this behaviour.

  See the [Metrics](metrics.md) guide for how to add metrics to a LiveResource.

  ## Aggregates

  A metric doesn't query its data itself. The adapter of the LiveResource computes it from the items on the index view,
  after search and filters, with these options of the metric:

    * `:aggregate` - `:count` for the number of items, or a tuple of `:count`, `:sum`, `:avg`, `:min` or `:max` and the
      name of a field or an expression, e.g. `{:sum, :quantity}` or `{:sum, expr(price * quantity)}`, see
      `Backpex.Expr`.
    * `:where` - an optional expression that limits the items, e.g. `[published: true]` or `expr(likes > 10)`. See
      `Backpex.Expr`.

  `Backpex.Adapters.Ecto` also takes a `:select` expression instead of an aggregate. It sees no joins. For an
  aggregate of related items, pass a path, e.g. `{:count, expr(user.id)}`, or a native expression that names the paths
  it uses as the `:aggregate`: `Backpex.Expr.native(Backpex.Adapters.Ecto, dynamic([backpex_user: u], count(u.id)),
  uses: [:user])`.

  ## Filters

  A metric covers the items after the search and the active filters of the index view. With `:ignore_filters`, it
  ignores the given filters, e.g. `ignore_filters: [:status]` for a metric of the items of every status while the index
  view shows the items of one status. The option applies to the query that `c:data/3` receives, too.

  ## Data of your own

  A metric module that gets its data in another way, e.g. from a function of your context module, implements `c:data/3`.
  Backpex then calls it instead of the adapter, with the `Backpex.Query` of the items of the index view: the items of
  the resource after the search and the active filters (except the ones of `:ignore_filters`), on all pages. It is the
  query the adapter would compute the aggregate for.

  To get these items, read the query with `Backpex.Resource.read/1`, or count them with `Backpex.Resource.count/1`:

      @impl Backpex.Metric
      def data(_metric, query, _assigns) do
        {:ok, items} = Backpex.Resource.read(query)

        items |> Enum.map(&MyApp.Orders.total/1) |> Enum.sum()
      end

  A metric that reads its data elsewhere has to limit it itself, e.g. with the search term of `query.search` and the
  values of the filters and the current user from the assigns.

  ## Configuration

  `c:Backpex.LiveResource.metrics/0` returns a keyword list with one map per metric. Backpex validates each map when
  the index view loads and raises a configuration error that names the LiveResource and the metric. Every metric
  takes these options:

  #{NimbleOptions.docs(@config_schema)}

  The metric module receives the whole map in `c:render/1` and `c:data/3`, so it can read options of its own. A
  module that implements `c:config_schema/0` returns the NimbleOptions schema of these options, as
  `Backpex.Metrics.Value` does. Backpex then validates the map against it and rejects every key that is in neither
  schema, e.g. a typo. For a module without `c:config_schema/0`, only the options above are validated and other keys
  are passed on as they are.

      @impl Backpex.Metric
      def config_schema do
        [
          label: [type: :string, required: true],
          color: [type: {:in, [:primary, :secondary]}]
        ]
      end
  """

  alias Backpex.LiveResource.Config
  alias Phoenix.LiveView.Rendered

  @typedoc """
  The aggregate a metric computes, see the [Aggregates](#module-aggregates) section. A native expression of the adapter
  (`Backpex.Expr.native/3`) stands for a whole aggregate, e.g. an aggregate function in SQL.
  """
  @type aggregate ::
          :count | {:count | :sum | :avg | :min | :max, atom() | Backpex.Expr.t()} | Backpex.Expr.Native.t()

  @doc """
  Used to render the metric as a heex template on the index views.
  """
  @callback render(assigns :: map()) :: %Rendered{}

  @callback format(data :: any(), format :: any()) :: term()

  @doc """
  Returns the data of the metric. Implement it to get the data in another way than with the `:aggregate` the adapter
  computes, see the [Data of your own](#module-data-of-your-own) section.

  Receives the metric, the query of the items of the index view (see `Backpex.Query`) and the assigns of the index view.
  """
  @callback data(metric :: map(), query :: Backpex.Query.t(), assigns :: map()) :: term()

  @doc """
  Returns the NimbleOptions schema of the options the metric module reads from its configuration map, see the
  [Configuration](#module-configuration) section.
  """
  @callback config_schema() :: keyword()

  @optional_callbacks data: 3, config_schema: 0

  # Compiled once: `NimbleOptions.validate/2` validates a keyword list schema itself on every call.
  @compiled_config_schema NimbleOptions.new!(@config_schema)

  # Backpex no longer calls `query/3` and `data/2`, so the adapter would compute other data than the metric did. Modules
  # that only declare `@behaviour Backpex.Metric` are refused when Backpex computes the metric, see
  # `Backpex.Resource.metrics/3`.
  @removed_callbacks [
    {{:query, 3}, "metrics no longer query their data"},
    {{:data, 2}, "Backpex calls data/3 with the query of the index view"}
  ]

  @doc false
  defmacro __before_compile__(env) do
    if not Module.defines?(env.module, {:data, 3}, :def) do
      for {{name, arity}, hint} <- @removed_callbacks, Module.defines?(env.module, {name, arity}, :def) do
        raise CompileError,
          file: env.file,
          description: """
          #{inspect(env.module)} defines #{name}/#{arity}, but #{hint}. Implement Backpex.Metric.data/3 instead, see \
          the guide on upgrading to v0.26.
          """
      end
    end

    :ok
  end

  @doc false
  def validate_configs!(metrics, live_resource) do
    Config.validate_each!(metrics, "metric", "metrics/0", live_resource, &validate_options/1)
  end

  defp validate_options(options) do
    with {:ok, validated_options} <- Config.validate_options(options, @config_schema, @compiled_config_schema) do
      if options[:aggregate] || options[:select] || own_data?(options[:module]) do
        {:ok, validated_options}
      else
        message = "required :aggregate option not found, received options: #{inspect(Keyword.keys(options))}"

        {:error, %NimbleOptions.ValidationError{key: :aggregate, message: message}}
      end
    end
  end

  # `data/2` is a removed callback, for which `Backpex.Resource.metrics/3` raises with a hint.
  defp own_data?(module), do: function_exported?(module, :data, 3) or function_exported?(module, :data, 2)

  @doc """
  Determine if metrics are visible for given live_resource.
  """
  def metrics_visible?(%{} = visibility, resource) when is_atom(resource) do
    metrics_visible?(visibility, Atom.to_string(resource))
  end

  def metrics_visible?(%{} = visibility, resource) do
    Map.get(visibility, resource, true)
  end
end
