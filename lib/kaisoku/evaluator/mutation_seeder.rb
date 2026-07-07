# frozen_string_literal: true

require "open3"

module Kaisoku
  module Evaluator
    class MutationSeeder
      Mutation = Struct.new(:file, :original, :replacement, :index, keyword_init: true)

      PATTERNS = {
        "true" => "false",
        "false" => "true",
        "nil" => "false"
      }.freeze

      def initialize(paths:, command:, limit: 10)
        @paths = Array(paths)
        @command = command
        @limit = limit.to_i
      end

      def run
        mutations.first(@limit).map { |mutation| evaluate(mutation) }
      end

      def report
        results = run
        killed = results.count { |result| result[:killed] }
        "Mutation score: #{killed}/#{results.length}"
      end

      def mutations
        ruby_files.flat_map { |file| mutations_for_file(file) }
      end

      def mutations_for_source(file, source)
        PATTERNS.flat_map do |original, replacement|
          source.enum_for(:scan, /\b#{Regexp.escape(original)}\b/).map do
            Mutation.new(file: file, original: original, replacement: replacement, index: Regexp.last_match.begin(0))
          end
        end
      end

      private

      def ruby_files
        @paths.flat_map do |path|
          if File.directory?(path)
            Dir.glob(File.join(path, "**", "*.rb"))
          elsif File.file?(path) && path.end_with?(".rb")
            [path]
          else
            []
          end
        end.uniq.sort
      end

      def mutations_for_file(file)
        mutations_for_source(file, File.read(file))
      end

      def evaluate(mutation)
        source = File.read(mutation.file)
        File.write(mutation.file, mutated_source(source, mutation))
        _output, status = Open3.capture2e(@command)
        { mutation: mutation, killed: !status.success? }
      ensure
        File.write(mutation.file, source) if source
      end

      def mutated_source(source, mutation)
        source.dup.tap do |copy|
          copy[mutation.index, mutation.original.length] = mutation.replacement
        end
      end
    end
  end
end
