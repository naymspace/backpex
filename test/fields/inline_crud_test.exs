defmodule Backpex.Fields.InlineCRUDTest do
  use ExUnit.Case, async: true

  import Phoenix.Component, only: [to_form: 2]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias Backpex.Fields.InlineCRUD

  defmodule Link do
    @moduledoc false
    use Ecto.Schema

    embedded_schema do
      field :label, :string
      field :url, :string
    end
  end

  defmodule Supplier do
    @moduledoc false
    use Ecto.Schema

    schema "suppliers" do
      field :label, :string
      field :url, :string
      field :product_id, :integer
    end
  end

  defmodule Product do
    @moduledoc false
    use Ecto.Schema

    schema "products" do
      embeds_many :links, Link, on_replace: :delete
      embeds_one :main_link, Link
      has_many :suppliers, Supplier, on_replace: :delete
    end
  end

  # A LiveResource that returns Backpex's texts untranslated, with their bindings filled in.
  defmodule UntranslatedLive do
    @moduledoc false
    def translate({msg, opts}) do
      Enum.reduce(opts, msg, fn {key, value}, msg -> String.replace(msg, "%{#{key}}", to_string(value)) end)
    end
  end

  defp product do
    %Product{
      links: [%Link{id: "a", url: "https://a.example"}, %Link{id: "b", url: "https://b.example"}],
      main_link: %Link{id: "c", url: "https://c.example"},
      suppliers: [%Supplier{id: 1, url: "https://a.example"}, %Supplier{id: 2, url: "https://b.example"}]
    }
  end

  defp render_form(name, overrides \\ []) do
    {product, overrides} = Keyword.pop_lazy(overrides, :product, &product/0)
    form = product |> Ecto.Changeset.change() |> to_form(as: :change)

    assigns =
      Keyword.merge(
        [
          form: form,
          name: name,
          field_options: %{label: "Entries"},
          child_fields: [],
          readonly: false,
          live_resource: UntranslatedLive,
          errors: []
        ],
        overrides
      )

    render_component(&InlineCRUD.render_form/1, assigns)
    |> LazyHTML.from_fragment()
  end

  for name <- [:links, :suppliers] do
    describe "render_form/1 for #{name}" do
      @name name

      test "renders a focusable, labelled delete button per entry that drops the entry" do
        buttons = @name |> render_form() |> LazyHTML.query("button[name='change[#{@name}_delete][]']")

        assert Enum.count(buttons) == 2
        assert LazyHTML.attribute(buttons, "type") == ["button", "button"]
        assert LazyHTML.attribute(buttons, "value") == ["0", "1"]
        assert LazyHTML.attribute(buttons, "aria-label") == ["Delete entry 1", "Delete entry 2"]
        assert LazyHTML.attribute(buttons, "tabindex") == []

        for click <- LazyHTML.attribute(buttons, "phx-click") do
          assert click =~ ~s(["dispatch",{"event":"change"}])
        end
      end

      test "moves focus to the add control only when the last entry is deleted" do
        html = render_form(@name)

        [add_entry_id] =
          html |> LazyHTML.query("input[name='change[#{@name}_order][]'][type=checkbox]") |> LazyHTML.attribute("id")

        [first_click, last_click] =
          html |> LazyHTML.query("button[name='change[#{@name}_delete][]']") |> LazyHTML.attribute("phx-click")

        assert add_entry_id == "change_#{@name}_add_entry"
        refute first_click =~ "focus"
        assert last_click =~ ~s(["focus",{"to":"##{add_entry_id}"}])
      end

      test "does not render the delete control as a hidden checkbox" do
        assert render_form(@name)
               |> LazyHTML.query("input[type=checkbox][name='change[#{@name}_delete][]']")
               |> Enum.empty?()
      end

      test "labels the inputs of every entry with the labels of their child fields" do
        child_fields = [
          label: %{module: Backpex.Fields.Text, label: "Label"},
          url: %{module: Backpex.Fields.Text, label: "URL"}
        ]

        html = render_form(@name, child_fields: child_fields)

        labels =
          html
          |> LazyHTML.query("input[aria-labelledby]")
          |> LazyHTML.attribute("aria-labelledby")
          |> Enum.map(fn ids ->
            ids |> String.split() |> Enum.map(&(html |> LazyHTML.query("##{&1}") |> LazyHTML.text() |> String.trim()))
          end)

        assert labels == [["Entries", "Label"], ["Entries", "URL"], ["Entries", "Label"], ["Entries", "URL"]]
      end

      test "renders the column headers only for sighted admins, and only with entries" do
        child_fields = [label: %{module: Backpex.Fields.Text, label: "Label"}]

        assert @name
               |> render_form(child_fields: child_fields)
               |> LazyHTML.query("div[aria-hidden=true]")
               |> LazyHTML.text() =~
                 "Label"

        assert render_form(@name, child_fields: child_fields, product: %Product{links: [], suppliers: []})
               |> LazyHTML.query("div[aria-hidden=true]")
               |> Enum.empty?()
      end

      test "renders no delete buttons when readonly" do
        assert render_form(@name, readonly: true)
               |> LazyHTML.query("button[name='change[#{@name}_delete][]']")
               |> Enum.empty?()
      end
    end
  end

  describe "render_form/1 for an embeds_one" do
    setup do
      %{
        child_fields: [
          label: %{module: Backpex.Fields.Text, label: "Label"},
          url: %{module: Backpex.Fields.Text, label: "URL"}
        ]
      }
    end

    test "renders one labelled entry without controls to add, delete or reorder it", %{child_fields: child_fields} do
      html = render_form(:main_link, child_fields: child_fields)

      assert html |> LazyHTML.query("input[name='change[main_link][url]']") |> LazyHTML.attribute("value") == [
               "https://c.example"
             ]

      assert html |> LazyHTML.query("[name^='change[main_link_']") |> Enum.empty?()
      assert html |> LazyHTML.query("button") |> Enum.empty?()

      for ids <- html |> LazyHTML.query("input[aria-labelledby]") |> LazyHTML.attribute("aria-labelledby"),
          id <- String.split(ids) do
        assert html |> LazyHTML.query("##{id}") |> Enum.count() == 1
      end
    end
  end

  # The form of another adapter has no Ecto changeset to read the cardinality from.
  describe "render_form/1 for a form without an Ecto changeset" do
    test "renders the entries of a list with their controls" do
      html = render_form(:links, form: to_form(%{}, as: :change))

      assert html |> LazyHTML.query("button[name='change[links_delete][]']") |> Enum.count() == 1
      assert html |> LazyHTML.query("input[type=checkbox][name='change[links_order][]']") |> Enum.count() == 1
    end
  end

  # The form of a resource action or an item action works on the base schema of the action, so the entries are looked up
  # in the changeset of the form and no LiveResource with that schema is needed.
  describe "param_keys/2" do
    for {name, type, primary_key} <- [{:links, :embed, "id"}, {:suppliers, :assoc, "id"}] do
      test "returns the keys of the entries of #{name} from the changeset of the form" do
        child_fields = [
          label: %{module: Backpex.Fields.Text, label: "Label"},
          url: %{module: Backpex.Fields.Text, label: "URL", readonly: true}
        ]

        field = {unquote(name), %{type: unquote(type), child_fields: child_fields}}
        assigns = %{changeset: Ecto.Changeset.change(product()), live_action: :resource_action}
        name = Atom.to_string(unquote(name))

        assert InlineCRUD.param_keys(field, assigns) ==
                 [{name, ["_persistent_id", unquote(primary_key), "label"]}, name <> "_order", name <> "_delete"]
      end
    end

    test "returns no primary key for entries the changeset has no schema for" do
      field = {:links, %{type: :embed, child_fields: [label: %{module: Backpex.Fields.Text, label: "Label"}]}}
      assigns = %{changeset: Ecto.Changeset.change({%{}, %{links: {:array, :map}}}), live_action: :resource_action}

      assert InlineCRUD.param_keys(field, assigns) == [
               {"links", ["_persistent_id", "label"]},
               "links_order",
               "links_delete"
             ]
    end
  end

  # The container width from which the entries show as a table: about 12rem per child field.
  describe "layout" do
    for {count, width} <- [{1, "@sm"}, {2, "@sm"}, {3, "@xl"}, {4, "@3xl"}, {5, "@4xl"}, {6, "@4xl"}] do
      test "switches to the table layout from #{width} with #{count} child fields" do
        html = render_form(:links, child_fields: child_fields(unquote(count)))

        assert table_widths(html) == [unquote(width)]
      end
    end

    test "keeps the table layout at every width with `layout: :table`" do
      html = render_form(:links, child_fields: child_fields(5), field_options: %{label: "Entries", layout: :table})

      assert table_widths(html) == ["min-[0px]"]
    end

    test "keeps the stacked layout at every width with `layout: :stacked`" do
      child_fields = [label: %{module: Backpex.Fields.Text, label: "Label", class: "w-1/3"}]
      html = render_form(:links, child_fields: child_fields, field_options: %{label: "Entries", layout: :stacked})

      assert table_widths(html) == []
      assert html |> LazyHTML.query(".w-1\\/3.w-full\\!") |> Enum.count() == 2
    end
  end

  defp child_fields(count) do
    for name <- Enum.take([:a, :b, :c, :d, :e, :f], count), do: {name, %{module: Backpex.Fields.Text, label: "#{name}"}}
  end

  # The widths from which an element of the field shows as a table.
  defp table_widths(html) do
    html
    |> LazyHTML.query("[class*='[display:table]']")
    |> LazyHTML.attribute("class")
    |> Enum.flat_map(&Regex.scan(~r/([@\w\[\]-]+):\[display:table\]/, &1, capture: :all_but_first))
    |> List.flatten()
  end

  describe "class of a child field" do
    test "is added to the header and every cell of the child field's column only" do
      child_fields = [
        label: %{module: Backpex.Fields.Text, label: "Label", class: "w-1/3"},
        url: %{module: Backpex.Fields.Text, label: "URL"}
      ]

      html = render_form(:links, child_fields: child_fields)

      assert column_classes(html, "w-1\\/3") == {["Label"], ["label", "label"]}
    end

    test "can be the result of a function" do
      child_fields = [
        label: %{module: Backpex.Fields.Text, label: "Label"},
        url: %{module: Backpex.Fields.Text, label: "URL", class: fn %{readonly: false} -> "w-2/3" end}
      ]

      html = render_form(:links, child_fields: child_fields)

      assert column_classes(html, "w-2\\/3") == {["URL"], ["url", "url"]}
    end
  end

  # Returns the labels of the column headers and the child field names of the inputs in the entry cells with the class.
  defp column_classes(html, class) do
    header_labels =
      html |> LazyHTML.query("div[aria-hidden=true] > .#{class}") |> Enum.map(&(&1 |> LazyHTML.text() |> String.trim()))

    input_fields =
      html
      |> LazyHTML.query(".#{class} input[type=text]")
      |> LazyHTML.attribute("name")
      |> Enum.map(&(Regex.run(~r/\[(\w+)\]$/, &1, capture: :all_but_first) |> hd()))

    {header_labels, input_fields}
  end
end
