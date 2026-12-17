defmodule Backpex.Fields.BelongsToTest do
  use ExUnit.Case, async: true

  import Ecto.Query, only: [from: 2, join: 5]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias Backpex.Fields.BelongsTo
  alias Phoenix.LiveComponent.CID

  defmodule Category do
    @moduledoc false
    use Ecto.Schema

    schema "categories" do
      field :name, :string
    end
  end

  # Returns the categories the test puts into its process dictionary, and keeps the query it was asked for.
  defmodule CategoriesRepo do
    @moduledoc false
    def all(query) do
      Process.put(:categories_query, query)
      Process.get(:categories, [])
    end
  end

  defmodule Item do
    @moduledoc false
    use Ecto.Schema

    schema "items" do
      belongs_to :category, Backpex.Fields.BelongsToTest.Category

      belongs_to :archived_category, {"archived_categories", Backpex.Fields.BelongsToTest.Category},
        foreign_key: :category_id,
        define_field: false
    end
  end

  defmodule ItemLive do
    @moduledoc false
    def config(:adapter), do: Backpex.Adapters.Ecto
    def config(:primary_key), do: :id
    def adapter_config(:schema), do: Item
    def adapter_config(:repo), do: CategoriesRepo
    def translate({msg, _opts}), do: msg
  end

  # With server search, the component loads the options into its assigns, so the render gets them from there.
  @search_assigns [
    options: [{"Anna", 1}, {"Bert", 2}],
    selected_option: nil,
    default_option: {"Anna", 1},
    show_more: false
  ]

  describe "render_form/1 with server search" do
    test "searches the options on the server and shows the current value that is on no loaded page" do
      document =
        render_form([server_search: true, query_limit: 2], value: 3, selected_option: {"Carl", 3})

      root = LazyHTML.query(document, "#change_category_id")

      assert LazyHTML.attribute(root, "data-on-search") == ["search"]
      assert LazyHTML.attribute(root, "phx-target") == ["1"]
      assert document |> LazyHTML.query("#change_category_id-search") |> Enum.any?()
      assert document |> LazyHTML.query("[role=option]") |> LazyHTML.attribute("data-value") == ["1", "2"]
      assert document |> LazyHTML.query("[data-part=value-label]") |> LazyHTML.text() == "Carl"
      assert document |> LazyHTML.query("#change_category_id-anchor") |> LazyHTML.attribute("value") == ["3"]
    end

    # With server search the combobox only knows the loaded page, so only a search reaches the other options.
    test "always has a search input, whatever the number of options" do
      document = render_form([server_search: true], value: 1, options: [{"Carl", 3}])

      assert document |> LazyHTML.query("#change_category_id-search") |> Enum.any?()
      assert document |> LazyHTML.query("#change_category_id[data-mode=combobox]") |> Enum.any?()
    end

    # The options leave the value out, so the label comes from the related item loaded with the item.
    test "shows the label of a value that is no option" do
      item = %{category: %{id: 3, name: "Archived"}}
      document = render_form([server_search: true, query_limit: 2], value: 3, selected_option: nil, item: item)

      assert document |> LazyHTML.query("[data-part=value-label]") |> LazyHTML.text() == "Archived"
    end

    test "renders show more below the options while there are more options to load" do
      refute [server_search: true, query_limit: 2]
             |> render_form(show_more: false)
             |> show_more_button()
             |> Enum.any?()

      button = [server_search: true, query_limit: 2] |> render_form(show_more: true) |> show_more_button()

      assert LazyHTML.text(button) =~ "Show more"
      assert LazyHTML.attribute(button, "type") == ["button"]
      assert LazyHTML.attribute(button, "phx-target") == ["1"]
    end

    # A search replaces the options, but the default stays the first of all options.
    test "selects the first option without a prompt and a value" do
      document = render_form([server_search: true, query_limit: 2], value: nil, options: [{"Carl", 3}])

      assert document |> LazyHTML.query("#change_category_id-anchor") |> LazyHTML.attribute("value") == ["1"]
      assert document |> LazyHTML.query("[data-part=value-label]") |> LazyHTML.text() == "Anna"
    end

    test "selects no option with a prompt and without a value" do
      document = render_form([server_search: true, query_limit: 2, prompt: "Choose a category"], value: nil)

      assert document |> LazyHTML.query("#change_category_id-anchor") |> LazyHTML.attribute("value") == [""]
      assert document |> LazyHTML.query("[data-part=placeholder]") |> LazyHTML.text() =~ "Choose a category"
    end
  end

  describe "render_form/1 without server search" do
    test "loads every option and filters them in the browser with searchable_options: true" do
      Process.put(:categories, [%{id: 1, name: "Anna"}, %{id: 2, name: "Bert"}])

      document =
        render_form([searchable_options: true],
          value: 1
        )

      root = LazyHTML.query(document, "#change_category_id")

      assert LazyHTML.attribute(root, "data-on-search") == []
      assert document |> LazyHTML.query("#change_category_id-search") |> Enum.any?()
      assert document |> LazyHTML.query("[role=option]") |> LazyHTML.attribute("data-value") == ["1", "2"]
      refute document |> show_more_button() |> Enum.any?()
    end

    test "has no search input with searchable_options: false" do
      document = render_form([searchable_options: false], value: 1)

      refute document |> LazyHTML.query("#change_category_id-search") |> Enum.any?()
    end
  end

  describe "validate_config!/2" do
    test "refuses a query_limit without server search" do
      for options <- [[query_limit: 5], [server_search: false, query_limit: 5]] do
        assert_raise RuntimeError, ~r/`query_limit` only applies with `server_search: true`/, fn ->
          field_options(options)
        end
      end

      assert field_options(server_search: true, query_limit: 5).query_limit == 5
    end

    test "refuses searchable_options: false with server search, which searches through the search input" do
      assert_raise RuntimeError, ~r/`searchable_options: false` contradicts `server_search: true`/, fn ->
        field_options(server_search: true, searchable_options: false)
      end

      assert field_options(server_search: false, searchable_options: false).searchable_options == false
    end
  end

  describe "render_index_form/1 with server search" do
    test "searches the options on the server and renders show more" do
      field_options = field_options(server_search: true, query_limit: 2, index_editable: true, searchable_options: true)

      assigns =
        [
          name: :category,
          field_options: field_options,
          item: %{id: 7},
          value: %{id: 3},
          live_resource: ItemLive,
          related_key: :id,
          display_field_form: :name,
          readonly: false,
          myself: %CID{cid: 1},
          activated: true
        ] ++ Keyword.merge(@search_assigns, selected_option: {"Carl", 3}, show_more: true)

      document = (&BelongsTo.render_index_form/1) |> render_component(assigns) |> LazyHTML.from_fragment()
      root = LazyHTML.query(document, "#index-form-input-category-7")

      assert LazyHTML.attribute(root, "data-on-search") == ["search"]
      assert LazyHTML.attribute(root, "phx-target") == ["1"]
      assert document |> LazyHTML.query("[data-part=value-label]") |> LazyHTML.text() == "Carl"
      assert document |> show_more_button() |> LazyHTML.attribute("phx-target") == ["1"]
    end
  end

  describe "render_index_form/1 without server search" do
    setup do
      Process.put(:categories, [%Category{id: 1, name: "Anna"}, %Category{id: 2, name: "Bert"}])
      :ok
    end

    # The index view loads the options of its rows at once; a row that renders on its own has none of them.
    test "loads the options of a row that the index view gave none" do
      document = render_index_form([index_editable: true], activated: true)

      assert document |> LazyHTML.query("[role=option]") |> LazyHTML.attribute("data-value") == ["1", "2"]
      assert document |> LazyHTML.query("[data-part=value-label]") |> LazyHTML.text() == "Bert"
      assert document |> show_more_button() |> Enum.empty?()
    end

    # Every row of the index view has the select; each renders its popup only once the admin opens it.
    test "renders the select without its popup until the row is activated" do
      document = render_index_form(index_editable: true)
      root = LazyHTML.query(document, "#index-form-input-category-7")

      assert LazyHTML.attribute(root, "data-on-activate") == ["activate"]
      assert LazyHTML.attribute(root, "phx-target") == ["1"]
      assert document |> LazyHTML.query("[data-part=value-label]") |> LazyHTML.text() == "Bert"
      assert document |> LazyHTML.query("[data-part=popup], [role=option]") |> Enum.empty?()

      document = render_index_form(index_editable: true, lazy_index_form: false)

      assert document |> LazyHTML.query("#index-form-input-category-7") |> LazyHTML.attribute("data-on-activate") == []
      assert document |> LazyHTML.query("[role=option]") |> LazyHTML.attribute("data-value") == ["1", "2"]
    end

    test "names the binding of the options query after the schema, also of a schema with a source" do
      render_index_form(index_editable: true)
      assert Process.get(:categories_query).from.as == :category

      render_index_form([index_editable: true], name: :archived_category)
      query = Process.get(:categories_query)
      assert query.from.as == :category
      assert query.from.source == {"archived_categories", Category}
    end

    test "keeps the names an options query gives the root binding or a join" do
      aliased_root = fn query, _assigns -> from(category in query, as: :parent) end
      render_index_form(index_editable: true, options_query: aliased_root)
      assert Process.get(:categories_query).from.as == :parent

      aliased_join = fn query, _assigns -> join(query, :left, [c], p in Category, on: p.id == c.id, as: :category) end
      render_index_form(index_editable: true, options_query: aliased_join)
      query = Process.get(:categories_query)
      assert query.from.as == nil
      assert query.aliases == %{category: 1}
    end
  end

  defp render_index_form(options, assigns \\ []) do
    {name, assigns} = Keyword.pop(assigns, :name, :category)
    field_options = field_options(options)

    assigns =
      [
        name: name,
        field: {name, field_options},
        field_options: field_options,
        item: %{id: 7},
        value: %{id: 2},
        live_resource: ItemLive,
        related_key: :id,
        display_field_form: :name,
        readonly: false,
        myself: %CID{cid: 1}
      ] ++ assigns

    (&BelongsTo.render_index_form/1) |> render_component(assigns) |> LazyHTML.from_fragment()
  end

  defp render_form(options, assigns) do
    {value, assigns} = Keyword.pop(assigns, :value)
    field_options = field_options(options)

    assigns =
      [
        name: :category,
        field: {:category, field_options},
        field_options: field_options,
        form: Phoenix.Component.to_form(%{"category_id" => value}, as: :change),
        live_resource: ItemLive,
        owner_key: :category_id,
        related_key: :id,
        display_field_form: :name,
        readonly: false,
        hide_label: false,
        myself: %CID{cid: 1}
      ] ++ Keyword.merge(@search_assigns, assigns)

    (&BelongsTo.render_form/1)
    |> render_component(assigns)
    |> LazyHTML.from_fragment()
  end

  # Validates the options like a LiveResource does, so the field's config schema must accept them.
  defp field_options(options) do
    {:category, [module: BelongsTo, label: "Category", display_field: :name] ++ options}
    |> BelongsTo.validate_config!(__MODULE__)
    |> Map.new()
  end

  defp show_more_button(document), do: LazyHTML.query(document, ~s|button[phx-click="show-more"]|)
end
