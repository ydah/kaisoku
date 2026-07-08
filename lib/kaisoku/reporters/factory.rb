# frozen_string_literal: true

module Kaisoku
  module Reporters
    module Factory
      module_function

      def build(format, output: $stdout)
        case format.to_s
        when 'console'
          Console.new(output: output)
        when 'json'
          JSON.new(output: output)
        when 'junit'
          JUnit.new(output: output)
        when 'tui'
          TUI.new(output: output)
        else
          raise Error, "unknown reporter: #{format}"
        end
      end
    end
  end
end
