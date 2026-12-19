# quokka:skip-module-directive-reordering
defmodule Backpex.Fields.InlineCRUD do
  @config_schema [
    type: [
      doc: "The type of the field: `:embed` for an `embeds_many` or `embeds_one`, `:assoc` for a `has_many`.",
      type: {:in, [:embed, :assoc]},
      required: true
    ],
    child_fields: [
      doc: """
      A list of child input fields.

      The following fields are **not** supported:
      - `Backpex.Fields.HasManyThrough`
      - `Backpex.Fields.InlineCRUD`
      - `Backpex.Fields.Upload`

      You can add additional classes to a child field in the form (to its column header and to its cell in every
      entry) by setting the class option in the list of `child_fields`. Use it for widths like `w-1/3`. A width only
      applies in the table layout: stacked, a child field takes the full width. Flex classes like `grow` have no
      effect on a table cell, and display classes like `hidden` break the layout.
      The class can be a string or a function that takes the assigns and must return a string.
      """,
      type: :keyword_list,
      required: true
    ],
    layout: [
      doc: """
      How the form and the read-only view lay out the entries. `:auto` shows a table with one column per child field
      and switches to stacked entries, each child field under its own label, when the field is too narrow for the table.
      The more child fields, the wider the field must be for the table. `:table` and `:stacked` keep their layout at
      every width.
      """,
      type: {:in, [:auto, :table, :stacked]},
      default: :auto
    ],
    live_resource: [
      doc:
        "The live resource of the association. When provided, a link to each item's show page is rendered in the read-only view.",
      type: :atom
    ]
  ]

  @moduledoc """
  A field to handle inline CRUD operations. It can be used with an `embeds_many`, an `embeds_one` or a `has_many`
  (association) type column.

  ## Field-specific options

  See `Backpex.Field` for general field options.

  #{NimbleOptions.docs(@config_schema)}

  ### EmbedsMany

  The field in the migration must be of type `:map`. You also need to use ecto's `cast_embed/2` in the changeset.

  ### Example

      def changeset(your_schema, attrs) do
        your_schema
        ...
        |> cast_embed(:your_field,
          with: &your_field_changeset/2,
          sort_param: :your_field_order,
          drop_param: :your_field_delete
        )
        ...
      end

  > #### Important {: .info}
  >
  > We use the Ecto `:sort_param` and `:drop_param` to keep track of order and dropped items. Therefore, you need to use these options as well in your changeset. The name has to be `<field_name>_order` and `<field_name>_delete`.

  ### EmbedsOne

  An `embeds_one` uses `type: :embed` as well. The field in the migration must be of type `:map`. The form renders one
  entry without controls to add, delete or reorder it, so use `cast_embed/3` without `:sort_param` and
  `:drop_param`:

      def changeset(your_schema, attrs) do
        your_schema
        ...
        |> cast_embed(:your_field, with: &your_field_changeset/2)
        ...
      end

  The form always renders the entry, also for an item without one, so saving the form saves an entry. Validate its
  child fields in the changeset of the embed if an entry needs values. An embedded schema without a primary key
  (`@primary_key false`) needs `on_replace: :update`, as Ecto can't tell then that the form updates the existing entry.

  ### HasMany (Association)

  A HasMany relation does not require any special configuration. You can simply define a basic `Ecto.Schema.has_many/3` relation to be used with the Backpex.Fields.InlineCRUD field.

  > #### Important {: .info}
  >
  > You need to set `on_replace: :delete` to be able to delete items, and `on_delete: :delete_all` to be able to delete a resource with existing items. It is recommended that you also add `on_delete: :delete_all` to your migration.

  ### Example

      @impl Backpex.LiveResource
      def fields do
        [
          embeds_many: %{
            module: Backpex.Fields.InlineCRUD,
            label: "EmbedsMany",
            type: :embed,
            except: [:index],
            child_fields: [
              field1: %{
                module: Backpex.Fields.Text,
                label: "Label1"
              },
              field2: %{
                module: Backpex.Fields.Text,
                label: "Label2"
              }
            ]
          }
        ]
      end

  ## Readonly

  When the field is readonly, the child fields of each entry render as readonly, and the controls to delete and add
  entries are hidden entirely. See the [readonly](/guides/fields/readonly.md) guide for details.

  A child field can be readonly on its own, and the form drops the params of a readonly child field and of one its
  `can?` hides. For this decision, `readonly` and `can?` of a child field get the assigns of the whole form once, not
  the assigns of an entry. A function that decides by the entry (`assigns.form` is the form of the entry while the
  child field renders) can show an entry as readonly whose params are still saved, so decide by assigns that are the
  same for every entry.
  """
  use Backpex.Field, config_schema: @config_schema

  alias Backpex.Authorization
  alias Backpex.Router
  alias Phoenix.HTML.FormField
  alias Phoenix.LiveView.JS

  require Backpex

  @impl Phoenix.LiveComponent
  def update(%{field: {name, field_options}} = assigns, socket) do
    child_fields =
      field_options.child_fields
      |> validated_fields(name)
      |> Backpex.LiveResource.fields_by_action(assigns.live_action)
      |> Backpex.LiveResource.fields_by_can(assigns)

    socket
    |> assign(assigns)
    |> assign(child_fields: child_fields)
    |> apply_action(assigns.type)
    |> ok()
  end

  defp apply_action(socket, :form) do
    assign_form_errors(socket)
  end

  defp apply_action(socket, _type), do: socket

  defp validated_fields(fields, parent_name) do
    fields
    |> Enum.map(fn {name, options} = field ->
      options.module.validate_config!(field, parent_name)
      |> Map.new()
      |> then(&{name, &1})
    end)
  end

  # The value of an `embeds_many` or `has_many` is a list of entries, the value of an `embeds_one` one entry or `nil`.
  @impl Backpex.Field
  def render_value(assigns) do
    assigns =
      assign(assigns,
        entries: List.wrap(assigns.value),
        many: is_list(assigns.value),
        layout: value_layout(assigns)
      )
      |> assign_layout_classes()

    ~H"""
    <%!-- The container query switches between the stacked layout (the classes here) and the table layout. --%>
    <div class={[@container && "@container"]}>
      <div class={["ring-base-content/10 rounded-box", @layout_classes.value_frame]}>
        <div class={["flex w-full flex-col gap-3 text-sm", @layout_classes.entries]}>
          <%!-- Only for sighted admins: each entry labels its child fields itself. --%>
          <div aria-hidden="true" class={["bg-base-200/50 text-base-content hidden uppercase", @layout_classes.header]}>
            <div :for={{_name, %{label: label}} <- @child_fields} class="table-cell px-4 py-3 text-xs font-medium">
              {label}
            </div>
            <div :if={@field_options[:live_resource]} class="table-cell" />
          </div>
          <div
            :for={{entry, index} <- Enum.with_index(@entries)}
            class={[
              "text-base-content/75 flex flex-col gap-3",
              @many && "rounded-box ring-base-content/10 p-4 ring-1",
              @layout_classes.entry
            ]}
          >
            <div
              :for={{name, field_options} <- @child_fields}
              class={["border-base-content/10", @layout_classes.value_cell]}
            >
              <div class={["text-base-content pb-1 text-xs font-medium uppercase", @layout_classes.label]}>
                {field_options.label}
              </div>
              {Backpex.HTML.Resource.inlined_resource_field(
                assign(assigns,
                  id: "inlined_#{Map.get(@item, @live_resource.config(:primary_key))}_#{@name}_#{name}_#{index}",
                  fields: @child_fields,
                  name: name,
                  item: entry
                )
              )}
            </div>
            <%= if link = get_link(assigns, entry) do %>
              <div class={["border-base-content/10 order-first self-end", @layout_classes.value_actions]}>
                <div class="tooltip" data-tip={Backpex.__("Show", @live_resource)}>
                  <.link navigate={link} aria-label={Backpex.__("Show", @live_resource)}>
                    <Backpex.HTML.CoreComponents.icon
                      name="hero-eye"
                      class="h-5 w-5 cursor-pointer transition duration-75 hover:text-success hover:scale-110"
                    />
                  </.link>
                </div>
              </div>
            <% else %>
              <div
                :if={@field_options[:live_resource]}
                class={["border-base-content/10 hidden", @layout_classes.value_actions]}
              />
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @impl Backpex.Field
  def render_form(assigns) do
    form_field = assigns.form[assigns.name]

    assigns =
      assigns
      |> assign(:add_entry_id, "#{form_field.id}_add_entry")
      |> assign(:entry_count, entry_count(form_field))
      |> assign(:many, cardinality(form_field) == :many)
      |> assign(:layout, layout(assigns.field_options, assigns.child_fields))
      |> assign_layout_classes()

    ~H"""
    <div>
      <Layout.field_container>
        <:label align={Backpex.Field.align_label(@field_options, assigns, :top)}>
          <Layout.input_label id={"inline-crud-label-#{@name}"} as="span" text={@field_options[:label]} />
        </:label>

        <%!-- The container query switches between the stacked layout (the classes here) and the table layout. --%>
        <div class={[@container && "@container"]}>
          <%!-- Space between the last entry and the add control, which the table layout gets from its cells. --%>
          <div class={[
            "flex w-full flex-col gap-3",
            if(@many and not @readonly and @entry_count > 0, do: "pb-3"),
            @layout_classes.entries
          ]}>
            <%!-- Only for sighted admins: each entry labels its child fields itself. --%>
            <div :if={@entry_count > 0} aria-hidden="true" class={["hidden", @layout_classes.header]}>
              <div
                :for={{_child_field_name, child_field_options} <- @child_fields}
                class={[
                  "table-cell pr-4 pb-2 align-bottom text-xs last:pr-0",
                  child_field_class(child_field_options, assigns)
                ]}
              >
                {child_field_options.label}
              </div>
              <div :if={@many and not @readonly} class="table-cell" />
            </div>

            <.inputs_for :let={f_nested} field={@form[@name]}>
              <input
                :if={@many}
                type="hidden"
                name={"change[#{@name}_order][]"}
                value={f_nested.index}
                tabindex="-1"
                aria-hidden="true"
                disabled={@readonly}
              />

              <div class={[
                "flex flex-col gap-3",
                @many && "rounded-box ring-base-content/10 p-3 ring-1",
                @layout_classes.entry
              ]}>
                <div
                  :for={{child_field_name, child_field_options} <- @child_fields}
                  class={[@layout_classes.form_cell, child_field_class(child_field_options, assigns)]}
                >
                  <div
                    id={"inline-crud-label-#{@name}-#{f_nested.index}-#{child_field_name}"}
                    class={["pb-1 text-xs", @layout_classes.label]}
                  >
                    {child_field_options.label}
                  </div>
                  {Backpex.HTML.Resource.resource_form_field(
                    assign(assigns,
                      hide_label: true,
                      aria_labelledby:
                        "inline-crud-label-#{@name} inline-crud-label-#{@name}-#{f_nested.index}-#{child_field_name}",
                      fields: @child_fields,
                      name: child_field_name,
                      form: f_nested
                    )
                  )}
                </div>

                <div :if={@many and not @readonly} class={["order-first self-end", @layout_classes.form_actions]}>
                  <button
                    type="button"
                    name={"change[#{@name}_delete][]"}
                    value={f_nested.index}
                    phx-click={delete_entry(f_nested.index, @entry_count, @add_entry_id)}
                    class="btn btn-outline btn-error"
                    aria-label={Backpex.__({"Delete entry %{index}", %{index: f_nested.index + 1}}, @live_resource)}
                  >
                    <Backpex.HTML.CoreComponents.icon name="hero-trash" class="size-5" />
                  </button>
                </div>
              </div>
            </.inputs_for>

            <input
              :if={@many}
              type="hidden"
              name={"change[#{@name}_delete][]"}
              tabindex="-1"
              aria-hidden="true"
              disabled={@readonly}
            />
          </div>
        </div>
        <input
          :if={@many and not @readonly}
          id={@add_entry_id}
          name={"change[#{@name}_order][]"}
          type="checkbox"
          aria-label={Backpex.__("Add entry", @live_resource)}
          class="btn btn-outline btn-sm btn-primary"
        />

        <BackpexForm.error :for={msg <- @errors} class="mt-1">{msg}</BackpexForm.error>

        <%= if help_text = Backpex.Field.help_text(@field_options, assigns) do %>
          <Backpex.HTML.Form.help_text class="mt-1">{help_text}</Backpex.HTML.Form.help_text>
        <% end %>
      </Layout.field_container>
    </div>
    """
  end

  @impl Backpex.Field
  def association?({_name, %{type: :assoc}} = _field), do: true
  def association?({_name, %{type: :embed}} = _field), do: false

  # The form submits the entries, and the order and the dropped entries for the `:sort_param` and `:drop_param` of the
  # changeset. An entry keeps only the params of the child fields the admin may edit, as the form renders only these.
  @impl Backpex.Field
  def param_keys({name, field_options}, assigns) do
    name_string = Atom.to_string(name)

    [{name_string, entry_keys(name, field_options, assigns)}, name_string <> "_order", name_string <> "_delete"]
  end

  # `inputs_for` adds the primary key and the persistent id of each entry.
  defp entry_keys(name, field_options, assigns) do
    child_keys =
      field_options.child_fields
      |> validated_fields(name)
      |> Backpex.LiveResource.fields_by_action(assigns.live_action)
      |> Backpex.LiveResource.fields_by_can(assigns)
      |> Enum.reject(fn {_name, child_options} -> Backpex.Field.readonly?(child_options, assigns) end)
      |> Enum.flat_map(fn {_name, child_options} = child -> child_options.module.param_keys(child, assigns) end)

    ["_persistent_id" | primary_keys(assigns, name)] ++ child_keys
  end

  # The schema of the entries comes from the changeset of the form, as the form of a resource action or an item action
  # works on the `base_schema/1` of the action, not on the schema of the LiveResource. `inputs_for` renders the primary
  # key of each stored entry as a hidden input, so these are the keys of the hidden inputs of the entries.
  defp primary_keys(%{changeset: %Ecto.Changeset{types: types} = changeset}, name) do
    if relation(types, name), do: hidden_keys(changeset, name), else: []
  end

  defp primary_keys(_assigns, _name), do: []

  defp hidden_keys(changeset, name) do
    form = Phoenix.Component.to_form(changeset)

    form.source
    |> form.impl.to_form(form, name, [])
    |> Enum.flat_map(&Keyword.keys(&1.hidden))
    |> Enum.uniq()
    |> Enum.map(&Atom.to_string/1)
  end

  # The `Ecto.Embedded` or `Ecto.Association` struct of the field in the types of a changeset. `cast_embed/3`,
  # `cast_assoc/3` and `inputs_for` take only these two shapes.
  defp relation(types, name) do
    case Map.get(types, name) do
      {tag, %{related: _related} = relation} when tag in [:embed, :assoc] -> relation
      _type -> nil
    end
  end

  # Whether the form renders a list of entries (`embeds_many`, `has_many`) or the one entry of an `embeds_one`.
  # `entry_count/1` has already raised for a field of a changeset that is no relation. A form of another adapter
  # renders a list.
  defp cardinality(%FormField{form: %{source: %Ecto.Changeset{types: types}}, field: field}) do
    %{cardinality: cardinality} = relation(types, field)
    cardinality
  end

  defp cardinality(_form_field), do: :many

  defp get_link(assigns, entry) do
    live_resource = Map.get(assigns.field_options, :live_resource)

    if live_resource && Authorization.can?(live_resource, assigns, :show, entry) do
      Router.get_path(assigns.socket, live_resource, assigns.params, :show, entry)
    end
  end

  # The entries `inputs_for` renders for the field.
  defp entry_count(%FormField{form: form, field: field}) do
    length(form.impl.to_form(form.source, form, field, []))
  end

  # Deleting an entry removes its button. A following entry moves into its place, so focus stays there. After the last
  # entry, move focus to the add control so it does not fall back to the page.
  defp delete_entry(index, entry_count, add_entry_id) when index == entry_count - 1 do
    "change"
    |> JS.dispatch()
    |> JS.focus(to: "##{add_entry_id}")
  end

  defp delete_entry(_index, _entry_count, _add_entry_id), do: JS.dispatch("change")

  # The width of an index cell follows its content, but a container query takes the content's width out of it, so the
  # index keeps the table layout.
  defp value_layout(%{live_action: live_action} = assigns) when live_action in [:index, :resource_action] do
    case assigns.field_options do
      %{layout: :stacked} -> :stacked
      _field_options -> :table
    end
  end

  defp value_layout(assigns), do: layout(assigns.field_options, assigns.child_fields)

  # Only a layout that depends on the width of the field needs a container to query.
  defp assign_layout_classes(assigns) do
    assign(assigns,
      layout_classes: layout_classes(assigns.layout),
      container: assigns.layout not in [:table, :stacked]
    )
  end

  # With `layout: :auto`, the entries switch from the table layout to the stacked layout below a container width that
  # grows with the number of child fields, so each child field keeps enough room.
  defp layout(%{layout: layout}, _child_fields) when layout in [:table, :stacked], do: layout
  defp layout(_field_options, child_fields) when length(child_fields) <= 2, do: :sm
  defp layout(_field_options, child_fields) when length(child_fields) == 3, do: :xl
  defp layout(_field_options, child_fields) when length(child_fields) == 4, do: :"3xl"
  defp layout(_field_options, _child_fields), do: :"4xl"

  # The classes that turn the stacked layout into the table layout from a container width on, or at every width
  # (`min-[0px]`, a media query that needs no container). Tailwind generates only the classes it finds written out in
  # full, so each width lists its classes in full. In the stacked layout, a child field takes the full width whatever
  # its `class` says.
  defp layout_classes(:stacked) do
    %{
      entries: nil,
      header: nil,
      entry: nil,
      label: nil,
      form_cell: "w-full!",
      form_actions: nil,
      value_frame: nil,
      value_cell: nil,
      value_actions: nil
    }
  end

  defp layout_classes(:table) do
    %{
      entries: "min-[0px]:[display:table] min-[0px]:pb-0",
      header: "min-[0px]:table-row",
      entry: "min-[0px]:table-row min-[0px]:p-0 min-[0px]:ring-0",
      label: "min-[0px]:sr-only",
      form_cell: "min-[0px]:table-cell min-[0px]:pr-4 min-[0px]:pb-3 min-[0px]:align-top min-[0px]:last:pr-0",
      form_actions: "min-[0px]:table-cell min-[0px]:w-px min-[0px]:pb-3 min-[0px]:align-top",
      value_frame: "min-[0px]:overflow-x-auto min-[0px]:ring-1",
      value_cell: "min-[0px]:table-cell min-[0px]:border-t min-[0px]:px-4 min-[0px]:py-3",
      value_actions: "min-[0px]:table-cell min-[0px]:w-px min-[0px]:border-t min-[0px]:px-4 min-[0px]:py-3"
    }
  end

  defp layout_classes(:sm) do
    %{
      entries: "@sm:[display:table] @sm:pb-0",
      header: "@sm:table-row",
      entry: "@sm:table-row @sm:p-0 @sm:ring-0",
      label: "@sm:sr-only",
      form_cell: "@sm:table-cell @sm:pr-4 @sm:pb-3 @sm:align-top @sm:last:pr-0 @max-sm:w-full!",
      form_actions: "@sm:table-cell @sm:w-px @sm:pb-3 @sm:align-top",
      value_frame: "@sm:overflow-x-auto @sm:ring-1",
      value_cell: "@sm:table-cell @sm:border-t @sm:px-4 @sm:py-3",
      value_actions: "@sm:table-cell @sm:w-px @sm:border-t @sm:px-4 @sm:py-3"
    }
  end

  defp layout_classes(:xl) do
    %{
      entries: "@xl:[display:table] @xl:pb-0",
      header: "@xl:table-row",
      entry: "@xl:table-row @xl:p-0 @xl:ring-0",
      label: "@xl:sr-only",
      form_cell: "@xl:table-cell @xl:pr-4 @xl:pb-3 @xl:align-top @xl:last:pr-0 @max-xl:w-full!",
      form_actions: "@xl:table-cell @xl:w-px @xl:pb-3 @xl:align-top",
      value_frame: "@xl:overflow-x-auto @xl:ring-1",
      value_cell: "@xl:table-cell @xl:border-t @xl:px-4 @xl:py-3",
      value_actions: "@xl:table-cell @xl:w-px @xl:border-t @xl:px-4 @xl:py-3"
    }
  end

  defp layout_classes(:"3xl") do
    %{
      entries: "@3xl:[display:table] @3xl:pb-0",
      header: "@3xl:table-row",
      entry: "@3xl:table-row @3xl:p-0 @3xl:ring-0",
      label: "@3xl:sr-only",
      form_cell: "@3xl:table-cell @3xl:pr-4 @3xl:pb-3 @3xl:align-top @3xl:last:pr-0 @max-3xl:w-full!",
      form_actions: "@3xl:table-cell @3xl:w-px @3xl:pb-3 @3xl:align-top",
      value_frame: "@3xl:overflow-x-auto @3xl:ring-1",
      value_cell: "@3xl:table-cell @3xl:border-t @3xl:px-4 @3xl:py-3",
      value_actions: "@3xl:table-cell @3xl:w-px @3xl:border-t @3xl:px-4 @3xl:py-3"
    }
  end

  defp layout_classes(:"4xl") do
    %{
      entries: "@4xl:[display:table] @4xl:pb-0",
      header: "@4xl:table-row",
      entry: "@4xl:table-row @4xl:p-0 @4xl:ring-0",
      label: "@4xl:sr-only",
      form_cell: "@4xl:table-cell @4xl:pr-4 @4xl:pb-3 @4xl:align-top @4xl:last:pr-0 @max-4xl:w-full!",
      form_actions: "@4xl:table-cell @4xl:w-px @4xl:pb-3 @4xl:align-top",
      value_frame: "@4xl:overflow-x-auto @4xl:ring-1",
      value_cell: "@4xl:table-cell @4xl:border-t @4xl:px-4 @4xl:py-3",
      value_actions: "@4xl:table-cell @4xl:w-px @4xl:border-t @4xl:px-4 @4xl:py-3"
    }
  end

  defp child_field_class(%{class: class} = _child_field_options, assigns) when is_function(class), do: class.(assigns)
  defp child_field_class(%{class: class} = _child_field_options, _assigns) when is_binary(class), do: class
  defp child_field_class(_child_field_options, _assigns), do: nil

  defp assign_form_errors(socket) do
    %{assigns: %{form: form, name: name, field_options: field_options}} = socket

    errors = if Phoenix.Component.used_input?(form[name]), do: form[name].errors, else: []
    translate_error_fun = Map.get(field_options, :translate_error, &Function.identity/1)

    assign(socket, :errors, BackpexForm.translate_form_errors(errors, translate_error_fun))
  end
end
