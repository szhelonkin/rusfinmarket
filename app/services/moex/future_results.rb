module Moex
  # Daily trading results for futures contracts on the MOEX derivatives market.
  #
  # The history endpoint returns every contract for the date, including those
  # without trades, in pages of 100 rows. The service walks all pages, keeps the
  # main RFUD board and contracts that actually traded, then sorts them by
  # turnover so the most liquid contract is first.
  class FutureResults
    HISTORY_PATH = "/iss/history/engines/futures/markets/forts/securities.json".freeze
    BOARD_ID = "RFUD"
    PAGE_SIZE = 100
    MAX_PAGES = 50

    COLUMNS = %w[
      BOARDID TRADEDATE SECID SHORTNAME ASSETCODE OPEN LOW HIGH CLOSE
      SETTLEPRICE WAPRICE VALUE VOLUME OPENPOSITION NUMTRADES CHANGE
    ].freeze

    include Table

    Result = Data.define(
      :secid, :title, :asset_code, :trade_date,
      :open, :low, :high, :close, :settle_price, :waprice, :change_percent,
      :turnover, :volume, :open_position, :num_trades
    ) do
      def traded? = num_trades.to_i.positive? || volume.to_i.positive?
    end

    def initialize(client: Client.new)
      @client = client
    end

    def call(date:)
      rows = all_rows(date)

      rows
        .select { |row| row["BOARDID"] == BOARD_ID }
        .select { |row| row["NUMTRADES"].to_i.positive? || row["VOLUME"].to_i.positive? }
        .map { |row| build_result(row) }
        .sort_by { |result| [ -result.turnover.to_f, result.secid ] }
    end

    private

    def all_rows(date)
      rows = []
      start = 0

      MAX_PAGES.times do
        page = fetch_page(date, start)
        break if page.empty?

        rows.concat(page)
        break if page.size < PAGE_SIZE

        start += PAGE_SIZE
      end

      rows
    end

    def fetch_page(date, start)
      payload = @client.get_json(
        HISTORY_PATH,
        date: date.iso8601,
        start: start,
        "iss.meta": "off",
        "iss.only": "history",
        "history.columns": COLUMNS.join(",")
      )

      table(payload, "history")
    end

    def build_result(row)
      Result.new(
        secid: row["SECID"],
        title: row["SHORTNAME"].presence || row["SECID"],
        asset_code: row["ASSETCODE"].presence,
        trade_date: Date.iso8601(row["TRADEDATE"]),
        open: row["OPEN"],
        low: row["LOW"],
        high: row["HIGH"],
        close: row["CLOSE"],
        settle_price: row["SETTLEPRICE"],
        waprice: row["WAPRICE"],
        change_percent: row["CHANGE"],
        turnover: row["VALUE"],
        volume: row["VOLUME"],
        open_position: row["OPENPOSITION"],
        num_trades: row["NUMTRADES"]
      )
    end
  end
end
