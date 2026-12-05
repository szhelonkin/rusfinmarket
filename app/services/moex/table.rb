module Moex
  # Turns an ISS response block ({"columns" => [...], "data" => [...]}) into hashes.
  module Table
    private

    def table(payload, key)
      block = payload[key] || {}
      columns = block["columns"] || []

      (block["data"] || []).map { |row| columns.zip(row).to_h }
    end
  end
end
