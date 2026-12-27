defmodule DemoWeb.ComponentsLive do
  @moduledoc """
  Shows the form components of `Backpex.HTML.Combobox` outside of a LiveResource: `select/1`, `combobox/1` and
  `tags_input/1`, each with several examples. All of them belong to one form, which validates on `phx-change` and shows
  the params it received.
  """
  use DemoWeb, :live_view

  import Backpex.HTML.Combobox

  alias Phoenix.LiveView.JS

  @types %{
    status: :string,
    priority: :string,
    weekdays: {:array, :string},
    languages: {:array, :string},
    assignee: :string,
    lazy_status: :string,
    readonly_status: :string,
    disabled_status: :string,
    country: :string,
    countries: {:array, :string},
    person: :string,
    people: {:array, :string},
    fruit: :string,
    tags: {:array, :string},
    keywords: {:array, :string},
    readonly_tags: {:array, :string}
  }

  @defaults %{
    "status" => "draft",
    "readonly_status" => "published",
    "tags" => ["Elixir"],
    "readonly_tags" => ["Phoenix", "LiveView"]
  }

  @statuses [{"Draft", "draft"}, {"In review", "review"}, {"Published", "published"}, {"Archived", "archived"}]

  @priorities [{"Low", "low"}, {"Medium", "medium"}, {"High", "high"}, {"Highest", "highest"}, {"Urgent", "urgent"}]

  @weekdays ~w(Monday Tuesday Wednesday Thursday Friday Saturday Sunday)

  @languages [
    {"English", "en"},
    {"German", "de"},
    {"French", "fr"},
    {"Spanish", "es"},
    [key: "Klingon", value: "tlh", disabled: true]
  ]

  @assignees [
    %{label: "Ada Lovelace", value: "ada", email: "ada@example.com", role: "Admin"},
    %{label: "Grace Hopper", value: "grace", email: "grace@example.com", role: "Editor"},
    %{label: "Alan Turing", value: "alan", email: "alan@example.com", role: "Editor"},
    %{label: "Edsger Dijkstra", value: "edsger", email: "edsger@example.com", role: "Away", disabled: true}
  ]

  @countries [
    {"Europe",
     [
       {"Austria", "at"},
       {"Belgium", "be"},
       {"Croatia", "hr"},
       {"Czechia", "cz"},
       {"Denmark", "dk"},
       {"Finland", "fi"},
       {"France", "fr"},
       {"Germany", "de"},
       {"Greece", "gr"},
       {"Hungary", "hu"},
       {"Iceland", "is"},
       {"Ireland", "ie"},
       {"Italy", "it"},
       {"Netherlands", "nl"},
       {"Norway", "no"},
       {"Poland", "pl"},
       {"Portugal", "pt"},
       {"Spain", "es"},
       {"Sweden", "se"},
       {"Switzerland", "ch"},
       {"Türkiye", "tr"}
     ]},
    {"Americas",
     [{"Argentina", "ar"}, {"Brazil", "br"}, {"Canada", "ca"}, {"Chile", "cl"}, {"Mexico", "mx"}, {"Peru", "pe"}]},
    {"Asia", [{"China", "cn"}, {"India", "in"}, {"Japan", "jp"}, {"South Korea", "kr"}, {"Viet Nam", "vn"}]}
  ]

  @fruits ~w(Apple Apricot Banana Blackberry Blueberry Cherry Grape Kiwi Lemon Lime Mango Orange Peach Pear Plum)

  # The "database" of the server search: 300 people.
  @people (for first <-
                 ~w(Ada Alan Barbara Brian Charles Claude Dennis Donald Edsger Frances Grace Guido Ivan James Jean),
               last <-
                 ~w(Adams Brown Clark Davis Evans Fischer Garcia Hughes Ito Jones Kowalski Lopez Meyer Novak Okafor
                          Petrov Quinn Rossi Schmidt Weber) do
             name = "#{first} #{last}"
             %{label: name, value: name |> String.downcase() |> String.replace(" ", "-")}
           end)

  @search_limit 10

  @tag_suggestions ~w(Elixir Erlang Phoenix LiveView Ecto Tailwind daisyUI PostgreSQL)

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    socket
    |> assign(
      page_title: "Components",
      statuses: @statuses,
      priorities: @priorities,
      weekdays: @weekdays,
      languages: @languages,
      assignees: @assignees,
      countries: @countries,
      fruits: @fruits,
      tag_suggestions: @tag_suggestions,
      people_options: search_people(""),
      lazy_options: [],
      last_change: nil,
      last_submit: nil
    )
    |> assign_form(@defaults, false)
    |> then(&{:ok, &1})
  end

  @impl Phoenix.LiveView
  def render(assigns) do
    ~H"""
    <DemoWeb.Layouts.admin
      socket={@socket}
      flash={@flash}
      current_url={@current_url}
      current_theme={@current_theme}
      sidebar_open={@sidebar_open}
      sidebar_section_states={@sidebar_section_states}
      preferences_manifest={@preferences_manifest}
    >
      <div class="space-y-6 pb-6">
        <div>
          <h1 class="text-2xl font-semibold">Components</h1>
          <p class="text-base-content/70 mt-1 max-w-3xl text-sm">
            The form components of <code>Backpex.HTML.Combobox</code>. All examples belong to one form, which validates on <code>phx-change</code>. The params it received are shown at the end of the page.
          </p>
        </div>

        <.form for={@form} id="components-form" phx-change="validate" phx-submit="save" class="space-y-6">
          <.section
            title="select/1"
            description="No text input: the button keeps the focus, the arrow keys move through the options and typing the first letters jumps to an option, like a native select."
          >
            <.select
              field={@form[:status]}
              label="Status"
              options={@statuses}
              help_text="Single select with a clear button"
              clearable
            />

            <.select
              field={@form[:priority]}
              label="Priority"
              options={@priorities}
              placeholder="Pick a priority"
              help_text="Required: clear it to see the error"
              clearable
            />

            <.select
              field={@form[:weekdays]}
              label="Weekdays"
              options={@weekdays}
              multiple
              max={3}
              clearable
              help_text="Multiple, at most three values; Backspace removes the last one"
            />

            <.select
              field={@form[:languages]}
              label="Languages"
              options={@languages}
              multiple
              select_all
              display="count"
              help_text="Shows the number of values and buttons to select all; Klingon is disabled"
            />

            <.select field={@form[:assignee]} label="Assignee" options={@assignees} clearable>
              <:option :let={user}>
                <span class="flex items-center justify-between gap-2">
                  <span>
                    <span class="block font-medium">{user.label}</span>
                    <span class="text-base-content/60 block text-xs">{user.email}</span>
                  </span>
                  <span class="badge badge-ghost badge-sm">{user.role}</span>
                </span>
              </:option>
            </.select>

            <.select
              field={@form[:lazy_status]}
              label="Loaded when opened"
              options={@lazy_options}
              selected_options={selected_status(@form[:lazy_status].value)}
              on_open="load-statuses"
              help_text="on_open: the server renders the options when the popup opens (500 ms)"
            />

            <.select field={@form[:readonly_status]} label="Readonly" options={@statuses} readonly />

            <%!-- A disabled input is not submitted, so the value comes from the template, not the params. --%>
            <.select field={@form[:disabled_status]} label="Disabled" options={@statuses} value="archived" disabled />
          </.section>

          <.section
            title="combobox/1"
            description="A select whose popup is a dialog with a search input that filters the options, in the browser or on the server. The value is always one of the options."
          >
            <.combobox
              field={@form[:country]}
              label="Country"
              options={@countries}
              clearable
              help_text="Groups and a search in the browser that ignores case and accents"
            />

            <.combobox
              field={@form[:countries]}
              label="Countries"
              options={@countries}
              multiple
              select_all
              help_text="Multiple; select all acts on what the search shows"
            />

            <.combobox
              field={@form[:person]}
              label="Person"
              options={@people_options}
              selected_options={selected_people(@form[:person].value)}
              on_search="search-people"
              clearable
              help_text="on_search: the server searches 300 people and returns ten"
            />

            <.combobox
              field={@form[:people]}
              label="People"
              options={@people_options}
              selected_options={selected_people(@form[:people].value)}
              on_search="search-people"
              multiple
              help_text="Multiple with server search"
            />

            <.combobox field={@form[:fruit]} label="Fruit" options={@fruits} placeholder="Pick a fruit">
              <:header>
                <span class="text-base-content/60 text-xs">Fruit from the market</span>
              </:header>
              <:empty>No fruit like that, try "berry".</:empty>
              <:footer>
                <button
                  type="button"
                  class="btn btn-ghost btn-xs"
                  phx-click={JS.dispatch("combobox:close")}
                >
                  Close
                </button>
              </:footer>
            </.combobox>
          </.section>

          <.section
            title="tags_input/1"
            description="Values the admin types. Enter, the separator or leaving the input adds the text; the values are buttons that remove them."
          >
            <.tags_input
              field={@form[:tags]}
              label="Tags"
              options={@tag_suggestions}
              separator=","
              max={5}
              placeholder="Add a tag"
              help_text="With suggestions, a comma as separator and at most five values"
            />

            <.tags_input
              field={@form[:keywords]}
              label="Keywords"
              separator=","
              placeholder="Type and press Enter"
              help_text="Without suggestions: a plain text input"
            />

            <.tags_input field={@form[:readonly_tags]} label="Readonly tags" readonly />
          </.section>

          <div class="flex gap-2">
            <button type="submit" class="btn btn-primary btn-sm">Submit</button>
            <button type="reset" class="btn btn-sm">Reset</button>
          </div>
        </.form>

        <.section title="Sizes" description="The size attribute, from xs to xl.">
          <.select
            :for={size <- ~w(xs sm md lg xl)}
            id={"size-#{size}"}
            name={"size_#{size}"}
            value={["draft", "review"]}
            options={@statuses}
            multiple
            size={size}
            clearable
            label={size}
          />
        </.section>

        <div class="grid gap-4 md:grid-cols-2">
          <div>
            <h2 class="mb-2 text-sm font-semibold">Last phx-change</h2>
            <pre id="last-change" class="bg-base-100 rounded-box overflow-x-auto p-3 text-xs">{json(@last_change)}</pre>
          </div>
          <div>
            <h2 class="mb-2 text-sm font-semibold">Last submit</h2>
            <pre id="last-submit" class="bg-base-100 rounded-box overflow-x-auto p-3 text-xs">{json(@last_submit)}</pre>
          </div>
        </div>
      </div>
    </DemoWeb.Layouts.admin>
    """
  end

  attr :title, :string, required: true
  attr :description, :string, required: true
  slot :inner_block, required: true

  defp section(assigns) do
    ~H"""
    <section class="card bg-base-100 shadow-sm">
      <div class="card-body gap-4">
        <div>
          <h2 class="card-title font-mono text-base">{@title}</h2>
          <p class="text-base-content/70 text-sm">{@description}</p>
        </div>
        <div class="grid gap-x-6 gap-y-4 md:grid-cols-2 xl:grid-cols-3">
          {render_slot(@inner_block)}
        </div>
      </div>
    </section>
    """
  end

  @impl Phoenix.LiveView
  def handle_event("validate", %{"components" => params} = all_params, socket) do
    socket
    |> assign(:last_change, all_params)
    |> assign_form(params, true)
    |> then(&{:noreply, &1})
  end

  def handle_event("save", %{"components" => params} = all_params, socket) do
    socket
    |> assign(:last_submit, all_params)
    |> assign_form(params, true)
    |> then(&{:noreply, &1})
  end

  def handle_event("search-people", %{"query" => query}, socket) do
    {:noreply, assign(socket, :people_options, search_people(query))}
  end

  def handle_event("load-statuses", _params, socket) do
    Process.sleep(500)
    {:noreply, assign(socket, :lazy_options, @statuses)}
  end

  defp assign_form(socket, params, validate?) do
    changeset =
      {%{}, @types}
      |> Ecto.Changeset.cast(params, Map.keys(@types))
      |> Ecto.Changeset.validate_required([:priority])

    changeset = if validate?, do: Map.put(changeset, :action, :validate), else: changeset

    assign(socket, :form, to_form(changeset, as: :components))
  end

  defp search_people(query) do
    query = String.downcase(query)

    @people
    |> Enum.filter(&(&1.label |> String.downcase() |> String.contains?(query)))
    |> Enum.take(@search_limit)
  end

  defp selected_people(value) do
    values = value |> List.wrap() |> Enum.map(&to_string/1)
    Enum.filter(@people, &(&1.value in values))
  end

  defp selected_status(value), do: Enum.filter(@statuses, fn {_label, status} -> status == value end)

  defp json(nil), do: ""
  defp json(params), do: Phoenix.json_library().encode!(params, pretty: true)
end
