defmodule Backpex.Fields.OptionsQuery do
  @moduledoc false
  # What the relation fields share to load their options and to check submitted values against them. The options are the
  # items of `Backpex.Resource.options_query/3`.
  #
  # The assigns hold the `:field`, its `:field_options` and the `:live_resource`, and are passed to the functions of the
  # field that limit its options, e.g. its `options_filter`.

  alias Backpex.Resource
  alias Phoenix.HTML.Form

  @default_query_limit 10

  @doc """
  Whether the field searches its options on the server, i.e. its `server_search` is `true`.
  """
  def server_search?(field_options), do: Map.get(field_options, :server_search) == true

  @doc """
  The number of options a page holds with server search: the `query_limit` of the field, `#{@default_query_limit}` if
  it has none. An explicit `nil` loads every option.
  """
  def query_limit(field_options), do: Map.get(field_options, :query_limit, @default_query_limit)

  @doc """
  Refuses a `query_limit` without server search, as only server search loads the options page by page, and
  `searchable_options: false` with server search, which searches through the search input.
  """
  def validate_search!(validated_options, {name, _options} = _field, live_resource) do
    if Keyword.has_key?(validated_options, :query_limit) and validated_options[:server_search] != true do
      raise """
      Configuration error for field "#{name}" in "#{live_resource}".

      `query_limit` only applies with `server_search: true`, which loads the options page by page.
      """
    end

    if validated_options[:server_search] == true and validated_options[:searchable_options] == false do
      raise """
      Configuration error for field "#{name}" in "#{live_resource}".

      `searchable_options: false` contradicts `server_search: true`, which searches the options through the search
      input. Set `server_search: false` for a select without a search input.
      """
    end

    validated_options
  end

  @doc """
  Whether the field renders `Backpex.HTML.Combobox.combobox/1` with a search input instead of
  `Backpex.HTML.Combobox.select/1`: with server search, which needs the search input, or with `searchable_options:
  true`, which defaults to `default`. It never depends on the number of options, so a field renders the same component
  for every item and tenant.
  """
  def search?(field_options, default \\ false) do
    server_search?(field_options) or Map.get(field_options, :searchable_options, default) == true
  end

  @doc """
  Loads the options of the field as `{label, value}` tuples.

  These criteria limit the options:

    * `:search` - only the options whose `:search_by` contains this string, ignoring case. Ignored if it is `nil` or
      blank.
    * `:ids` - only the options whose `:value` is one of these values.
    * `:offset` and `:limit` - skip and limit the options. Ignored if they are `nil`. The pages follow the order of the
      options, so options without an order may return pages that overlap or skip options.

  The `opts` tell how the field reads its options:

    * `:label` and `:value` - the fields of an option that are its label and value.
    * `:search_by` - the field or computed value of an option that `:search` is matched against.
  """
  def list(assigns, criteria, opts) do
    assigns
    |> all(criteria, opts)
    |> Enum.map(&to_option(&1, opts))
  end

  @doc """
  Loads all options of many assigns at once, e.g. of every row of the index view. Takes a map of keys to assigns and
  returns a map of the same keys to the options. Equal options are loaded only once.
  """
  def list_by_key(assigns_by_key, _opts) when assigns_by_key == %{}, do: %{}

  def list_by_key(assigns_by_key, opts) do
    [%{field: field, live_resource: live_resource} | _rest] = Map.values(assigns_by_key)
    {:ok, records_by_key} = Resource.list_options_by_key(field, [], assigns_by_key, live_resource)

    Map.new(records_by_key, fn {key, records} -> {key, Enum.map(records, &to_option(&1, opts))} end)
  end

  @doc """
  Loads the records of the options that `list/3` returns.
  """
  def all(%{field: field, live_resource: live_resource} = assigns, criteria, opts) do
    criteria = Keyword.merge(criteria, key: opts[:value], search_by: opts[:search_by])
    {:ok, records} = Resource.list_options(field, criteria, assigns, live_resource)

    records
  end

  @doc """
  Returns the record as a `{label, value}` option.
  """
  def to_option(record, opts), do: {Map.get(record, opts[:label]), Map.fetch!(record, opts[:value])}

  @doc """
  Loads a page of `:limit` options with `list/3` and tells whether more options follow.

  It loads one option more than the page holds instead of counting the options.
  """
  def page(assigns, criteria, opts) do
    {records, more} = page_records(assigns, criteria, opts)

    {Enum.map(records, &to_option(&1, opts)), more}
  end

  @doc """
  Loads the records of the options that `page/3` returns and tells whether more options follow.
  """
  def page_records(assigns, criteria, opts) do
    case criteria[:limit] do
      nil ->
        {all(assigns, criteria, opts), false}

      limit ->
        records = all(assigns, Keyword.put(criteria, :limit, limit + 1), opts)

        {Enum.take(records, limit), length(records) > limit}
    end
  end

  @doc """
  Assigns a page of options with `page_records/3`: the records as `:option_records`, them as options as `:options` and
  whether more follow as `:show_more`. `opts_fun` returns the `opts` of `list/3` for the assigns.

  The page holds the options that match the `:search_input` of the assigns, from their
  `:offset` on, and follows `previous_records`, e.g. the records of the pages before with "Show more". Without server
  search it holds every option.
  """
  def assign_page(socket, opts_fun, previous_records \\ []) do
    %{assigns: %{field_options: field_options, search_input: search_input, offset: offset} = assigns} = socket
    opts = opts_fun.(assigns)
    criteria = [search: search_input, offset: offset, limit: page_limit(field_options)]

    {records, show_more} = page_records(assigns, criteria, opts)
    records = previous_records ++ records

    Phoenix.Component.assign(socket,
      option_records: records,
      options: Enum.map(records, &to_option(&1, opts)),
      show_more: show_more
    )
  end

  @doc """
  Handles the `search` event of the combobox, which it pushes with the text of its search input, and with an empty
  text when its popup closes. Loads the first page of the matching options.

  A field without server search or without loaded options ignores it, as a crafted client can send it anyway.
  """
  def handle_search(socket, %{"query" => query}, opts_fun) when is_binary(query) do
    if searching?(socket) do
      socket
      |> Phoenix.Component.assign(search_input: query, offset: 0)
      |> assign_page(opts_fun)
    else
      socket
    end
  end

  def handle_search(socket, _params, _opts_fun), do: socket

  @doc """
  Handles the `show-more` event of the "Show more" button: loads the next page and appends it to the options.
  """
  def handle_show_more(socket, opts_fun) do
    %{assigns: %{field_options: field_options} = assigns} = socket

    case query_limit(field_options) do
      limit when is_integer(limit) ->
        if searching?(socket) do
          socket
          |> Phoenix.Component.assign(:offset, assigns.offset + limit)
          |> assign_page(opts_fun, assigns.option_records)
        else
          socket
        end

      nil ->
        socket
    end
  end

  defp searching?(%{assigns: assigns}) do
    server_search?(assigns.field_options) and Map.has_key?(assigns, :options_key) and
      Map.has_key?(assigns, :option_records)
  end

  @doc """
  The limit of a page: the `query_limit` with server search, else none.
  """
  def page_limit(field_options) do
    if server_search?(field_options), do: query_limit(field_options)
  end

  @doc """
  Counts all options of the field.
  """
  def count(%{field: field, live_resource: live_resource} = assigns) do
    {:ok, count} = Resource.count_options(field, [], assigns, live_resource)

    count
  end

  @doc """
  Returns a term that changes whenever the options of the field may change, e.g. because its options depend on a value
  of the form. The components keep it as `:options_key` to load the options again only then.
  """
  def key(%{field: field, live_resource: live_resource} = assigns),
    do: Resource.options_key(field, assigns, live_resource)

  @doc """
  Puts a form of the submitted attrs into the assigns the options query receives.

  The assigns of the form hold the form of the previous event, so an options query that reads another value of the form
  would be checked against the value before this event.
  """
  def put_submitted_form(%{form: %Form{name: name}} = assigns, %Ecto.Changeset{} = changeset, attrs)
      when is_map(attrs) do
    Map.put(assigns, :form, Phoenix.Component.to_form(%{changeset | params: attrs}, as: name))
  end

  def put_submitted_form(assigns, _changeset, _attrs), do: assigns

  @doc """
  Tells whether a submitted value is the stored value `stored`.

  The form renders a stored value as a string, so the client submits it the same way. A value in any other spelling,
  e.g. with a leading zero, counts as another value and has to be an option.
  """
  def same_value?(nil = _stored, _value), do: false

  def same_value?(stored, value) when is_binary(value) or is_integer(value) do
    to_string(stored) == to_string(value)
  end

  def same_value?(_stored, _value), do: false
end
