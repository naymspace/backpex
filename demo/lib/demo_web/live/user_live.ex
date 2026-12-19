# credo:disable-for-this-file Credo.Check.Design.DuplicatedCode
defmodule DemoWeb.UserLive do
  use Backpex.LiveResource,
    adapter_config: [
      schema: Demo.User,
      repo: Demo.Repo,
      update_changeset: &Demo.User.changeset/3,
      create_changeset: &Demo.User.changeset/3
    ],
    init_order: &__MODULE__.init_order/1,
    persist: [:order, :filters, :columns, :metrics]

  import Backpex.Expr, only: [expr: 1]
  import Ecto.Query, warn: false

  alias Backpex.Filters.Select
  alias Backpex.Metrics.Value

  @impl Backpex.LiveResource
  def layout(_assigns), do: {DemoWeb.Layouts, :admin}

  @impl Backpex.LiveResource
  def singular_name, do: "User"

  @impl Backpex.LiveResource
  def plural_name, do: "Users"

  @impl Backpex.LiveResource
  def can?(_assigns, :user_soft_delete, item), do: item.role != :admin

  @impl Backpex.LiveResource
  def can?(_assigns, _action, _item), do: true

  @impl Backpex.LiveResource
  def scope(_assigns), do: expr(is_nil(deleted_at))

  @impl Backpex.LiveResource
  def computed(_assigns), do: [full_name: expr(concat([first_name, last_name], " "))]

  def init_order(_assigns) do
    %{by: :username, direction: :asc}
  end

  @impl Backpex.LiveResource
  def translate({"Cancel", _opts}), do: "Go back"
  def translate({"Save", _opts}), do: "Save User"

  @impl Backpex.LiveResource
  def resource_actions do
    [
      invite: %{module: DemoWeb.ResourceActions.Email},
      upload: %{module: DemoWeb.ResourceActions.Upload}
    ]
  end

  @impl Backpex.LiveResource
  def item_actions(default_actions) do
    default_actions
    |> Keyword.delete(:delete)
    |> Enum.concat(user_soft_delete: %{module: DemoWeb.ItemActions.UserSoftDelete})
  end

  @impl Backpex.LiveResource
  def filters do
    [
      role: %{
        module: Select,
        label: "Role",
        options: [{"User", "user"}, {"Admin", "admin"}]
      },
      age: %{
        module: Select,
        label: "Age",
        options: [{"Under 18", "minor"}, {"18 and older", "adult"}],
        condition: fn
          {field, _config}, "minor", _assigns -> expr(ref(^field) < 18)
          {field, _config}, "adult", _assigns -> expr(ref(^field) >= 18)
        end
      }
    ]
  end

  @impl Backpex.LiveResource
  def panels do
    [names: "Names"]
  end

  @impl Backpex.LiveResource
  def fields do
    [
      avatar: %{
        module: Backpex.Fields.Upload,
        label: "Avatar",
        upload_key: :avatar,
        accept: ~w(.jpg .jpeg .png),
        max_file_size: 512_000,
        put_upload_change: &put_upload_change/6,
        consume_upload: &consume_upload/4,
        remove_uploads: &remove_uploads/3,
        list_existing_files: &list_existing_files/1,
        render: fn
          %{value: value} = assigns when value == "" or is_nil(value) ->
            ~H"<p>{Backpex.HTML.pretty_value(@value)}</p>"

          assigns ->
            ~H'<img class="h-10 w-auto" src={file_url(@value)} />'
        end,
        align_label: :center
      },
      username: %{
        module: Backpex.Fields.Text,
        label: "Username",
        searchable: true,
        panel: :names,
        index_editable: true,
        help_text: "Insert your username."
      },
      full_name: %{
        module: Backpex.Fields.Text,
        label: "Full Name",
        searchable: true,
        except: [:edit, :new],
        panel: :names
      },
      first_name: %{
        module: Backpex.Fields.Text,
        label: "First Name",
        only: [:edit, :new],
        searchable: true,
        panel: :names
      },
      last_name: %{
        module: Backpex.Fields.Text,
        label: "Last Name",
        only: [:edit, :new],
        searchable: true,
        panel: :names
      },
      age: %{
        module: Backpex.Fields.Number,
        label: "Age"
      },
      role: %{
        module: Backpex.Fields.Select,
        label: "Role",
        options: [Admin: "admin", User: "user"],
        prompt: "Choose role..."
      },
      permissions: %{
        module: Backpex.Fields.Checkgroup,
        label: "Permissions",
        options: [
          {"Create Posts", "create_posts"},
          {"Edit Posts", "edit_posts"},
          {"Delete Posts", "delete_posts"},
          {"Manage Users", "manage_users"}
        ]
      },
      posts: %{
        module: Backpex.Fields.HasMany,
        label: "Posts",
        display_field: :title,
        orderable: false,
        searchable: false,
        live_resource: DemoWeb.PostLive
      },
      addresses: %{
        module: Backpex.Fields.HasManyThrough,
        label: "Addresses",
        display_field: :full_address,
        except: [:index],
        orderable: false,
        searchable: false,
        live_resource: DemoWeb.AddressLive,
        pivot_fields: [
          type: %{
            module: Backpex.Fields.Select,
            label: "Address Type",
            options: [Shipping: "shipping", Billing: "billing"],
            prompt: "Choose address type..."
          },
          primary: %{
            module: Backpex.Fields.Boolean,
            label: "Primary"
          }
        ],
        options_query: fn query, _assigns ->
          select_merge(
            query,
            [a],
            %{full_address: fragment("concat(?, ', ', ?, ' ', ?, ', ', ?)", a.street, a.zip, a.city, a.country)}
          )
        end
      },
      social_links: %{
        module: Backpex.Fields.InlineCRUD,
        label: "Social links",
        type: :embed,
        except: [:index],
        child_fields: [
          label: %{
            module: Backpex.Fields.Text,
            label: "Label",
            class: "w-1/3"
          },
          url: %{
            module: Backpex.Fields.Text,
            label: "URL",
            class: "w-2/3"
          }
        ]
      },
      web_links: %{
        module: Backpex.Fields.InlineCRUD,
        label: "Web links",
        type: :embed,
        except: [:index],
        child_fields: [
          label: %{
            module: Backpex.Fields.Text,
            label: "Label"
          },
          url: %{
            module: Backpex.Fields.Text,
            label: "URL"
          },
          notes: %{
            module: Backpex.Fields.Textarea,
            label: "Notes"
          }
        ]
      },
      emergency_contact: %{
        module: Backpex.Fields.InlineCRUD,
        label: "Emergency contact",
        type: :embed,
        except: [:index],
        child_fields: [
          name: %{
            module: Backpex.Fields.Text,
            label: "Name"
          },
          phone: %{
            module: Backpex.Fields.Text,
            label: "Phone"
          }
        ]
      }
    ]
  end

  @impl Backpex.LiveResource
  def metrics do
    [
      min_age: %{
        module: Value,
        label: "Min age",
        class: "w-full lg:w-1/3",
        aggregate: {:min, :age},
        format: fn value ->
          Integer.to_string(value) <> " years"
        end
      },
      max_age: %{
        module: Value,
        label: "Max age",
        class: "w-full lg:w-1/3",
        aggregate: {:max, :age},
        format: fn value ->
          Integer.to_string(value) <> " years"
        end
      }
    ]
  end

  defp list_existing_files(%{avatar: avatar} = _item) when avatar != "" and not is_nil(avatar), do: [avatar]
  defp list_existing_files(_item), do: []

  def put_upload_change(_socket, params, item, uploaded_entries, removed_entries, action) do
    existing_files = list_existing_files(item) -- removed_entries

    new_entries =
      case action do
        :validate ->
          elem(uploaded_entries, 1)

        :insert ->
          elem(uploaded_entries, 0)
      end

    files = existing_files ++ Enum.map(new_entries, fn entry -> file_name(entry) end)

    case files do
      [file] ->
        Map.put(params, "avatar", file)

      [_file | _other_files] ->
        Map.put(params, "avatar", "too_many_files")

      [] ->
        Map.put(params, "avatar", nil)
    end
  end

  # sobelow_skip ["Traversal"]
  defp consume_upload(_socket, _item, %{path: path} = _meta, entry) do
    file_name = file_name(entry)
    dest = Path.join([:code.priv_dir(:demo), "static", upload_dir(), file_name])

    File.cp!(path, dest)

    {:ok, file_url(file_name)}
  end

  # sobelow_skip ["Traversal"]
  defp remove_uploads(_socket, _item, removed_entries) do
    for file <- removed_entries do
      path = Path.join([:code.priv_dir(:demo), "static", upload_dir(), file])
      File.rm!(path)
    end
  end

  defp file_url(file_name) do
    static_path = Path.join([upload_dir(), file_name])
    Phoenix.VerifiedRoutes.static_url(DemoWeb.Endpoint, "/" <> static_path)
  end

  defp file_name(entry) do
    [ext | _tail] = MIME.extensions(entry.client_type)
    "#{entry.uuid}.#{ext}"
  end

  defp upload_dir, do: Path.join(["uploads", "user", "avatar"])
end
