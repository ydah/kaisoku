# frozen_string_literal: true

require 'English'

module Kaisoku
  module Preload
    class Server
      attr_reader :generation, :last_restart_reason, :last_heartbeat_at, :worker_failures, :disabled_reason

      def initialize(configuration: Configuration.new, checksum: Checksum.new)
        @configuration = configuration
        @checksum = checksum
        @generation = 0
        @last_restart_reason = 'initial boot'
        @last_heartbeat_at = nil
        @worker_failures = 0
        @disabled_reason = nil
        @loaded_checksums = {}
        boot!
      end

      def boot!
        @generation += 1
        heartbeat!
        @loaded_checksums = loaded_file_checksums
      end

      def stale_for?(changed_paths)
        Array(changed_paths).any? do |path|
          relative = @configuration.relative_path(path)
          @configuration.boot_impact_file?(relative) || loaded_file_changed?(relative)
        end
      end

      def refresh_if_needed(changed_paths)
        return false if disabled?
        return false unless stale_for?(changed_paths)

        @last_restart_reason = "changed: #{Array(changed_paths).join(', ')}"
        boot!
        true
      end

      def run
        raise Error, "preload disabled: #{disabled_reason}" if disabled?

        refresh_if_needed([])
        heartbeat!
        reader, writer = IO.pipe
        pid = fork do
          begin
            reader.close
            Marshal.dump(yield, writer)
          ensure
            writer.close
          end
          exit! 0
        end
        writer.close
        result = Marshal.load(reader)
        Process.wait(pid)
        if $CHILD_STATUS.success?
          @worker_failures = 0
          heartbeat!
          return result
        end

        @worker_failures += 1
        @last_restart_reason = "worker failure: status #{$CHILD_STATUS.exitstatus}"
        boot!
        raise Error, "preload worker exited with status #{$CHILD_STATUS.exitstatus}"
      rescue StandardError
        raise
      ensure
        reader&.close
      end

      def status
        {
          generation: generation,
          loaded_files: @loaded_checksums.length,
          last_restart_reason: last_restart_reason,
          last_heartbeat_at: last_heartbeat_at,
          worker_failures: worker_failures,
          disabled_reason: disabled_reason,
          healthy: !disabled?
        }
      end

      def disable!(reason)
        @disabled_reason = reason
        @last_restart_reason = reason
      end

      def disabled?
        !disabled_reason.nil?
      end

      private

      def heartbeat!
        @last_heartbeat_at = Time.now.to_i
      end

      def loaded_file_changed?(relative)
        return false unless @loaded_checksums.key?(relative)

        current = @checksum.digest(@configuration.absolute_path(relative))
        current != @loaded_checksums[relative]
      end

      def loaded_file_checksums
        $LOADED_FEATURES.each_with_object({}) do |file, checksums|
          absolute = File.expand_path(file)
          next unless @configuration.project_file?(absolute)

          digest = @checksum.digest(absolute)
          checksums[@configuration.relative_path(absolute)] = digest if digest
        end
      end
    end
  end
end
