module Moex
  # Contract specification and current market data for one futures contract.
  class FutureContract
    PATH = "/iss/engines/futures/markets/forts/securities/%s.json".freeze

    include Table

    Contract = Data.define(
      :secid, :boardid, :shortname, :secname, :asset_code, :last_trade_date,
      :decimals, :lot_volume, :min_step, :step_price, :initial_margin,
      :prev_settle_price, :last_settle_price,
      :bid, :offer, :last, :open_position, :turnover, :volume, :num_trades
    )

    def initialize(client: Client.new)
      @client = client
    end

    def call(secid:)
      payload = @client.get_json(
        format(PATH, URI.encode_www_form_component(secid)),
        "iss.meta": "off"
      )

      security = table(payload, "securities").first
      return if security.nil?

      market = table(payload, "marketdata").first || {}
      build_contract(security, market)
    end

    private

    def build_contract(security, market)
      Contract.new(
        secid: security["SECID"],
        boardid: security["BOARDID"],
        shortname: security["SHORTNAME"],
        secname: security["SECNAME"],
        asset_code: security["ASSETCODE"].presence,
        last_trade_date: parse_date(security["LASTTRADEDATE"]),
        decimals: security["DECIMALS"],
        lot_volume: security["LOTVOLUME"],
        min_step: security["MINSTEP"],
        step_price: security["STEPPRICE"],
        initial_margin: security["INITIALMARGIN"],
        prev_settle_price: security["PREVSETTLEPRICE"],
        last_settle_price: security["LASTSETTLEPRICE"],
        bid: market["BID"],
        offer: market["OFFER"],
        last: market["LAST"],
        open_position: market["OPENPOSITION"],
        turnover: market["VALTODAY"],
        volume: market["VOLTODAY"],
        num_trades: market["NUMTRADES"]
      )
    end

    def parse_date(value)
      Date.iso8601(value) if value.present?
    end
  end
end
