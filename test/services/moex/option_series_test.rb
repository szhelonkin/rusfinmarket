require "test_helper"

class Moex::OptionSeriesTest < ActiveSupport::TestCase
  StubClient = Class.new do
    attr_reader :calls

    def initialize(payload)
      @payload = payload
      @calls = []
    end

    def get_json(path, params = {})
      @calls << [ path, params ]
      @payload
    end
  end

  test "returns traded series sorted by expiration and name" do
    series = Moex::OptionSeries.new(client: client).call(asset: "AFLT")

    assert_equal [
      "AFLTP091226XE",
      "AFLT-12.26M161226XA",
      "AFLTP161226XE"
    ], series.map(&:name)
  end

  test "parses series attributes" do
    series = Moex::OptionSeries.new(client: client).call(asset: "AFLT")
      .find { |item| item.name == "AFLT-12.26M161226XA" }

    assert_equal "AFLT", series.asset_code
    assert_equal "AFZ6", series.underlying_asset
    assert_equal Date.new(2026, 12, 16), series.expiration_date
    assert_equal "Q", series.series_type
    assert_equal "A", series.exec_type
    assert_equal "M", series.margin_style
    assert_equal 3250.0, series.central_strike
    assert_equal 1000.0, series.strike_from
    assert_equal 6250.0, series.strike_till
    assert_not series.on_spot?
  end

  test "marks spot series" do
    series = Moex::OptionSeries.new(client: client).call(asset: "AFLT")
      .find { |item| item.name == "AFLTP091226XE" }

    assert series.on_spot?
  end

  test "requests series for the asset" do
    client = client()

    Moex::OptionSeries.new(client: client).call(asset: "AFLT")

    path, params = client.calls.last
    assert_equal Moex::OptionSeries::PATH, path
    assert_equal "AFLT", params[:asset_code]
    assert_equal "off", params[:"iss.meta"]
  end

  test "requests every traded series when no asset is given" do
    client = client()

    series = Moex::OptionSeries.new(client: client).call

    path, params = client.calls.last
    assert_equal Moex::OptionSeries::PATH, path
    assert_not params.key?(:asset_code)
    assert_equal "off", params[:"iss.meta"]
    assert_equal 3, series.size
  end

  private

  def client
    @client ||= StubClient.new(fixture_json("moex_option_series_aflt.json"))
  end

  def fixture_json(name)
    JSON.parse(file_fixture(name).read)
  end
end
