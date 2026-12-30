defmodule Backpex.ItemAction do
  @config_schema [
    module: [
      doc: "The item action module, which implements the `Backpex.ItemAction` behaviour.",
      type: :atom,
      required: true
    ],
    only: [
      doc: """
      The placements the item action is shown in: `:row` (each row of the index table), `:index` (above the index
      table, for the selected items) and `:show` (the show view). Shown in all placements by default.
      """,
      type: {:list, {:in, [:row, :index, :show]}}
    ],
    except: [
      doc: "The placements the item action is not shown in. Ignored if `:only` is set.",
      type: {:list, {:in, [:row, :index, :show]}}
    ]
  ]

  @moduledoc """
  Behaviour implemented by all item actions.

  ## Configuration

  `c:Backpex.LiveResource.item_actions/1` returns a keyword list with one map per item action. The key is the key of
  the action, passed to `c:Backpex.LiveResource.can?/3`. Backpex validates the map when the index or show view loads
  and raises a configuration error that names the LiveResource and the item action. Every item action takes these
  options:

  #{NimbleOptions.docs(@config_schema)}

  The item action module can read its whole map, e.g. as `assigns.action_to_confirm` in `c:confirm/1` and in the
  socket passed to `c:handle/3` after the confirmation dialog, so the map may hold options of the module's own. A
  module that implements `c:config_schema/0` returns the NimbleOptions schema of these options, as the default
  actions `Backpex.ItemActions.Show`, `Backpex.ItemActions.Edit` and `Backpex.ItemActions.Delete` do. Backpex then
  validates the map against it and rejects every key that is in neither schema, e.g. a typo. For a module without
  `c:config_schema/0`, only the options above are validated and other keys are passed on as they are.

      @impl Backpex.ItemAction
      def config_schema, do: [status: [type: {:in, [:published, :archived]}, required: true]]
  """
  import Phoenix.Component

  alias Backpex.Authorization
  alias Backpex.ItemActions.Delete
  alias Backpex.ItemActions.Edit
  alias Backpex.ItemActions.Show
  alias Backpex.LiveResource
  alias Backpex.LiveResource.Config
  alias Backpex.Resource
  alias Phoenix.LiveView.Rendered
  alias Phoenix.LiveView.Socket

  @doc """
  Action icon
  """
  @callback icon(assigns :: map(), item :: struct()) :: %Rendered{}

  @doc """
  A list of fields to be displayed in the item action. See `Backpex.Field`. In addition you have to provide
  a `type` for each field in order to support changeset generation.

  The following fields are currently not supported:

  - `Backpex.Fields.BelongsTo`
  - `Backpex.Fields.HasMany`
  - `Backpex.Fields.HasManyThrough`
  - `Backpex.Fields.Upload`
  """
  @callback fields() :: list()

  @doc """
  The base item / schema to use for the changeset. The result will be passed as the first parameter to `c:changeset/3` each time it is called.


  This function is optional and can be used to use changesets with schemas in item actions. If this function is not provided,
  a schemaless changeset will be created with the provided types from `c:fields/0`.
  """
  @callback base_schema(assigns :: map()) ::
              Ecto.Schema.t()
              | Ecto.Changeset.t()
              | {Ecto.Changeset.data(), Ecto.Changeset.types()}

  @doc """
  The changeset to be used in the item action. It is used to validate form inputs.

  Additional metadata is passed as a keyword list via the metadata parameter.

  The list of metadata:
  - `:assigns` - the assigns
  - `:target` - the name of the `form` target that triggered the changeset call. Defaults to `nil` if the call was not triggered by a form field.
  """
  @callback changeset(
              change ::
                Ecto.Schema.t()
                | Ecto.Changeset.t()
                | {Ecto.Changeset.data(), Ecto.Changeset.types()},
              attrs :: map(),
              metadata :: keyword()
            ) :: Ecto.Changeset.t()

  @doc """
  Action label (Show label on hover)
  """
  @callback label(assigns :: map(), item :: struct() | nil) :: binary()

  @doc """
  Returns a URL path for the item action. When implemented, the action renders as a `<.link navigate={path}>`
  instead of a `<button>`. This enables standard browser link behavior such as Ctrl+click to open in a new tab
  and right-click context menus.
  """
  @callback link(assigns :: map(), item :: struct()) :: binary()

  @doc """
  Confirm button label
  """
  @callback confirm_label(assigns :: map()) :: binary()

  @doc """
  cancel button label
  """
  @callback cancel_label(assigns :: map()) :: binary()

  @doc """
  This text is being displayed in the confirm dialog.

  There won't be any confirmation when this function is not defined.
  """
  @callback confirm(assigns :: map()) :: binary()

  @doc """
  Performs the action. It takes the socket, the list of affected items, and the casted and validated data (received from [`Ecto.Changeset.apply_action/2`](https://hexdocs.pm/ecto/Ecto.Changeset.html#apply_action/2)).

  Exactly one of `c:handle/3` or `c:link/2` must be implemented for each item action.
  If `c:link/2` is implemented, `c:handle/3` must not be defined, and vice versa. Link-based actions navigate directly without a server round-trip.

  You must return either `{:ok, socket}` or `{:error, changeset}`.

  If `{:ok, socket}` is returned, the action is considered successful by Backpex and the action modal is closed. However, you can add an error flash message to the socket to indicate that something has gone wrong.

  If `{:error, changeset}` is returned, the changeset is used to update the form to display the errors. Note that Backpex already validates the form for you.
  Therefore it is only necessary in rare cases to perform additional validation and return a changeset from `c:handle/3`.
  For example, if you are building a duplicate action and can only check for a unique constraint when inserting the duplicate element.

  You are only allowed to return `{:error, changeset}` if the action has a form. Otherwise Backpex will throw an ArgumentError.
  """
  @callback handle(socket :: Socket.t(), items :: list(map()), params :: map() | struct()) ::
              {:ok, Socket.t()} | {:error, Ecto.Changeset.t()}

  @doc """
  Returns the NimbleOptions schema of the options the item action module reads from its configuration map, see the
  [Configuration](#module-configuration) section.
  """
  @callback config_schema() :: keyword()

  @optional_callbacks confirm: 1,
                      confirm_label: 1,
                      cancel_label: 1,
                      changeset: 3,
                      fields: 0,
                      link: 2,
                      handle: 3,
                      config_schema: 0

  @doc """
  Defines `Backpex.ItemAction` behaviour and provides default implementations.
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour Backpex.ItemAction

      require Backpex

      @before_compile Backpex.ItemAction
    end
  end

  defmacro __before_compile__(env) do
    validate_handle_or_link!(env)

    quote generated: true do
      @after_compile Backpex.ItemAction

      @impl Backpex.ItemAction
      def confirm_label(assigns), do: Backpex.__("Apply", assigns.live_resource)

      @impl Backpex.ItemAction
      def cancel_label(assigns), do: Backpex.__("Cancel", assigns.live_resource)

      @impl Backpex.ItemAction
      def fields, do: []

      @impl Backpex.ItemAction
      def base_schema(_assigns) do
        types = fields() |> Backpex.Field.changeset_types()

        {%{}, types}
      end
    end
  end

  def __after_compile__(env, _bytecode) do
    # Check if the module has non-empty fields but no changeset/3
    module = env.module

    changeset_function? = function_exported?(module, :changeset, 3)
    confirm_function? = function_exported?(module, :confirm, 1)
    fields? = function_exported?(module, :fields, 0) and module.fields() != []

    if fields? and (not changeset_function? or not confirm_function?) do
      raise CompileError,
        file: env.file,
        line: env.line,
        description: """
        ItemAction #{inspect(module)} defines fields but does not implement the changeset/3 and confirm/1 callbacks.

        When an ItemAction has fields, it must implement the changeset/3 callback to handle form validation and data processing, and the confirm/1 callback to set the confirmation message.

        For example:

        @impl Backpex.ItemAction
        def confirm(assigns) do
          "Are you sure you want to apply this action?"
        end

        @impl Backpex.ItemAction
        def changeset(change, attrs, _metadata) do
          change
          |> Ecto.Changeset.cast(attrs, [:field1, :field2])
          |> Ecto.Changeset.validate_required([:field1])
        end
        """
    else
      # fields/0 is not defined, which means it will use the default empty list
      :ok
    end
  end

  defp validate_handle_or_link!(env) do
    handle_function? = Module.defines?(env.module, {:handle, 3}, :def)
    link_function? = Module.defines?(env.module, {:link, 2}, :def)

    cond do
      not handle_function? and not link_function? ->
        raise CompileError,
          file: env.file,
          line: env.line,
          description: """
          ItemAction #{inspect(env.module)} must implement either handle/3 or link/2.

          Implement handle/3 for actions that perform server-side operations,
          or link/2 for actions that navigate to a URL.
          """

      handle_function? and link_function? ->
        raise CompileError,
          file: env.file,
          line: env.line,
          description: """
          ItemAction #{inspect(env.module)} implements both handle/3 and link/2.

          An item action must implement exactly one of these callbacks.
          Use handle/3 for actions that perform server-side operations,
          or link/2 for actions that navigate to a URL.
          """

      true ->
        :ok
    end
  end

  # Compiled once: `NimbleOptions.validate/2` validates a keyword list schema itself on every call.
  @compiled_config_schema NimbleOptions.new!(@config_schema)

  @doc false
  def validate_configs!(item_actions, live_resource) do
    Config.validate_each!(
      item_actions,
      "item action",
      "item_actions/1",
      live_resource,
      &Config.validate_options(&1, @config_schema, @compiled_config_schema)
    )
  end

  @doc """
  Checks whether item action has confirmation modal.
  """
  def has_confirm_modal?(item_action) do
    module = Map.fetch!(item_action, :module)

    Code.ensure_loaded?(module) and function_exported?(module, :confirm, 1)
  end

  @doc """
  Checks whether item action has form.
  """
  def has_form?(item_action) do
    module = Map.fetch!(item_action, :module)

    module.fields() != []
  end

  @doc """
  Checks whether item action has a link callback.
  """
  def has_link?(item_action) do
    module = Map.fetch!(item_action, :module)

    Code.ensure_loaded?(module) and function_exported?(module, :link, 2)
  end

  @doc """
  Returns default item actions.
  """
  def default_actions do
    [
      show: %{
        module: Show,
        only: [:row]
      },
      edit: %{
        module: Edit,
        only: [:row, :show]
      },
      delete: %{
        module: Delete,
        only: [:row, :index, :show]
      }
    ]
  end

  @doc """
  Resolves a client-supplied item action key and decides how the gesture proceeds.

  Returns `{:confirm, key, action}` for an action that has a confirmation modal and
  `{:dispatch, key, action}` for one that runs immediately. An unregistered key raises
  `Backpex.NoResultsError`.

  Only the `{:confirm, _key, _action}` path is authorized here, before the modal opens: an
  unauthorized selection must not even get a confirm dialog. This is a *preflight* check on the
  items as they are currently rendered — it only decides whether the dialog opens. The modal's
  submit runs `authorize_fresh!/3`, which reloads the records first and is the authoritative gate,
  so nothing is lost by not reloading here.

  The `{:dispatch, _key, _action}` path is deliberately *not* authorized here — `handle_item_action/5`
  gates it, and that is the authoritative execution gate. Checking in both places would evaluate
  `c:Backpex.LiveResource.can?/3` twice per item for one decision.
  """
  def resolve_item_action!(socket, key, items) when is_list(items) do
    {key, action} = LiveResource.fetch_action!(socket.assigns.item_actions, key)

    if has_confirm_modal?(action) do
      Authorization.authorize_all!(socket.assigns.live_resource, socket.assigns, key, items)

      {:confirm, key, action}
    else
      {:dispatch, key, action}
    end
  end

  @doc """
  Re-reads `items` from the data layer and authorizes the reloaded records against `key`.

  Returns the reloaded items, in the order they were given, ready to be handed to `dispatch/5`.

  This is the authoritative execution gate for item actions, and both execution paths go through
  it: `handle_item_action/5` for an action that runs immediately, and the confirmation modal's
  submit in `Backpex.FormComponent`.

  It reloads first because a selection is a snapshot. Rows are cached in `assigns.selected_items`
  when they are selected, and a confirmation modal can stay open for as long as the user likes.
  Authorizing the snapshot would let a record that has changed since then — a user promoted to
  `admin`, say — be mutated under a permission it no longer has, because the write that follows
  addresses the row by its primary key. The records handed to `c:handle/3` are therefore the ones
  that were just authorized, not the ones that were rendered.

  Failure semantics are those of `Backpex.Authorization.authorize_all!/4`: an item that no longer
  exists, or that has left the `c:Backpex.LiveResource.scope/1` of the LiveResource, reloads as `nil` and raises
  `Backpex.NoResultsError`; a reloaded item that is not authorized raises `Backpex.ForbiddenError`.
  Nothing is silently dropped from the selection.

  The resource fields used for the reload are derived from `assigns.live_action`, so associations
  are preloaded exactly as they are for the view the action was triggered from.

  > #### The reload is not a lock {: .warning}
  >
  > A window remains between the reload and whatever `c:handle/3` writes. Backpex deliberately does
  > not open a transaction or lock the rows here: `c:handle/3` owns the write and decides what
  > isolation it needs. An action that requires strict atomicity has to re-read and lock inside its
  > own `c:handle/3` — for example in an `c:Ecto.Repo.transaction/2` with a `lock: "FOR UPDATE"`
  > query.
  """
  def authorize_fresh!(socket, key, items) when is_list(items) do
    %{live_resource: live_resource, live_action: live_action} = socket.assigns

    fields = LiveResource.fields(live_resource, live_action, socket.assigns)
    fresh_items = Resource.reload(items, fields, socket.assigns, live_resource)

    Authorization.authorize_all!(live_resource, socket.assigns, key, fresh_items)

    fresh_items
  end

  @doc """
  Handles an item action by executing the action's handle function.

  The selection is reloaded and authorized against `key` through `authorize_fresh!/3` before
  `c:handle/3` runs, and it is the *reloaded* records that `c:handle/3` receives — see there for
  what that guarantees and what it does not. This is strict: a single unauthorized item raises
  `Backpex.ForbiddenError`, and an item that no longer exists (or a stale or forged item id) raises
  `Backpex.NoResultsError`. Items are never silently dropped from the selection.

  `c:handle/3` receives the full list of items, and `assigns.item_action_key` is available for the
  duration of that call only — see `dispatch/5`. `assigns.selected_items` is updated to the same
  reloaded records, so an action that reads it sees what it was handed.

  Because this gate covered exactly these items under exactly this key, a `Backpex.Resource` call
  inside `c:handle/3` that writes those same items should pass `authorize?: false` rather than
  repeat the check. Writes to *other* items or resources keep the default gate.

  When the selection is empty, `c:handle/3` is not called at all — only `after_handle` runs.
  """
  def handle_item_action(socket, action, key, items, after_handle) do
    items = authorize_fresh!(socket, key, items)

    if items == [] do
      after_handle.(socket)
    else
      socket = assign(socket, :selected_items, items)

      case dispatch(socket, action, key, items, %{}) do
        {:ok, socket} ->
          after_handle.(socket)

        unexpected_return ->
          raise ArgumentError, """
          Invalid return value from #{inspect(action.module)}.handle/3.

          Expected: {:ok, socket}
          Got: #{inspect(unexpected_return)}

          Item Actions with no form fields must return {:ok, socket}.
          """
      end
    end
  end

  @doc """
  Calls `c:handle/3` with `assigns.item_action_key` set to `key`, and clears the assign again on the
  socket the action returns.

  The key is scoped to exactly one dispatch. Leaving it set would let a later dispatch — or any
  component rendered afterwards — read the key of an action that already finished.

  Returns whatever `c:handle/3` returned. Reloading and authorizing are the caller's job: this only
  runs the action. Pass it the list `authorize_fresh!/3` returned, never a cached selection.
  """
  def dispatch(socket, action, key, items, data) do
    result =
      socket
      |> assign(:item_action_key, key)
      |> action.module.handle(items, data)

    case result do
      {:ok, socket} -> {:ok, assign(socket, :item_action_key, nil)}
      other -> other
    end
  end

  @doc """
  Prepares the socket for opening an action confirmation modal.

  If the action has a form, it creates a changeset and assigns it along with the base schema.
  Otherwise, it assigns an empty changeset.
  """
  def assign_action_changeset(socket, action) do
    if has_form?(action) do
      changeset_function = fn item, changes, metadata -> action.module.changeset(item, changes, metadata) end
      base_schema = action.module.base_schema(socket.assigns)

      metadata = Backpex.Resource.build_changeset_metadata(socket.assigns)
      changeset = changeset_function.(base_schema, %{}, metadata)

      socket
      |> assign(:action_item, base_schema)
      |> assign(:changeset, changeset)
    else
      assign(socket, :changeset, %{})
    end
  end
end
