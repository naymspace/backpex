defmodule Backpex.Integration.Fields.OptionsQueryTest do
  use Backpex.DataCase, async: true

  alias Backpex.Fields.OptionsQuery
  alias Backpex.Test.Address
  alias Backpex.Test.Repo

  defmodule Delivery do
    @moduledoc false
    use Ecto.Schema

    schema "deliveries" do
      belongs_to :address, Address, type: Address.__schema__(:type, :id)
    end
  end

  defmodule DeliveryLive do
    @moduledoc false
    def config(:adapter), do: Backpex.Adapters.Ecto
    def adapter_config(:schema), do: Delivery
    def adapter_config(:repo), do: Repo
  end

  # The same options with a label of an `options_query` in Ecto: a virtual field filled with `select_merge`, which
  # exists only in the result of the options query, as the addresses of the demo have it.
  describe "a search by a virtual field" do
    setup do
      options_query = fn query, _assigns ->
        from(address in query,
          where: address.country == :de,
          order_by: address.street,
          select_merge: %{full_address: fragment("concat(?, ', ', ?)", address.street, address.city)}
        )
      end

      field_options = %{
        module: Backpex.Fields.BelongsTo,
        display_field: :full_address,
        options_query: options_query
      }

      assigns = %{field: {:address, field_options}, field_options: field_options, live_resource: DeliveryLive}
      opts = [label: :full_address, value: :id, search_by: :full_address]

      addresses = [
        insert(:address, street: "Elm Street", city: "Hamburg"),
        insert(:address, street: "Oak Street", city: "Berlin"),
        insert(:address, street: "Pine Street", city: "Hamburg")
      ]

      insert(:address, street: "Ash Street", city: "Hamburg", country: :us)

      %{assigns: assigns, opts: opts, addresses: addresses}
    end

    test "matches the computed label within the options query", %{assigns: assigns, opts: opts, addresses: addresses} do
      [elm, _oak, pine] = addresses

      # The city is only part of the computed label; the US address is no option.
      assert OptionsQuery.list(assigns, [search: "hamburg"], opts) == [
               {"Elm Street, Hamburg", elm.id},
               {"Pine Street, Hamburg", pine.id}
             ]

      assert OptionsQuery.page(assigns, [search: "hamburg", offset: 1, limit: 1], opts) ==
               {[{"Pine Street, Hamburg", pine.id}], false}

      assert OptionsQuery.count(assigns) == 3
    end

    test "escapes LIKE wildcards", %{assigns: assigns, opts: opts} do
      assert OptionsQuery.list(assigns, [search: "%"], opts) == []
    end
  end

  describe "a search by a computed value of the relation" do
    defmodule ComputedDeliveryLive do
      @moduledoc false
      import Backpex.Expr

      def config(:adapter), do: Backpex.Adapters.Ecto
      def adapter_config(:schema), do: Delivery
      def adapter_config(:repo), do: Repo

      def load(_assigns),
        do: [address: Backpex.Query.related(computed: [full_address: expr(concat([street, city], ", "))])]
    end

    test "matches the label without an options query" do
      elm = insert(:address, street: "Elm Street", city: "Hamburg")
      insert(:address, street: "Oak Street", city: "Berlin")

      field_options = %{
        module: Backpex.Fields.BelongsTo,
        display_field: :full_address,
        options_filter: [country: :de],
        options_sort: [street: :asc]
      }

      assigns = %{field: {:address, field_options}, field_options: field_options, live_resource: ComputedDeliveryLive}
      opts = [label: :full_address, value: :id, search_by: :full_address]

      assert OptionsQuery.list(assigns, [search: "street, h"], opts) == [{"Elm Street, Hamburg", elm.id}]
    end
  end
end
