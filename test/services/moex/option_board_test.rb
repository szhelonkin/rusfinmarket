require "test_helper"

class Moex::OptionBoardTest < ActiveSupport::TestCase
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

  test "returns call and put quotes" do
    board = load_board

    assert_equal [ 3500.0, 1250.0, 3250.0 ], board.call_quotes.map(&:strike)
    assert_equal [ 3500.0, 1250.0 ], board.put_quotes.map(&:strike)

    call = board.call_quotes.first
    assert_equal "AF3500BL6", call.secid
    assert_equal 1200.5, call.theoretical_price
    assert_equal 110.0, call.volatility
    assert_equal 10.0, call.bid
    assert_equal 12.0, call.offer
    assert_equal 3, call.volume
    assert_equal 150, call.open_position
  end

  test "returns the underlying reference" do
    reference = load_board.reference

    assert_equal 3250.0, reference.central_strike
    assert_equal "AFZ6", reference.underlying_asset
    assert_equal "F", reference.underlying_type
    assert_equal 3332.0, reference.underlying_price
    assert_equal Date.new(2026, 12, 16), reference.last_delivery_date
  end

  test "returns a sorted union of strikes" do
    assert_equal [ 1250.0, 3250.0, 3500.0 ], load_board.strikes
  end

  test "requests the board for the underlying asset and expiration date" do
    client = client()

    Moex::OptionBoard.new(client: client).call(
      asset: "AFZ6",
      expiration_date: Date.new(2026, 12, 16)
    )

    path, params = client.calls.last
    assert_equal "/iss/statistics/engines/futures/markets/options/assets/AFZ6/optionboard.json", path
    assert_equal "2026-12-16", params[:expiration_date]
    assert_equal "off", params[:"iss.meta"]
  end

  private

  def load_board
    Moex::OptionBoard.new(client: client()).call(
      asset: "AFZ6",
      expiration_date: Date.new(2026, 12, 16)
    )
  end

  def client
    StubClient.new(fixture_json("moex_option_board_afz6_2026_12_16.json"))
  end

  def fixture_json(name)
    JSON.parse(file_fixture(name).read)
  end
end
