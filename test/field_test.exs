defmodule Backpex.FieldTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias Backpex.Field
  alias Backpex.Fields.BelongsTo
  alias Backpex.Fields.Text
  alias Backpex.FieldTest.PubSub
  alias Backpex.Test.StubAdapter
  alias Phoenix.LiveView.Socket

  # Simulates a LiveResource fields/0 callback structure
  defmodule UpstreamPrices do
    def fields do
      [
        name: %{module: Text, label: "Name"},
        upstream_price: %{module: Backpex.Fields.Number, label: "Upstream Price", readonly: true},
        override_price: %{module: Backpex.Fields.Number, label: "Our Price"}
      ]
    end
  end

  describe "validate_config!/2" do
    defmodule CustomField do
      use Backpex.Field, config_schema: [custom_option: [type: :string, default: "custom default"]]

      @impl Backpex.Field
      def render_value(assigns), do: ~H""

      @impl Backpex.Field
      def render_form(assigns), do: ~H""
    end

    test "returns the options with the defaults of the default and the field schema" do
      validated = CustomField.validate_config!({:name, %{module: CustomField, label: "Name"}}, __MODULE__)

      assert validated[:label] == "Name"
      assert validated[:readonly] == false
      assert validated[:custom_option] == "custom default"
    end

    test "raises a configuration error that names the field and the given owner" do
      field = {:name, %{module: CustomField, label: "Name", custom_option: 1}}

      error = assert_raise RuntimeError, fn -> CustomField.validate_config!(field, __MODULE__) end

      assert error.message =~ ~s(Configuration error for field "name" in "#{__MODULE__}".)
      assert error.message =~ "invalid value for :custom_option option"
    end

    test "an invalid config schema fails when the field module is compiled" do
      assert_raise ArgumentError, ~r/invalid NimbleOptions schema/, fn ->
        defmodule InvalidSchemaField do
          use Backpex.Field, config_schema: [custom_option: [type: :not_a_type]]

          @impl Backpex.Field
          def render_value(assigns), do: ~H""

          @impl Backpex.Field
          def render_form(assigns), do: ~H""
        end
      end
    end
  end

  describe "drop_readonly_changes/3" do
    test "readonly fields are correctly filtered from LiveResource fields" do
      fields = UpstreamPrices.fields()
      change = %{"name" => "Backpack", "upstream_price" => "100", "override_price" => "200"}

      filtered = Field.drop_readonly_changes(change, fields, %{})

      assert filtered == %{"name" => "Backpack", "override_price" => "200"}
      refute Map.has_key?(filtered, "upstream_price")
    end

    test "readonly function field is filtered when condition is true" do
      fields = [
        name: %{module: Text, label: "Name"},
        secret: %{module: Text, label: "Secret", readonly: fn assigns -> assigns[:role] == :viewer end}
      ]

      change = %{"name" => "Test", "secret" => "hidden"}

      # As viewer - secret should be filtered
      filtered = Field.drop_readonly_changes(change, fields, %{role: :viewer})
      assert filtered == %{"name" => "Test"}

      # As admin - secret should remain
      filtered = Field.drop_readonly_changes(change, fields, %{role: :admin})
      assert filtered == %{"name" => "Test", "secret" => "hidden"}
    end
  end

  # A field whose form submits rows of nested params, as `Backpex.Fields.InlineCRUD` does.
  defmodule RowsField do
    def param_keys({name, _field_options}, _assigns), do: [{Atom.to_string(name), ["id", "label"]}]
  end

  describe "editable_changes/3" do
    test "keeps only the keys of a field in its rows of nested params" do
      fields = [links: %{module: RowsField, label: "Links"}]
      row = %{"id" => "1", "label" => "Blog", "_unused_label" => "", "url" => "https://forged.example.com"}
      kept_row = Map.delete(row, "url")

      assert Field.editable_changes(%{"links" => %{"0" => row}, "_unused_links" => ""}, fields, %{}) ==
               %{"links" => %{"0" => kept_row}, "_unused_links" => ""}

      assert Field.editable_changes(%{"links" => [row]}, fields, %{}) == %{"links" => [kept_row]}
    end

    test "keeps only the keys of a field in the one row of a single nested object" do
      fields = [links: %{module: RowsField, label: "Links"}]
      row = %{"id" => "1", "label" => "Blog", "url" => "https://forged.example.com"}

      assert Field.editable_changes(%{"links" => row}, fields, %{}) == %{"links" => %{"id" => "1", "label" => "Blog"}}

      # A row whose values are all maps is one row as well, unless its keys are the indexes of rows.
      assert Field.editable_changes(%{"links" => %{"url" => %{"host" => "forged.example.com"}}}, fields, %{}) ==
               %{"links" => %{}}
    end

    test "drops the param of the name of an upload field, which the server builds" do
      fields = [avatar: %{module: Backpex.Fields.Upload, label: "Avatar", upload_key: :avatar}]
      change = %{"avatar" => "forged.png", "avatar_used_input" => "true"}

      assert Field.editable_changes(change, fields, %{}) == %{"avatar_used_input" => "true"}

      readonly_fields = [avatar: %{module: Backpex.Fields.Upload, upload_key: :avatar, readonly: true}]

      assert Field.drop_readonly_changes(change, readonly_fields, %{}) == %{}
    end

    test "keeps whether the admin used the upload input of a field with an upload key" do
      fields = [avatar: %{module: Text, label: "Avatar", upload_key: :avatar}]
      change = %{"avatar_used_input" => "false", "_unused_avatar" => ""}

      assert Field.editable_changes(change, fields, %{}) == change

      assert Field.drop_readonly_changes(change, [avatar: %{module: Text, readonly: true, upload_key: :avatar}], %{}) ==
               %{"_unused_avatar" => ""}
    end

    test "drops the params of readonly fields and of no field" do
      fields = UpstreamPrices.fields()
      change = %{"name" => "Backpack", "upstream_price" => "100", "override_price" => "200", "role" => "admin"}

      assert Field.editable_changes(change, fields, %{}) == %{"name" => "Backpack", "override_price" => "200"}
    end

    test "keeps the unused params of LiveView of the fields" do
      fields = UpstreamPrices.fields()
      change = %{"name" => "", "_unused_name" => "", "_unused_role" => ""}

      assert Field.editable_changes(change, fields, %{}) == %{"name" => "", "_unused_name" => ""}
    end

    test "keeps the params a field submits besides its name" do
      fields = [tags: %{module: Backpex.Fields.HasMany, label: "Tags"}]
      change = %{"tags" => ["1"], "tags_select_all" => "", "tags_deselect_all" => "", "tags_other" => ""}

      assert Field.editable_changes(change, fields, %{}) == Map.delete(change, "tags_other")
    end
  end

  describe "readonly?/2" do
    test "returns true for boolean true" do
      assert Field.readonly?(%{readonly: true}, %{}) == true
    end

    test "returns false for boolean false" do
      assert Field.readonly?(%{readonly: false}, %{}) == false
    end

    test "returns false when readonly key is missing" do
      assert Field.readonly?(%{}, %{}) == false
    end

    test "evaluates function against assigns" do
      readonly_fn = fn assigns -> assigns[:role] == :viewer end

      assert Field.readonly?(%{readonly: readonly_fn}, %{role: :viewer}) == true
      assert Field.readonly?(%{readonly: readonly_fn}, %{role: :admin}) == false
    end
  end

  defmodule InlineEditLive do
    @moduledoc false
    def config(:adapter), do: StubAdapter
    def config(:primary_key), do: :id
    def pubsub, do: [server: PubSub, topic: "field_test"]
    def broadcast_topics(_item), do: ["field_test"]

    def can?(assigns, action, _item) do
      send(self(), {:can?, action, assigns})
      true
    end

    # Refuses the title "Refused", like a hook that adds an error to the changeset.
    def on_item_updating(socket, {:changeset, item, attrs}) do
      send(self(), {:on_item_updating, socket, item})
      {:changeset, item, Map.merge(attrs, %{edited_inline: true, refused?: attrs[:title] == "Refused"})}
    end

    def on_item_updated(socket, item) do
      send(self(), {:on_item_updated, socket, item})
      socket
    end
  end

  defmodule DenyEditLive do
    @moduledoc false
    def config(:adapter), do: StubAdapter
    def config(:primary_key), do: :id
    def can?(_assigns, _action, _item), do: false
  end

  defmodule Author do
    @moduledoc false
    use Ecto.Schema

    schema("authors", do: nil)
  end

  defmodule Article do
    @moduledoc false
    use Ecto.Schema

    schema("articles", do: belongs_to(:author, Author))
  end

  defmodule OptionsRepo do
    @moduledoc false
    # Only the author with the id 1 is an option.
    def all(query) do
      send(self(), {:all, query})
      if Enum.any?(query.wheres, &match?([{[1], _type}], &1.params)), do: [%Author{id: 1}], else: []
    end
  end

  defmodule ArticleLive do
    @moduledoc false
    def config(:adapter), do: Backpex.Adapters.Ecto
    def adapter_config(:schema), do: Article
    def adapter_config(:repo), do: OptionsRepo
  end

  describe "index_editable_change/3" do
    test "saves the value of a built-in field to the field of the same name" do
      assert Text.index_editable_change({:title, %{}}, "After", %{}) == %{title: "After"}
    end

    test "saves an option of a belongs to field to its foreign key" do
      options_query = fn query, assigns -> send(self(), {:options_query, assigns}) && query end
      field = {:author, %{options_query: options_query}}
      assigns = %{live_resource: ArticleLive, field_options: %{options_query: options_query}, current_user: :user}

      assert BelongsTo.index_editable_change(field, "1", assigns) == %{author_id: "1"}
      assert_received {:options_query, %{current_user: :user}}
      assert_received {:all, _query}
    end

    test "refuses a value of a belongs to field that is not an option" do
      field = {:author, %{}}
      assigns = %{live_resource: ArticleLive, field_options: %{}}

      assert BelongsTo.index_editable_change(field, "2", assigns) == :error
      assert BelongsTo.index_editable_change(field, "invalid", assigns) == :error
      assert BelongsTo.index_editable_change(field, %{"id" => "1"}, assigns) == :error
    end

    test "saves no option of a belongs to field" do
      assigns = %{live_resource: ArticleLive, field_options: %{}}

      assert BelongsTo.index_editable_change({:author, %{}}, "", assigns) == %{author_id: ""}
      refute_received {:all, _query}
    end
  end

  describe "assign_index_form/1" do
    test "assigns the value of the item as a valid form" do
      assigns = Field.assign_index_form(%{__changed__: %{}, value: "Title"})

      assert assigns.form.params == %{"value" => "Title"}
      assert assigns.valid
    end

    test "assigns the value of an edit the index view could not save as an invalid form" do
      assigns = Field.assign_index_form(%{__changed__: %{}, value: "Title", index_edit: %{value: "", valid: false}})

      assert assigns.form.params == %{"value" => ""}
      refute assigns.valid
    end
  end

  describe "handle_index_editable/3" do
    setup do
      start_supervised!({Phoenix.PubSub, name: PubSub})
      :ok
    end

    test "saves the change with the assigns of the field component" do
      item = %{id: 1, title: "Before"}
      socket = field_socket(item)

      assert {:noreply, socket} = Field.handle_index_editable(socket, "After", %{title: "After"})

      assert_received {:can?, :edit, %{name: :title, item: ^item}}
      assert_received {:on_item_updating, %Socket{assigns: %{name: :title}}, ^item}
      assert_received {:adapter, :update, ^item, %{title: "After", edited_inline: true}}
      assert_received {:on_item_updated, %Socket{assigns: %{name: :title}}, ^item}
      assert socket.assigns.valid
      assert socket.assigns.form.params == %{"value" => "After"}
    end

    test "marks the value as invalid when on_item_updating/2 refuses the change" do
      item = %{id: 1, title: "Before"}
      socket = field_socket(item)

      assert {:noreply, socket} = Field.handle_index_editable(socket, "Refused", %{title: "Refused"})

      assert_received {:adapter, :update, ^item, %{title: "Refused", refused?: true}}
      refute_received {:on_item_updated, _socket, _item}
      refute socket.assigns.valid
      assert socket.assigns.form.params == %{"value" => "Refused"}
    end

    test "saves the change of a field component without a live action" do
      item = %{id: 1, title: "Before"}
      socket = field_socket(item)
      socket = %{socket | assigns: Map.delete(socket.assigns, :live_action)}

      assert {:noreply, socket} = Field.handle_index_editable(socket, "After", %{title: "After"})

      assert_received {:adapter, :update, ^item, %{title: "After"}}
      assert socket.assigns.valid
    end

    test "saves nothing while a resource action is open" do
      socket = field_socket(%{id: 1, title: "Before"})
      socket = %{socket | assigns: %{socket.assigns | live_action: :resource_action}}

      assert_not_saved(socket)
    end

    test "saves nothing for a field that is not index editable or readonly" do
      item = %{id: 1, title: "Before", locked: true}

      for field_options <- [
            %{index_editable: false},
            %{index_editable: true, readonly: true},
            %{index_editable: true, readonly: &Map.get(&1.item, :locked)}
          ] do
        assert_not_saved(field_socket(item, field_options))
      end
    end

    test "saves nothing for an item the user may not edit" do
      socket = field_socket(%{id: 1, title: "Before"})
      socket = %{socket | assigns: %{socket.assigns | live_resource: DenyEditLive}}

      assert_not_saved(socket)
    end

    # The item of the field component is the one that was rendered, the store of the adapter holds the current one.
    test "saves the change on the item as it is now, not as it was rendered" do
      current_item = %{id: 1, title: "Changed elsewhere", likes: 2}
      socket = %{id: 1, title: "Before", likes: 1} |> field_socket() |> put_current_item(1, current_item)

      assert {:noreply, socket} = Field.handle_index_editable(socket, "After", %{title: "After"})

      assert_received {:can?, :edit, %{item: ^current_item}}
      assert_received {:on_item_updating, %Socket{assigns: %{item: ^current_item}}, ^current_item}
      assert_received {:adapter, :update, ^current_item, %{title: "After"}}
      assert socket.assigns.valid
    end

    test "saves nothing for an item that is gone or has left the scope of the item query" do
      socket = %{id: 1, title: "Before"} |> field_socket() |> put_current_item(1, nil)

      assert_not_saved(socket)
      refute_received {:can?, :edit, _assigns}
    end

    test "saves nothing for an item the user may no longer edit" do
      socket = %{id: 1, title: "Before", role: :user} |> field_socket() |> put_current_item(1, %{id: 1, role: :admin})
      socket = %{socket | assigns: %{socket.assigns | live_resource: Backpex.Test.LiveResources.NoAdmins}}

      assert_not_saved(socket)
    end

    test "saves nothing for a field that is readonly for the item as it is now" do
      item = %{id: 1, title: "Before", locked: false}
      field_options = %{index_editable: true, readonly: &Map.get(&1.item, :locked)}
      socket = item |> field_socket(field_options) |> put_current_item(1, %{item | locked: true})

      assert_not_saved(socket)
    end
  end

  describe "use Backpex.Field" do
    test "refuses to compile a field that still defines before_changeset/6" do
      code = """
      defmodule Backpex.FieldTest.RepoField do
        use Backpex.Field

        def before_changeset(changeset, _attrs, _metadata, _repo, _field, _assigns), do: changeset
      end
      """

      assert_raise CompileError,
                   ~r/defines before_changeset\/6, but the callback no longer receives the repo.*upgrading to v0\.26/s,
                   fn ->
                     Code.compile_string(code)
                   end
    end
  end

  describe "Backpex.Fields.Boolean.render_index_form/1" do
    test "disables the toggle of a readonly field, as browsers ignore readonly on checkboxes" do
      html =
        render_component(Backpex.Fields.Boolean,
          id: "flag",
          type: :index,
          name: :flag,
          item: %{id: 1, flag: false},
          live_resource: InlineEditLive,
          live_action: :index,
          field_options: %{label: "Flag", index_editable: true},
          value: false,
          readonly: true
        )

      assert [checkbox] = Regex.run(~r/<input[^>]*type="checkbox"[^>]*>/, html)
      assert checkbox =~ "disabled"
    end
  end

  defp assert_not_saved(socket) do
    assert {:noreply, socket} = Field.handle_index_editable(socket, "After", %{title: "After"})

    refute socket.assigns.valid
    assert socket.assigns.form.params == %{"value" => "After"}
    refute_received {:adapter, :update, _item, _change}
  end

  defp field_socket(item, field_options \\ %{index_editable: true}) do
    %Socket{
      assigns: %{
        __changed__: %{},
        name: :title,
        item: item,
        fields: [],
        field_options: field_options,
        live_action: :index,
        live_resource: InlineEditLive,
        # The store that `Backpex.Test.StubAdapter.get/4` reads the item from.
        stub_records: %{item.id => item}
      }
    }
  end

  defp put_current_item(socket, id, item) do
    %{socket | assigns: %{socket.assigns | stub_records: %{id => item}}}
  end
end
