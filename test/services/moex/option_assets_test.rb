require "test_helper"

class Moex::OptionAssetsTest < ActiveSupport::TestCase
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

  test "returns unique assets sorted by title" do
    assets = Moex::OptionAssets.new(client: client).call

    assert_equal %w[AFLT GAZP SBER], assets.map(&:code)
    assert_equal [ "Аэрофлот", "Газпром", "Сбербанк" ], assets.map(&:title)
    assert_equal Date.new(2026, 12, 7), assets.first.trade_date
  end

  test "requests the option assets with a large limit" do
    client = client()

    Moex::OptionAssets.new(client: client).call

    path, params = client.calls.last
    assert_equal Moex::OptionAssets::PATH, path
    assert_equal 10_000, params[:limit]
    assert_equal "off", params[:"iss.meta"]
  end

  private

  def client
    @client ||= StubClient.new(fixture_json("moex_option_assets.json"))
  end

  def fixture_json(name)
    JSON.parse(file_fixture(name).read)
  end
end
