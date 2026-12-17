defmodule Backpex.Integration.Fields.HasManyTest do
  use Backpex.ConnCase, async: true

  import Ecto.Query

  alias Backpex.Fields.HasMany
  alias Backpex.Test.Post
  alias Backpex.Test.PostLive
  alias Backpex.Test.ProductShortLinksLive
  alias Backpex.Test.ShortLink
  alias Phoenix.LiveView.Socket
  alias Phoenix.LiveViewTest

  require Phoenix.LiveViewTest

  setup do
    tags = Map.new(~w[elixir erlang rust], &{&1, insert(:tag, name: &1)})

    %{tags: tags}
  end

  describe "options depending on the form" do
    test "are loaded again when the options query changes" do
      socket = update_field(%Socket{}, form(%Post{tags: []}, "e"))

      assert option_labels(socket) == ~w[elixir erlang]
      assert socket.assigns.options_count == 2

      socket = update_field(socket, form(%Post{tags: []}, "r"))

      assert option_labels(socket) == ~w[rust]
      assert socket.assigns.options_count == 1
    end

    test "are not loaded again while the options query stays the same" do
      socket = update_field(%Socket{}, form(%Post{tags: []}, "e"))

      assert count_queries("tags", fn -> update_field(socket, form(%Post{tags: []}, "e", "Changed body")) end) == 0
      assert count_queries("tags", fn -> update_field(socket, form(%Post{tags: []}, "r")) end) > 0
    end

    test "deselect items that are no longer options", %{tags: tags} do
      post = %Post{tags: [tags["elixir"]]}

      socket = update_field(%Socket{}, form(post, "e"))

      assert socket.assigns.selected_ids == [tags["elixir"].id]

      socket = update_field(socket, form(post, "r"))

      assert socket.assigns.selected == []
      assert socket.assigns.selected_ids == []
    end

    test "select all only selects the options" do
      changeset =
        %Post{tags: []}
        |> Ecto.Changeset.change()
        |> HasMany.before_changeset(%{"tags_select_all" => ""}, [], field(), %{
          form: form(%Post{tags: []}, "r"),
          live_resource: PostLive
        })

      assert for(%{action: :update, data: tag} <- changeset.changes.tags, do: tag.name) == ["rust"]
    end
  end

  # The combobox of the form pushes the text of its search input as "search" and "Show more" is a button below its
  # options. The tags are elixir, erlang and rust.
  describe "the options of the form" do
    test "are searched on the server by the display field" do
      socket = update_field(%Socket{}, form(%Post{tags: []}, ""))

      assert option_labels(socket) == ~w[elixir erlang rust]

      {:noreply, socket} = HasMany.handle_event("search", %{"query" => "RL", "id" => "change_tags"}, socket)

      assert option_labels(socket) == ~w[erlang]

      # The combobox pushes an empty search when its popup closes.
      {:noreply, socket} = HasMany.handle_event("search", %{"query" => "", "id" => "change_tags"}, socket)

      assert option_labels(socket) == ~w[elixir erlang rust]
    end

    test "are loaded page by page, and a search starts at the first page again" do
      socket = update_field(%Socket{}, form(%Post{tags: []}, ""), %{query_limit: 2})

      assert option_labels(socket) == ~w[elixir erlang]
      assert socket.assigns.show_more

      {:noreply, socket} = HasMany.handle_event("show-more", %{}, socket)

      assert option_labels(socket) == ~w[elixir erlang rust]
      refute socket.assigns.show_more

      {:noreply, socket} = HasMany.handle_event("search", %{"query" => "e", "id" => "change_tags"}, socket)

      assert option_labels(socket) == ~w[elixir erlang]
      refute socket.assigns.show_more
    end

    test "keep a selected item that the search does not find", %{tags: tags} do
      socket = update_field(%Socket{}, form(%Post{tags: [tags["rust"]]}, ""))

      {:noreply, socket} = HasMany.handle_event("search", %{"query" => "eli", "id" => "change_tags"}, socket)
      socket = update_field(socket, form(%Post{tags: [tags["rust"]]}, ""))

      assert option_labels(socket) == ~w[elixir]
      assert socket.assigns.selected == [{"rust", tags["rust"].id}]
    end

    test "match LIKE wildcards and backslashes of the search literally" do
      for name <- ["c_sharp", "cxsharp", "100%", "1000", "back\\slash", "backslash"], do: insert(:tag, name: name)

      socket = update_field(%Socket{}, form(%Post{tags: []}, ""))

      search = fn query ->
        {:noreply, socket} = HasMany.handle_event("search", %{"query" => query, "id" => "change_tags"}, socket)
        option_labels(socket)
      end

      assert search.("c_s") == ["c_sharp"]
      assert search.("100%") == ["100%"]
      assert search.("back\\") == ["back\\slash"]
    end
  end

  # `Backpex.Test.ProductShortLinksLive` has a HasMany field of `Backpex.Test.ShortLink`, whose key is `short_key`.
  describe "a related schema whose key is not id" do
    setup do
      # The keys come from the factory's sequence: equal keys would make concurrent tests wait for each other.
      product = insert(:product, short_links: [build(:short_link, url: "https://docs.example.com/")])
      other_link = insert(:short_link, url: "https://blog.example.com/")

      %{product: product, link: hd(product.short_links), other_link: other_link}
    end

    test "renders the keys as option values and selects the current ones", context do
      %{conn: conn, product: product, link: link, other_link: other_link} = context

      conn
      |> visit(~p"/admin/product-short-links/#{product.id}/edit")
      |> assert_has("#has-many-short_links [role=option][data-value='#{link.short_key}'][aria-selected=true]")
      |> assert_has("#has-many-short_links [role=option][data-value='#{other_link.short_key}'][aria-selected=false]")
      |> assert_has("#has-many-short_links input[name='change[short_links][]'][value='#{link.short_key}']")
      |> assert_has("#has-many-short_links [data-part=badge-label]", text: "https://docs.example.com/", exact: true)
      |> refute_has("#has-many-short_links [data-part=badge-label]", text: "https://blog.example.com/")
    end

    test "selects a current item that is not among the loaded options", context do
      %{product: product, link: link, other_link: other_link} = context

      field_options = %{
        module: HasMany,
        label: "Short Links",
        display_field: :url,
        live_resource: Backpex.Test.ShortLinkLive,
        server_search: true,
        query_limit: 1,
        options_query: fn query, _assigns ->
          query |> where([link], like(link.url, "https://%.example.com/")) |> order_by([link], link.url)
        end
      }

      assigns = %{
        type: :form,
        name: :short_links,
        field: {:short_links, field_options},
        field_options: field_options,
        live_resource: ProductShortLinksLive,
        form: product |> Ecto.Changeset.change() |> Phoenix.Component.to_form(as: :change)
      }

      {:ok, socket} = HasMany.update(assigns, %Socket{})

      assert socket.assigns.options == [{"https://blog.example.com/", other_link.short_key}]
      assert socket.assigns.selected == [{"https://docs.example.com/", link.short_key}]
    end

    test "takes the key from the schema when the field has no live resource", context do
      %{product: product, link: link, other_link: other_link} = context
      field_options = %{module: HasMany, label: "Short Links", display_field: :url}
      field = {:short_links, field_options}

      assigns = %{
        type: :form,
        name: :short_links,
        field: field,
        field_options: field_options,
        live_resource: ProductShortLinksLive,
        form: product |> Ecto.Changeset.change() |> Phoenix.Component.to_form(as: :change)
      }

      {:ok, socket} = HasMany.update(assigns, %Socket{})

      assert {"https://blog.example.com/", other_link.short_key} in socket.assigns.options
      assert socket.assigns.selected_ids == [link.short_key]

      changeset =
        product
        |> Ecto.Changeset.change()
        |> HasMany.before_changeset(%{"short_links" => ["", other_link.short_key]}, [], field, assigns)

      assert [%{action: :update, data: %ShortLink{short_key: short_key}} | _rest] =
               Enum.filter(changeset.changes.short_links, &(&1.action == :update))

      assert short_key == other_link.short_key
    end

    test "saves a changed selection", %{conn: conn, product: product, other_link: other_link} do
      {:ok, view, _html} = LiveViewTest.live(conn, ~p"/admin/product-short-links/#{product.id}/edit")
      html = set_combobox(view, "change[short_links]", [other_link.short_key])
      badges = html |> LazyHTML.from_fragment() |> LazyHTML.query("#has-many-short_links [data-part=badge-label]")
      assert LazyHTML.text(badges) == "https://blog.example.com/"

      view |> LiveViewTest.form("#resource-form") |> LiveViewTest.render_submit(%{"save-type" => "save"})
      LiveViewTest.assert_redirect(view, ~p"/admin/product-short-links")

      short_keys = from(link in ShortLink, where: link.product_id == ^product.id, select: link.short_key)
      assert Repo.all(short_keys) == [other_link.short_key]
    end
  end

  defp field do
    {:tags,
     %{
       module: HasMany,
       label: "Tags",
       display_field: :name,
       live_resource: Backpex.Test.TagLive,
       server_search: true,
       query_limit: 10,
       options_query: fn query, assigns ->
         prefix = Phoenix.HTML.Form.input_value(assigns.form, :title) || ""

         query
         |> where([tag], like(tag.name, ^"#{prefix}%"))
         |> order_by([tag], tag.name)
       end
     }}
  end

  defp form(post, title, body \\ "Body") do
    post
    |> Ecto.Changeset.cast(%{"title" => title, "body" => body}, [:title, :body])
    |> Phoenix.Component.to_form(as: :change)
  end

  defp update_field(socket, form, options \\ %{}) do
    {name, field_options} = field()
    field_options = Map.merge(field_options, options)
    field = {name, field_options}

    assigns = %{
      type: :form,
      name: :tags,
      field: field,
      field_options: field_options,
      live_resource: PostLive,
      form: form
    }

    {:ok, socket} = HasMany.update(assigns, socket)
    socket
  end

  defp option_labels(socket), do: Enum.map(socket.assigns.options, fn {label, _id} -> label end)
end
