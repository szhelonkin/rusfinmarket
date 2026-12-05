module Moex
  # Loads daily trading results for Bitcoin instruments from the MOEX ISS API.
  #
  # The digital currency market went live on 2026-12-01 and trades under the
  # "stock" engine, "digital" market. Main-board results live on the DCTS board
  # (T+ digital currencies); LDCR is settlement and DCND is negotiated deals.
  class DigitalCurrencyResults
    HISTORY_PATH = "/iss/history/engines/stock/markets/digital/securities.json".freeze
    CANDLES_PATH = "/iss/engines/stock/markets/digital/securities/%s/candles.json".freeze
    BOARD_IDS = %w[DCTS].freeze

    TITLES = {
      "BTCRUB_TOD" => "BTC/RUB · TOD",
      "BTCRUB_TOM" => "BTC/RUB · TOM",
      "BTCUSD_TOM" => "BTC/USD · TOM",
      "BTC_TODTOM" => "BTC/RUB · своп TOD/TOM"
    }.freeze
    ORDER = TITLES.keys.each_with_index.to_h.freeze

    include Table

    Result = Data.define(
      :secid, :title, :boardid, :boardname, :currency,
      :open, :low, :high, :close, :legal_close, :waprice, :last,
      :bid, :offer, :turnover, :volume
    ) do
      def rub? = currency == "SUR"

      def traded? = [ open, low, high, close, waprice, last ].compact.any?
    end

    def initialize(client: Client.new)
      @client = client
    end

    def call(date:)
      results = history_rows(date)
        .select { |row| bitcoin?(row) && BOARD_IDS.include?(row["BOARDID"]) }
        .group_by { |row| [ row["SECID"], row["BOARDID"] ] }
        .map { |_, group| group.max_by { |row| completeness(row) } }
        .select { |row| completeness(row).positive? }
        .map { |row| build_result(row) }
        .sort_by { |result| [ ORDER.fetch(result.secid, ORDER.size), result.secid ] }

      attach_turnover(results, date)
    end

    private

    def history_rows(date)
      payload = @client.get_json(HISTORY_PATH, date: date.iso8601, "iss.meta": "off")
      table(payload, "history")
    end

    def attach_turnover(results, date)
      results.map do |result|
        candle = candle_for(result.secid, date)
        next result unless candle

        result.with(turnover: candle["value"], volume: candle["volume"])
      end
    end

    def candle_for(secid, date)
      path = format(CANDLES_PATH, URI.encode_www_form_component(secid))
      payload = @client.get_json(
        path,
        from: date.iso8601,
        till: date.iso8601,
        interval: 24,
        "iss.meta": "off"
      )
      table(payload, "candles").first
    rescue Client::Error
      nil
    end

    def bitcoin?(row)
      row["SECID"].to_s.start_with?("BTC")
    end

    def completeness(row)
      %w[OPEN LOW HIGH CLOSE LEGALCLOSEPRICE WAPRICE LASTPRICE BID OFFER]
        .count { |field| row[field].present? }
    end

    def build_result(row)
      Result.new(
        secid: row["SECID"],
        title: TITLES.fetch(row["SECID"], row["SECID"]),
        boardid: row["BOARDID"],
        boardname: row["BOARDNAME"],
        currency: row["CURRENCYID"],
        open: row["OPEN"],
        low: row["LOW"],
        high: row["HIGH"],
        close: row["CLOSE"],
        legal_close: row["LEGALCLOSEPRICE"],
        waprice: row["WAPRICE"],
        last: row["LASTPRICE"],
        bid: row["BID"],
        offer: row["OFFER"],
        turnover: nil,
        volume: nil
      )
    end
  end
end
