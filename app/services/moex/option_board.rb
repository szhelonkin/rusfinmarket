module Moex
  # Call and put quotes for one option series on the MOEX derivatives market.
  #
  # The ISS endpoint is addressed by the underlying asset (a futures contract
  # such as AFZ6 or the spot asset itself) and the series expiration date.
  class OptionBoard
    PATH = "/iss/statistics/engines/futures/markets/options/assets/%s/optionboard.json".freeze

    include Table

    Quote = Data.define(
      :secid, :strike, :theoretical_price, :volatility, :last, :bid, :offer,
      :volume, :open_position
    )

    Reference = Data.define(
      :central_strike, :underlying_asset, :underlying_type, :underlying_price,
      :last_delivery_date
    )

    Board = Data.define(:reference, :call_quotes, :put_quotes) do
      def strikes
        (call_quotes + put_quotes).map(&:strike).uniq.sort
      end
    end

    def initialize(client: Client.new)
      @client = client
    end

    def call(asset:, expiration_date:)
      payload = @client.get_json(
        format(PATH, URI.encode_www_form_component(asset)),
        expiration_date: expiration_date.iso8601,
        "iss.meta": "off"
      )

      Board.new(
        reference: build_reference(table(payload, "asset").first),
        call_quotes: build_quotes(payload, "call"),
        put_quotes: build_quotes(payload, "put")
      )
    end

    private

    def build_quotes(payload, key)
      table(payload, key).map do |row|
        Quote.new(
          secid: row["SECID"],
          strike: row["STRIKE"].to_f,
          theoretical_price: row["THEORPRICE"],
          volatility: row["VOLAT"],
          last: row["LAST"],
          bid: row["BID"],
          offer: row["OFFER"],
          volume: row["VOLTODAY"],
          open_position: row["OPENPOSITION"]
        )
      end
    end

    def build_reference(row)
      return if row.nil?

      Reference.new(
        central_strike: row["CENTRALSTRIKE"],
        underlying_asset: row["UNDERLYINGASSET"],
        underlying_type: row["UNDERLYINGTYPE"],
        underlying_price: row["UNDERLYINGSETTLEPRICE"],
        last_delivery_date: row["LASTDELDATE"].present? ? Date.iso8601(row["LASTDELDATE"]) : nil
      )
    end
  end
end
