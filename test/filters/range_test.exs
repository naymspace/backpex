defmodule Backpex.Filters.RangeTest do
  use ExUnit.Case, async: true

  import Backpex.Expr, only: [expr: 1]

  alias Backpex.Filters.Range, as: RangeFilter
  alias Backpex.Test.NotLoadedLiveResource

  doctest RangeFilter

  defmodule TestItem do
    use Ecto.Schema

    @primary_key {:id, :id, autogenerate: false}
    schema "items" do
      field :price, :decimal
      field :quantity, :integer
      field :created_at, :date
      field :updated_at, :utc_datetime
    end
  end

  defmodule LikeRange do
    use Backpex.Filters.Range

    @impl Backpex.Filters.Range
    def type, do: :number

    @impl Backpex.Filter
    def label, do: "Likes"
  end

  describe "condition/3 with :number type" do
    test "returns nil when both start and end are empty" do
      assert RangeFilter.condition({:price, %{type: :number}}, %{"start" => "", "end" => ""}, %{}) == nil
    end

    test "keeps the items from the start when only start is provided" do
      assert RangeFilter.condition({:price, %{type: :number}}, %{"start" => "10", "end" => ""}, %{}) ==
               expr(price >= 10)
    end

    test "keeps the items up to the end when only end is provided" do
      assert RangeFilter.condition({:price, %{type: :number}}, %{"start" => "", "end" => "100"}, %{}) ==
               expr(price <= 100)
    end

    test "keeps the items between start and end when both are provided" do
      assert RangeFilter.condition({:price, %{type: :number}}, %{"start" => "10", "end" => "99.5"}, %{}) ==
               expr(price >= 10 and price <= 99.5)
    end

    test "returns nil for a value without start and end" do
      assert RangeFilter.condition({:price, %{type: :number}}, %{}, %{}) == nil
    end
  end

  defmodule TestLiveResource do
    def config(:adapter), do: Backpex.Adapters.Ecto
    def adapter_config(:schema), do: TestItem
  end

  defmodule QuantityRange do
    use Backpex.Filters.Range

    @impl Backpex.Filters.Range
    def type, do: :number

    @impl Backpex.Filter
    def label, do: "Quantity"
  end

  @assigns %{live_resource: TestLiveResource}

  defp number_changeset(field, value, assigns) do
    {%{}, %{field => :map}}
    |> Ecto.Changeset.cast(%{field => value}, [field])
    |> RangeFilter.changeset({field, %{type: :number}}, assigns)
  end

  describe "condition/3 with :date type" do
    test "returns nil when both start and end are empty" do
      assert RangeFilter.condition({:created_at, %{type: :date}}, %{"start" => "", "end" => ""}, %{}) == nil
    end

    test "keeps the items from a valid start date" do
      assert RangeFilter.condition({:created_at, %{type: :date}}, %{"start" => "2024-01-01", "end" => ""}, %{}) ==
               expr(created_at >= "2024-01-01")
    end

    test "keeps the items up to a valid end date" do
      assert RangeFilter.condition({:created_at, %{type: :date}}, %{"start" => "", "end" => "2024-12-31"}, %{}) ==
               expr(created_at <= "2024-12-31")
    end

    test "returns nil for an invalid date format" do
      value = %{"start" => "not-a-date", "end" => "also-not-a-date"}

      assert RangeFilter.condition({:created_at, %{type: :date}}, value, %{}) == nil
    end
  end

  describe "condition/3 with :number type on an integer field" do
    test "ignores decimal boundaries" do
      for value <- ["1.5", "5.0", "1e2"] do
        assert RangeFilter.condition({:quantity, %{type: :number}}, %{"start" => value, "end" => "10"}, @assigns) ==
                 expr(quantity <= 10)
      end
    end

    test "keeps integer boundaries" do
      assert RangeFilter.condition({:quantity, %{type: :number}}, %{"start" => "2", "end" => "10"}, @assigns) ==
               expr(quantity >= 2 and quantity <= 10)
    end
  end

  describe "filter validation and condition on an integer field" do
    test "a decimal value is invalid and not applied to the query" do
      filter_configs = [Backpex.Filter.validate_config!({:quantity, %{module: QuantityRange}}, __MODULE__)]
      params = %{"quantity" => %{"start" => "1.5", "end" => ""}}

      changeset = Backpex.FilterValidation.build_changeset(params, filter_configs, @assigns)
      filter_values = Backpex.FilterValidation.valid_values(changeset)

      assigns =
        Map.merge(@assigns, %{fields: [], filters: filter_configs, filter_values: filter_values, query_options: %{}})

      query = TestLiveResource |> Backpex.Query.new(%{assigns: assigns}) |> Backpex.LiveResource.filter_query(assigns)

      assert changeset.errors == [quantity: {"has invalid start value", []}]
      assert filter_values == %{}
      assert query.filter == nil
    end
  end

  describe "condition/3 with :datetime type" do
    test "returns nil when both start and end are empty" do
      assert RangeFilter.condition({:updated_at, %{type: :datetime}}, %{"start" => "", "end" => ""}, %{}) == nil
    end

    test "keeps the items from the start of the start date" do
      assert RangeFilter.condition({:updated_at, %{type: :datetime}}, %{"start" => "2024-01-01", "end" => ""}, %{}) ==
               expr(updated_at >= "2024-01-01T00:00:00+00:00")
    end

    test "keeps the items up to the end of the end date" do
      assert RangeFilter.condition({:updated_at, %{type: :datetime}}, %{"start" => "", "end" => "2024-12-31"}, %{}) ==
               expr(updated_at <= "2024-12-31T23:59:59+00:00")
    end
  end

  test "is the condition of a filter module, with its type" do
    filter = Backpex.Filter.validate_config!({:likes, %{module: LikeRange}}, __MODULE__)

    assert LikeRange.condition(
             filter,
             %{"start" => "5", "end" => ""},
             %{}
           ) == expr(likes >= 5)
  end

  describe "changeset/3 with :number type" do
    test "validates valid number range" do
      changeset =
        {%{}, %{amount: :map}}
        |> Ecto.Changeset.cast(%{amount: %{"start" => "10", "end" => "100"}}, [:amount])

      result = RangeFilter.changeset(changeset, {:amount, %{type: :number}}, %{})

      assert result.valid?
    end

    test "validates valid number range with floats when the field type is unknown" do
      changeset =
        {%{}, %{amount: :map}}
        |> Ecto.Changeset.cast(%{amount: %{"start" => "10.5", "end" => "100.75"}}, [:amount])

      result = RangeFilter.changeset(changeset, {:amount, %{type: :number}}, %{})

      assert result.valid?
    end

    test "validates valid number range with floats on a decimal field" do
      result = number_changeset(:price, %{"start" => "10.5", "end" => "100.75"}, @assigns)

      assert result.valid?
    end

    test "validates valid number range with integers on an integer field" do
      result = number_changeset(:quantity, %{"start" => "10", "end" => "100"}, @assigns)

      assert result.valid?
    end

    test "validate/3 checks the type of the field of the filter" do
      assert {:error, [value: {"has invalid start value", []}]} =
               RangeFilter.validate({:quantity, %{type: :number}}, %{"start" => "1.5", "end" => ""}, @assigns)

      assert {:ok, %{"start" => "1.5"}} =
               RangeFilter.validate({:price, %{type: :number}}, %{"start" => "1.5", "end" => ""}, @assigns)
    end

    test "returns error for a decimal value on an integer field of a LiveResource that is not loaded yet" do
      :code.purge(NotLoadedLiveResource)
      :code.delete(NotLoadedLiveResource)
      :code.purge(NotLoadedLiveResource)
      refute :code.is_loaded(NotLoadedLiveResource)

      result = number_changeset(:quantity, %{"start" => "1.5", "end" => "100"}, %{live_resource: NotLoadedLiveResource})

      refute result.valid?
    end

    for value <- ["1.5", "5.0", "1e2"] do
      test "returns error for start value #{value} on an integer field" do
        result = number_changeset(:quantity, %{"start" => unquote(value), "end" => ""}, @assigns)

        refute result.valid?
        assert result.errors == [quantity: {"has invalid start value", []}]
      end

      test "returns error for end value #{value} on an integer field" do
        result = number_changeset(:quantity, %{"start" => "", "end" => unquote(value)}, @assigns)

        refute result.valid?
        assert result.errors == [quantity: {"has invalid end value", []}]
      end
    end

    test "returns error for invalid start number" do
      changeset =
        {%{}, %{amount: :map}}
        |> Ecto.Changeset.cast(%{amount: %{"start" => "not-a-number", "end" => "100"}}, [:amount])

      result = RangeFilter.changeset(changeset, {:amount, %{type: :number}}, %{})

      refute result.valid?
      assert Keyword.has_key?(result.errors, :amount)
    end

    test "returns error for invalid end number" do
      changeset =
        {%{}, %{amount: :map}}
        |> Ecto.Changeset.cast(%{amount: %{"start" => "10", "end" => "abc"}}, [:amount])

      result = RangeFilter.changeset(changeset, {:amount, %{type: :number}}, %{})

      refute result.valid?
      assert Keyword.has_key?(result.errors, :amount)
    end

    test "returns error when start is greater than end" do
      changeset =
        {%{}, %{amount: :map}}
        |> Ecto.Changeset.cast(%{amount: %{"start" => "100", "end" => "10"}}, [:amount])

      result = RangeFilter.changeset(changeset, {:amount, %{type: :number}}, %{})

      refute result.valid?
      assert Keyword.has_key?(result.errors, :amount)
    end

    test "accepts partial range with only start" do
      changeset =
        {%{}, %{amount: :map}}
        |> Ecto.Changeset.cast(%{amount: %{"start" => "10", "end" => ""}}, [:amount])

      result = RangeFilter.changeset(changeset, {:amount, %{type: :number}}, %{})

      assert result.valid?
    end

    test "accepts partial range with only end" do
      changeset =
        {%{}, %{amount: :map}}
        |> Ecto.Changeset.cast(%{amount: %{"start" => "", "end" => "100"}}, [:amount])

      result = RangeFilter.changeset(changeset, {:amount, %{type: :number}}, %{})

      assert result.valid?
    end

    test "accepts empty range" do
      changeset =
        {%{}, %{amount: :map}}
        |> Ecto.Changeset.cast(%{amount: %{"start" => "", "end" => ""}}, [:amount])

      result = RangeFilter.changeset(changeset, {:amount, %{type: :number}}, %{})

      assert result.valid?
    end
  end

  describe "changeset/3 with :date type" do
    test "validates a range of Date boundaries, as presets return them" do
      changeset =
        {%{}, %{date_range: :map}}
        |> Ecto.Changeset.cast(%{date_range: %{"start" => ~D[2024-01-01], "end" => ~D[2024-12-31]}}, [:date_range])

      assert RangeFilter.changeset(changeset, {:date_range, %{type: :date}}, %{}).valid?
    end

    test "leaves a value that is not a range to its type" do
      changeset = {%{}, %{date_range: :string}} |> Ecto.Changeset.cast(%{date_range: "2024"}, [:date_range])

      assert RangeFilter.changeset(changeset, {:date_range, %{type: :date}}, %{}).valid?
    end

    test "validates valid date range" do
      changeset =
        {%{}, %{date_range: :map}}
        |> Ecto.Changeset.cast(%{date_range: %{"start" => "2024-01-01", "end" => "2024-12-31"}}, [:date_range])

      result = RangeFilter.changeset(changeset, {:date_range, %{type: :date}}, %{})

      assert result.valid?
    end

    test "returns error for invalid start date" do
      changeset =
        {%{}, %{date_range: :map}}
        |> Ecto.Changeset.cast(%{date_range: %{"start" => "not-a-date", "end" => "2024-12-31"}}, [:date_range])

      result = RangeFilter.changeset(changeset, {:date_range, %{type: :date}}, %{})

      refute result.valid?
      assert Keyword.has_key?(result.errors, :date_range)
    end

    test "returns error for invalid end date" do
      changeset =
        {%{}, %{date_range: :map}}
        |> Ecto.Changeset.cast(%{date_range: %{"start" => "2024-01-01", "end" => "invalid"}}, [:date_range])

      result = RangeFilter.changeset(changeset, {:date_range, %{type: :date}}, %{})

      refute result.valid?
      assert Keyword.has_key?(result.errors, :date_range)
    end

    test "returns error when start date is after end date" do
      changeset =
        {%{}, %{date_range: :map}}
        |> Ecto.Changeset.cast(%{date_range: %{"start" => "2024-12-31", "end" => "2024-01-01"}}, [:date_range])

      result = RangeFilter.changeset(changeset, {:date_range, %{type: :date}}, %{})

      refute result.valid?
      assert Keyword.has_key?(result.errors, :date_range)
    end

    test "accepts same start and end date" do
      changeset =
        {%{}, %{date_range: :map}}
        |> Ecto.Changeset.cast(%{date_range: %{"start" => "2024-06-15", "end" => "2024-06-15"}}, [:date_range])

      result = RangeFilter.changeset(changeset, {:date_range, %{type: :date}}, %{})

      assert result.valid?
    end

    test "accepts partial range with only start date" do
      changeset =
        {%{}, %{date_range: :map}}
        |> Ecto.Changeset.cast(%{date_range: %{"start" => "2024-01-01", "end" => ""}}, [:date_range])

      result = RangeFilter.changeset(changeset, {:date_range, %{type: :date}}, %{})

      assert result.valid?
    end

    test "accepts partial range with only end date" do
      changeset =
        {%{}, %{date_range: :map}}
        |> Ecto.Changeset.cast(%{date_range: %{"start" => "", "end" => "2024-12-31"}}, [:date_range])

      result = RangeFilter.changeset(changeset, {:date_range, %{type: :date}}, %{})

      assert result.valid?
    end
  end

  describe "changeset/3 with :datetime type" do
    test "validates valid datetime range" do
      changeset =
        {%{}, %{datetime_range: :map}}
        |> Ecto.Changeset.cast(%{datetime_range: %{"start" => "2024-01-01", "end" => "2024-12-31"}}, [:datetime_range])

      result = RangeFilter.changeset(changeset, {:datetime_range, %{type: :datetime}}, %{})

      assert result.valid?
    end

    test "returns error for invalid start datetime" do
      changeset =
        {%{}, %{datetime_range: :map}}
        |> Ecto.Changeset.cast(%{datetime_range: %{"start" => "invalid", "end" => "2024-12-31"}}, [:datetime_range])

      result = RangeFilter.changeset(changeset, {:datetime_range, %{type: :datetime}}, %{})

      refute result.valid?
      assert Keyword.has_key?(result.errors, :datetime_range)
    end

    test "returns error when start datetime is after end datetime" do
      changeset =
        {%{}, %{datetime_range: :map}}
        |> Ecto.Changeset.cast(%{datetime_range: %{"start" => "2024-12-31", "end" => "2024-01-01"}}, [:datetime_range])

      result = RangeFilter.changeset(changeset, {:datetime_range, %{type: :datetime}}, %{})

      refute result.valid?
      assert Keyword.has_key?(result.errors, :datetime_range)
    end
  end
end
