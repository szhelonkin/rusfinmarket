require "test_helper"

class Moex::OptionVolumesTest < ActiveSupport::TestCase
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

  test "returns daily volumes for the underlying asset" do
    volumes = Moex::OptionVolumes.new(client: client).call(asset: "AFZ6")

    assert_equal 1, volumes.size

    volume = volumes.first
    assert_equal Date.new(2026, 12, 16), volume.expiration_date
    assert_equal "Q", volume.series_type
    assert_equal 123_456.0, volume.turnover
    assert_equal 42, volume.volume
    assert_equal 250, volume.open_position
    assert_equal 0, volume.open_position_change
    assert_equal Date.new(2026, 12, 7), volume.trade_date
  end

  test "requests volumes for the underlying asset" do
    client = client()

    Moex::OptionVolumes.new(client: client).call(asset: "AFZ6")

    path, params = client.calls.last
    assert_equal "/iss/statistics/engines/futures/markets/options/assets/AFZ6/volumes.json", path
    assert_equal "off", params[:"iss.meta"]
  end

  private

  def client
    @client ||= StubClient.new(fixture_json("moex_option_volumes_afz6.json"))
  end

  def fixture_json(name)
    JSON.parse(file_fixture(name).read)
  end
end
