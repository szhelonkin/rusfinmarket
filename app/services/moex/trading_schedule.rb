module Moex
  # Trading sessions and current open/closed status for a MOEX board.
  #
  # The futures engine publishes its weekly timetable and the schedule of the
  # nearest trading day in /iss/engines/futures.json. The service uses the
  # dated session_schedule rows so weekend and holiday sessions are handled
  # correctly, and falls back to an "unknown" status if the API is unavailable.
  class TradingSchedule
    PATH = "/iss/engines/futures.json".freeze
    TIME_ZONE = "Europe/Moscow"
    NON_TRADING_TYPES = %w[settlement_session clearing_session].freeze

    include Table

    Session = Data.define(:trade_date, :boardid, :secid, :type, :title, :time_from, :time_till) do
      def active?(now)
        time_from <= now && (time_till.nil? || now < time_till)
      end

      def upcoming?(now)
        time_till.present? && time_from > now
      end

      def today?(now)
        time_from.to_date == now.to_date
      end

      def time_range
        return time_from.strftime("%H:%M") if time_till.nil?

        "#{time_from.strftime("%H:%M")}–#{time_till.strftime("%H:%M")}"
      end
    end

    Status = Data.define(:available, :open, :current, :next_session, :sessions, :now) do
      def available? = available
      def open? = open

      def today_sessions
        sessions.select { |session| session.today?(now) }
      end

      def upcoming_sessions
        sessions.select { |session| session.upcoming?(now) }
      end
    end

    def initialize(client: Client.new, now: nil)
      @client = client
      @now = now || Time.find_zone!(TIME_ZONE).now
    end

    def call(board: nil, secid: nil)
      sessions = relevant_sessions(board: board, secid: secid)
      current = sessions
        .select { |session| session.active?(@now) }
        .max_by { |session| specificity(session, board, secid) }
      upcoming = sessions
        .select { |session| session.upcoming?(@now) }
        .min_by(&:time_from)

      Status.new(
        available: true,
        open: !current.nil?,
        current: current,
        next_session: upcoming,
        sessions: sessions.sort_by(&:time_from),
        now: @now
      )
    rescue Client::Error
      Status.new(
        available: false,
        open: false,
        current: nil,
        next_session: nil,
        sessions: [],
        now: @now
      )
    end

    private

    def relevant_sessions(board:, secid:)
      payload = @client.get_json(PATH, "iss.meta": "off")
      types = table(payload, "session_schedule.types").to_h { |row| [ row["type"], row["title"] ] }

      table(payload, "session_schedule")
        .filter_map { |row| build_session(row, types) }
        .select { |session| trading_session?(session) }
        .select { |session| applies_to?(session, board, secid) }
    end

    def build_session(row, types)
      time_from = parse_time(row["time_from"])
      return if time_from.nil?

      Session.new(
        trade_date: parse_date(row["trade_session_date"]),
        boardid: row["boardid"],
        secid: row["secid"],
        type: row["type"],
        title: types[row["type"]].presence,
        time_from: time_from,
        time_till: parse_time(row["time_till"])
      )
    end

    def trading_session?(session)
      NON_TRADING_TYPES.exclude?(session.type)
    end

    def applies_to?(session, board, secid)
      board_matches = board.blank? || session.boardid == "-" || session.boardid == board
      secid_matches = secid.blank? || session.secid == "-" || session.secid == secid

      board_matches && secid_matches
    end

    def specificity(session, board, secid)
      score = 0
      score += 1 if board.present? && session.boardid == board
      score += 2 if secid.present? && session.secid == secid
      score
    end

    def parse_time(value)
      return if value.blank?

      Time.find_zone!(TIME_ZONE).parse(value)
    rescue ArgumentError
      nil
    end

    def parse_date(value)
      Date.iso8601(value) if value.present?
    rescue Date::Error
      nil
    end
  end
end
