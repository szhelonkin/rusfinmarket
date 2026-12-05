require "net/http"
require "json"
require "uri"

module Moex
  # Minimal JSON client for the Moscow Exchange ISS API.
  #
  # MOEX serves its certificates from the Russian Trusted Root CA, which is not
  # present in most system trust stores, so the CA is vendored in config/certs
  # and passed explicitly to OpenSSL.
  class Client
    BASE_URL = "https://iss.moex.com".freeze
    DEFAULT_CA_FILE = Rails.root.join("config/certs/russian_trusted_root_ca_pem.crt")

    class Error < StandardError; end

    def initialize(base_url: BASE_URL, ca_file: DEFAULT_CA_FILE, open_timeout: 5, read_timeout: 10)
      @base_url = base_url
      @ca_file = ca_file
      @open_timeout = open_timeout
      @read_timeout = read_timeout
    end

    def get_json(path, params = {})
      uri = build_uri(path, params)

      response = perform(uri)

      unless response.is_a?(Net::HTTPSuccess)
        raise Error, "MOEX API вернул #{response.code} для #{uri.path}"
      end

      JSON.parse(response.body)
    rescue Error
      raise
    rescue JSON::ParserError
      raise Error, "MOEX API вернул некорректный JSON для #{uri.path}"
    rescue Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError => e
      raise Error, "MOEX API недоступен: #{e.message}"
    end

    private

    def build_uri(path, params)
      uri = URI.join(@base_url, path)
      uri.query = URI.encode_www_form(params) if params.any?
      uri
    end

    def perform(uri)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.verify_mode = OpenSSL::SSL::VERIFY_PEER
      http.ca_file = @ca_file.to_s
      http.open_timeout = @open_timeout
      http.read_timeout = @read_timeout

      http.start do |connection|
        request = Net::HTTP::Get.new(uri)
        request["Accept"] = "application/json"
        request["User-Agent"] = "MoexDigitalDashboard/1.0"
        connection.request(request)
      end
    end
  end
end
