defmodule DemoWeb.PostLive do
  use Backpex.LiveResource,
    adapter_config: [
      schema: Demo.Post,
      repo: Demo.Repo,
      update_changeset: &Demo.Post.update_changeset/3,
      create_changeset: &Demo.Post.create_changeset/3
    ],
    fluid?: true,
    save_and_continue_button?: true,
    persist: [:order, :filters, :columns, :metrics],
    context_assigns: []

  import Backpex.Expr, only: [expr: 1]
  import Ecto.Query, warn: false

  alias Backpex.LiveResource
  alias Backpex.Metrics.Value
  alias Backpex.Router
  alias Demo.Post
  alias Demo.Repo
  alias DemoWeb.CategoryLive
  alias DemoWeb.Filters.PostCategorySelect
  alias DemoWeb.Layouts
  alias DemoWeb.TagLive
  alias DemoWeb.UserLive

  @impl LiveResource
  def layout(_assigns), do: {Layouts, :admin}

  @impl LiveResource
  def computed(_assigns), do: [show_likes: expr(likes > 0)]

  # The author field shows, sorts by and searches the full name of the user, and its options get it, too.
  @impl LiveResource
  def load(_assigns) do
    [user: Backpex.Query.related(computed: [full_name: expr(concat([first_name, last_name], " "))])]
  end

  @impl LiveResource
  def singular_name, do: "Post"

  @impl LiveResource
  def plural_name, do: "Posts"

  @impl LiveResource
  def filters do
    [
      category_id: %{
        module: PostCategorySelect,
        label: "Category"
      },
      user_id: %{
        module: Backpex.Filters.MultiSelect,
        label: "Users",
        prompt: "Select users ...",
        options: &user_options/1
      },
      likes: %{
        module: Backpex.Filters.Range,
        label: "Likes",
        type: :number,
        presets: [
          %{
            label: "Over 100",
            values: fn -> %{"start" => 100, "end" => nil} end
          },
          %{
            label: "1-99",
            values: fn -> %{"start" => 1, "end" => 99} end
          }
        ]
      },
      inserted_at: %{
        module: Backpex.Filters.Range,
        label: "Created at",
        type: :datetime,
        presets: [
          %{
            label: "Last 7 Days",
            values: fn ->
              %{
                "start" => Date.add(Date.utc_today(), -7),
                "end" => Date.utc_today()
              }
            end
          },
          %{
            label: "Last 14 Days",
            values: fn ->
              %{
                "start" => Date.add(Date.utc_today(), -14),
                "end" => Date.utc_today()
              }
            end
          },
          %{
            label: "Last 30 Days",
            values: fn ->
              %{
                "start" => Date.add(Date.utc_today(), -30),
                "end" => Date.utc_today()
              }
            end
          }
        ]
      },
      published: %{
        module: Backpex.Filters.Boolean,
        label: "Published?",
        options: [
          %{label: "Published", key: "published", predicate: expr(published == true)},
          %{label: "Not published", key: "not_published", predicate: expr(published == false)}
        ],
        default: ["published"],
        presets: [
          %{
            label: "Both",
            values: fn -> [:published, :not_published] end
          },
          %{
            label: "Only published",
            values: fn -> [:published] end
          },
          %{
            label: "Only not published",
            values: fn -> [:not_published] end
          }
        ]
      }
    ]
  end

  defp user_options(_assigns) do
    query =
      from p in Post,
        join: u in assoc(p, :user),
        distinct: p.user_id,
        select: {fragment("? || ' ' || ?", u.first_name, u.last_name), u.id}

    Repo.all(query)
  end

  @impl LiveResource
  def fields do
    [
      title: %{
        module: Backpex.Fields.Text,
        label: "Title",
        searchable: true
      },
      body: %{
        module: Backpex.Fields.Textarea,
        label: "Body",
        rows: 10,
        except: [:index],
        align_label: :center
      },
      published: %{
        module: Backpex.Fields.Boolean,
        label: "Published",
        align: :center,
        index_editable: true
      },
      show_likes: %{
        module: Backpex.Fields.Boolean,
        label: "Show likes",
        except: [:index, :show]
      },
      likes: %{
        module: Backpex.Fields.Number,
        label: "Likes",
        visible: fn
          %{live_action: :new} = assigns ->
            Map.get(assigns.changeset.changes, :show_likes)

          %{live_action: :edit} = assigns ->
            Map.get(
              assigns.changeset.changes,
              :show_likes,
              Map.get(assigns.item, :show_likes, false)
            )

          _assigns ->
            true
        end,
        searchable: true,
        render: fn assigns ->
          ~H"""
          <p>{DemoWeb.NumberFormat.to_delimited(@value)}</p>
          """
        end
      },
      user: %{
        module: Backpex.Fields.BelongsTo,
        label: "Author",
        prompt: "Please select an author",
        display_field: :full_name,
        options_filter: expr(is_nil(deleted_at)),
        index_editable: true,
        searchable: true,
        # Searches the authors on the server and loads 5 at a time, as an app with many users would.
        server_search: true,
        query_limit: 5,
        live_resource: UserLive
      },
      category: %{
        module: Backpex.Fields.BelongsTo,
        label: "Category",
        display_field: :name,
        searchable: true,
        live_resource: CategoryLive
      },
      tags: %{
        module: Backpex.Fields.HasMany,
        label: "Tags",
        orderable: false,
        display_field: :name,
        live_resource: TagLive
      },
      inserted_at: %{
        module: Backpex.Fields.DateTime,
        label: "Created At",
        only: [:index, :show]
      }
    ]
  end

  # Editing an existing post offers a third button that saves and opens the post.
  @impl LiveResource
  def form_actions(%{live_action: :edit}, default_actions) do
    [{:show, %{label: "Save & Show", soft: true}} | default_actions]
  end

  def form_actions(_assigns, default_actions), do: default_actions

  @impl LiveResource
  def return_to(socket, assigns, :edit, :show, item) do
    Router.get_path(socket, assigns.live_resource, assigns.params, :show, item)
  end

  @impl LiveResource
  def metrics do
    [
      total_likes: %{
        module: Value,
        label: "Total likes",
        class: "lg:w-1/4",
        aggregate: {:sum, :likes},
        format: fn value ->
          Integer.to_string(value) <> " likes"
        end
      },
      published_posts: %{
        module: Value,
        label: "Published Posts",
        class: "lg:w-1/4",
        aggregate: :count,
        where: [published: true],
        format: fn value ->
          Integer.to_string(value)
        end
      }
    ]
  end
end
