# frozen_string_literal: true

require "json"

module Kaisoku
  module LSP
    class MessageIO
      def initialize(input: $stdin, output: $stdout)
        @input = input
        @output = output
      end

      def read
        headers = read_headers
        length = headers["content-length"].to_i
        return nil if length.zero?

        JSON.parse(@input.read(length))
      end

      def write(payload)
        json = JSON.generate(payload)
        @output.write("Content-Length: #{json.bytesize}\r\n\r\n#{json}")
        @output.flush
      end

      private

      def read_headers
        headers = {}
        while (line = @input.gets)
          line = line.strip
          break if line.empty?

          key, value = line.split(/:\s*/, 2)
          headers[key.downcase] = value
        end
        headers
      end
    end
  end
end
