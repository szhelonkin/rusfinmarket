module Moex
  # Daily trading results for gold (GLD/RUB TOM) on the currency market.
  #
  # GLDRUB_TOM trades under the "currency" engine, "selt" market, on the CETS
  # board. The daily history endpoint is addressed by the security itself and
  # accepts a date range via from/till.
  class GoldResults
    SECID = "GLDRUB_TOM"
    TITLE = "GLD/RUB · TOM"
    BOARD_ID = "CETS"
    BOARD_NAME = "Валютный рынок"
    CURRENCY = "SUR"
    HISTORY_PATH = "/iss/history/engines/currency/markets/selt/securities/%s.json".freeze

    include Table

    def initialize(client: Client.new)
      @client = client
    end

    def call(date:)
      row = best_row(date)
      row ? [ build_result(row) ] : []
    end

    private

    def best_row(date)
      history_rows(date)
        .select { |row| row["BOARDID"] == BOARD_ID && row["SECID"] == SECID }
        .select { |row| row["NUMTRADES"].to_i.positive? }
        .max_by { |row| row["NUMTRADES"].to_i }
    end

    def history_rows(date)
      payload = @client.get_json(
        format(HISTORY_PATH, URI.encode_www_form_component(SECID)),
        from: date.iso8601,
        till: date.iso8601,
        "iss.meta": "off"
      )
      table(payload, "history")
    end

    def build_result(row)
      TradingResult.new(
        secid: SECID,
        title: TITLE,
        boardid: row["BOARDID"],
        boardname: BOARD_NAME,
        currency: CURRENCY,
        open: row["OPEN"],
        low: row["LOW"],
        high: row["HIGH"],
        close: row["CLOSE"],
        legal_close: nil,
        waprice: row["WAPRICE"],
        last: nil,
        bid: nil,
        offer: nil,
        turnover: nil,
        volume: nil
      )
    end
  end
end
