require "test_helper"

class Moex::FutureContractTest < ActiveSupport::TestCase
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

  test "returns the contract specification and current market data" do
    contract = load_contract

    assert_equal "SRZ6", contract.secid
    assert_equal "RFUD", contract.boardid
    assert_equal "SBRF-12.26", contract.shortname
    assert_equal "SBRF", contract.asset_code
    assert_equal Date.new(2026, 12, 17), contract.last_trade_date
    assert_equal 100, contract.lot_volume
    assert_equal 1.0, contract.min_step
    assert_equal 1.0, contract.step_price
    assert_equal 4_746.51, contract.initial_margin
    assert_equal 27_787, contract.prev_settle_price
    assert_equal 27_787, contract.last_settle_price
    assert_equal 27_730, contract.bid
    assert_equal 27_750, contract.offer
    assert_equal 27_750, contract.last
    assert_equal 426_480, contract.open_position
    assert_equal 111_511_746, contract.turnover
    assert_equal 4_009, contract.volume
    assert_equal 1_446, contract.num_trades
  end

  test "requests the contract by secid" do
    client = client()

    Moex::FutureContract.new(client: client).call(secid: "SRZ6")

    path, params = client.calls.last
    assert_equal "/iss/engines/futures/markets/forts/securities/SRZ6.json", path
    assert_equal "off", params[:"iss.meta"]
  end

  test "returns nil when the contract is not listed" do
    client = StubClient.new("securities" => { "columns" => [], "data" => [] })

    assert_nil Moex::FutureContract.new(client: client).call(secid: "UNKNOWN")
  end

  private

  def load_contract
    Moex::FutureContract.new(client: client()).call(secid: "SRZ6")
  end

  def client
    StubClient.new(fixture_json("moex_future_contract_srz6.json"))
  end

  def fixture_json(name)
    JSON.parse(file_fixture(name).read)
  end
end
