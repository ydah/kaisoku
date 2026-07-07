# frozen_string_literal: true

require "fileutils"
require "open3"
require "shellwords"
require "tmpdir"

module Kaisoku
  module Evaluator
    class Replay
      Result = Struct.new(
        :commit,
        :full_status,
        :selected_status,
        :full_time,
        :selected_time,
        :fallback,
        :safety_violations,
        :precision,
        :apfd,
        :changed_files,
        :selected_count,
        :total_count,
        keyword_init: true
      )

      def initialize(
        commits:,
        branch: "HEAD",
        full_command: "ruby -Ilib exe/kaisoku run --all --reporter json",
        selected_command: "ruby -Ilib exe/kaisoku run --reporter json"
      )
        @commits = commits.to_i
        @branch = branch
        @full_command = full_command
        @selected_command = selected_command
      end

      def run
        commit_list.map { |commit| evaluate_commit(commit) }
      end

      def report
        Report.new(run).render
      end

      private

      def commit_list
        output, status = Open3.capture2("git", "rev-list", "--max-count", @commits.to_s, "--reverse", @branch)
        raise Error, "git rev-list failed" unless status.success?

        output.lines.map(&:strip).reject(&:empty?)
      end

      def evaluate_commit(commit)
        Dir.mktmpdir("kaisoku-eval") do |dir|
          worktree = File.join(dir, "worktree")
          add_worktree(worktree, commit)
          begin
            changed = changed_files(commit)
            full = timed_run(@full_command, worktree)
            selected = timed_run(selected_command_for(changed), worktree)
            violations = Metrics.safety_violations(
              full_failures: full.failed_ids,
              selected_ids: selected.executed_ids
            )
            Result.new(
              commit: commit,
              full_status: full.status,
              selected_status: selected.status,
              full_time: full.time,
              selected_time: selected.time,
              fallback: selected.fallback?,
              safety_violations: violations,
              precision: Metrics.precision(selected_ids: selected.executed_ids, relevant_ids: full.failed_ids),
              apfd: Metrics.apfd(order: selected.executed_ids, fault_detectors: fault_detectors(full.failed_ids)),
              changed_files: changed,
              selected_count: selected.selected_count,
              total_count: selected.total_count || full.executed_ids.length
            )
          ensure
            remove_worktree(worktree)
          end
        end
      end

      def selected_command_for(changed_files)
        files = changed_files.map { |file| Shellwords.escape(file) }.join(" ")
        [@selected_command, files].reject(&:empty?).join(" ")
      end

      def changed_files(commit)
        output, status = Open3.capture2("git", "diff-tree", "--no-commit-id", "--name-only", "-r", commit)
        return [] unless status.success?

        output.lines.map(&:strip).reject(&:empty?)
      end

      def add_worktree(path, commit)
        _output, status = Open3.capture2e("git", "worktree", "add", "--detach", path, commit)
        raise Error, "git worktree add failed" unless status.success?
      end

      def remove_worktree(path)
        Open3.capture2e("git", "worktree", "remove", "--force", path)
      end

      def timed_run(command, chdir)
        started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        output, status = Open3.capture2e(command, chdir: chdir)
        elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
        CommandResult.new(output: output, status: status.exitstatus, time: elapsed)
      end

      def fault_detectors(failed_ids)
        failed_ids.to_h { |id| [id, [id]] }
      end
    end
  end
end
