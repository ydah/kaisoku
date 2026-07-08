# frozen_string_literal: true

require 'fileutils'
require 'json'

module Kaisoku
  module Evaluator
    class History
      def append(path, payload)
        FileUtils.mkdir_p(File.dirname(path))
        File.open(path, 'a') do |file|
          file.puts(JSON.generate(record(payload)))
        end
      end

      private

      def record(payload)
        payload.merge(recorded_at: Time.now.to_i)
      end
    end
  end
end
