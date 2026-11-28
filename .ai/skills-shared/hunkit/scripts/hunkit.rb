#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require 'open3'
require 'shellwords'

# Launches Hunk beside the current Pi session without changing the tmux layout.
module Hunkit
  HELP = <<~TEXT
    Usage:
      hunkit.rb                 Review the latest commit
      hunkit.rb --last <count>  Review the last commits
      hunkit.rb --squash        Review the open PR as one commit
      hunkit.rb --diff          Review unstaged and untracked changes
      hunkit.rb <commit>        Review a specific commit
  TEXT

  class Error < StandardError; end

  COMMIT_PATTERN = /\A[0-9a-f]{40,64}\z/
  # Intentional user-visible subject for synthetic review commits, not a temporary implementation.
  SQUASH_COMMIT_SUBJECT = 'TEMP SQUASHED'

  CommandResult = Struct.new(:stdout, :stderr, :exit_status)
  Pane = Struct.new(:id, :left, :top, :width, :height, :command, :is_dead, keyword_init: true)
  PullRequest = Struct.new(:number, :base_ref_name, :base_ref_oid, :head_ref_name, :head_ref_oid, keyword_init: true)
  Review = Struct.new(:commit, :sequence, :summary)

  # Creates a synthetic commit for the exact pushed state of the current branch's open PR.
  class SquashReview
    PR_FIELDS = 'baseRefName,baseRefOid,headRefName,headRefOid,number,state'

    def initialize(repository:, command_runner:)
      @repository = repository
      @command_runner = command_runner
    end

    def create
      validate_clean_checkout!
      branch = current_branch
      read_pull_request(branch)
      pull!
      pull_request = read_pull_request(branch)
      head = resolve_head
      validate_pushed_head!(head, pull_request)
      fetch_base!(pull_request.base_ref_name)
      base = merge_base(head, pull_request.base_ref_oid)
      validate_changes!(base, head)
      build_review(pull_request, base, head)
    end

    private

    def command(*arguments)
      @command_runner.call(arguments)
    end

    def build_review(pull_request, base, head)
      commit = create_commit(resolve_tree(head), base)
      summary = "Squashed PR ##{pull_request.number}: #{base}..#{head}"
      Review.new(commit, nil, summary)
    end

    def validate_clean_checkout!
      result = command('git', '-C', @repository, 'status', '--porcelain')
      raise Error, 'Unable to inspect the working tree before squashing' unless result.exit_status.zero?
      raise Error, 'Squash review requires a clean working tree and index' unless result.stdout.empty?
    end

    def current_branch
      result = command('git', '-C', @repository, 'branch', '--show-current')
      branch = result.stdout.strip
      raise Error, 'Squash review requires a checked-out branch' unless result.exit_status.zero? && !branch.empty?

      branch
    end

    def read_pull_request(branch)
      result = command('gh', 'pr', 'view', '--json', PR_FIELDS)
      raise Error, "No open pull request found for branch: #{branch}" unless result.exit_status.zero?

      data = JSON.parse(result.stdout)
      validate_pull_request!(data, branch)
      PullRequest.new(
        number: data.fetch('number'),
        base_ref_name: data.fetch('baseRefName'),
        base_ref_oid: data.fetch('baseRefOid'),
        head_ref_name: data.fetch('headRefName'),
        head_ref_oid: data.fetch('headRefOid')
      )
    rescue JSON::ParserError, KeyError, TypeError
      raise Error, 'GitHub returned invalid pull request data'
    end

    def validate_pull_request!(data, branch)
      raise Error, "Pull request for #{branch} is not open" unless data['state'] == 'OPEN'
      raise Error, "Pull request head does not match current branch: #{branch}" unless data['headRefName'] == branch
      raise Error, 'GitHub returned an invalid pull request head' unless data['headRefOid'].to_s.match?(COMMIT_PATTERN)
      raise Error, 'GitHub returned an invalid pull request base' unless data['baseRefOid'].to_s.match?(COMMIT_PATTERN)
    end

    def pull!
      result = command('git', '-C', @repository, 'pull', '--ff-only')
      raise Error, 'Unable to fast-forward the current branch' unless result.exit_status.zero?
    end

    def resolve_head
      result = command('git', '-C', @repository, 'rev-parse', '--verify', 'HEAD^{commit}')
      head = result.stdout.strip
      is_valid = result.exit_status.zero? && head.match?(COMMIT_PATTERN)
      raise Error, 'Unable to resolve the pulled HEAD commit' unless is_valid

      head
    end

    def validate_pushed_head!(head, pull_request)
      return if head == pull_request.head_ref_oid

      raise Error, "Pulled HEAD does not match PR ##{pull_request.number} head"
    end

    def fetch_base!(base_ref_name)
      result = command('git', '-C', @repository, 'fetch', 'origin', base_ref_name)
      raise Error, "Unable to fetch PR base branch: #{base_ref_name}" unless result.exit_status.zero?
    end

    def merge_base(head, base_ref_oid)
      result = command('git', '-C', @repository, 'merge-base', head, base_ref_oid)
      base = result.stdout.strip
      raise Error, 'Unable to resolve the PR merge base' unless result.exit_status.zero? && base.match?(COMMIT_PATTERN)

      base
    end

    def validate_changes!(base, head)
      result = command('git', '-C', @repository, 'diff', '--quiet', '--exit-code', base, head, '--')
      return if result.exit_status == 1
      raise Error, 'Unable to inspect the PR diff' unless result.exit_status.zero?

      raise Error, 'The open pull request has no changes to review'
    end

    def resolve_tree(head)
      result = command('git', '-C', @repository, 'rev-parse', '--verify', "#{head}^{tree}")
      tree = result.stdout.strip
      raise Error, 'Unable to resolve the PR head tree' unless result.exit_status.zero? && tree.match?(COMMIT_PATTERN)

      tree
    end

    def create_commit(tree, base)
      result = command('git', '-C', @repository, 'commit-tree', tree, '-p', base, '-m', SQUASH_COMMIT_SUBJECT)
      commit = result.stdout.strip
      raise Error, 'Unable to create the temporary squashed commit' unless result.exit_status.zero?
      raise Error, 'Git returned an invalid temporary commit' unless commit.match?(COMMIT_PATTERN)

      commit
    end
  end

  # Validates the repository and adjacent shell before sending the launch command.
  class Runner
    WINDOW_FORMAT = "\#{window_id}"
    PANE_FORMAT = "\#{pane_id}|\#{pane_left}|\#{pane_top}|\#{pane_width}|\#{pane_height}|" \
                  "\#{pane_current_command}|\#{pane_dead}"

    def initialize(env: ENV, cwd: Dir.pwd, output: $stdout, command_runner: nil, review: {})
      @env = env
      @cwd = File.expand_path(cwd)
      @output = output
      @command_runner = command_runner || method(:capture)
      @commit_ref = review[:commit_ref]
      @last_count = review[:last_count]
      @is_squash = review[:is_squash]
    end

    def run
      current_pane = validate_tmux_context!
      repository = resolve_repository
      validate_hunk!
      target_pane = resolve_right_pane(current_pane)
      validate_idle_shell!(target_pane)
      review = resolve_review(repository)
      validate_working_tree_diff!(repository) unless review.commit
      launch_hunk(repository, target_pane.id, review.commit)
      report_launch(repository, target_pane.id, review)
      repository
    end

    private

    def capture(command)
      stdout, stderr, status = Open3.capture3(*command)
      CommandResult.new(stdout, stderr, status.exitstatus)
    rescue Errno::ENOENT => e
      CommandResult.new('', e.message, 127)
    end

    def command(*arguments)
      @command_runner.call(arguments)
    end

    def validate_tmux_context!
      current_pane = @env['TMUX_PANE'].to_s
      if @env['TMUX'].to_s.empty? || current_pane.empty?
        raise Error, 'Hunkit requires the current Pi to run inside a tmux session'
      end

      current_pane
    end

    def resolve_repository
      result = command('git', '-C', @cwd, 'rev-parse', '--show-toplevel')
      raise Error, 'Current directory is not inside a Git repository' unless result.exit_status.zero?

      path = result.stdout.strip
      raise Error, 'Git repository root is empty' if path.empty?

      File.realpath(path)
    rescue Errno::ENOENT
      raise Error, 'Git repository root does not exist'
    end

    def resolve_review(repository)
      return SquashReview.new(repository: repository, command_runner: @command_runner).create if @is_squash
      return Review.new(resolve_commit(repository), nil) unless @last_count

      sequence = resolve_last_commits(repository)
      Review.new(sequence.first, sequence)
    end

    def resolve_commit(repository)
      return unless @commit_ref

      result = command(
        'git', '-C', repository, 'rev-parse', '--verify', '--end-of-options', "#{@commit_ref}^{commit}"
      )
      raise Error, "Commit not found: #{@commit_ref}" unless result.exit_status.zero?

      commit = result.stdout.strip
      raise Error, "Git returned an invalid commit for: #{@commit_ref}" unless commit.match?(COMMIT_PATTERN)

      commit
    end

    def resolve_last_commits(repository)
      result = command('git', '-C', repository, 'rev-list', '--first-parent', "--max-count=#{@last_count}", 'HEAD')
      raise Error, 'Unable to resolve commits from HEAD' unless result.exit_status.zero?

      commits = result.stdout.lines.map(&:strip)
      raise Error, 'No commits found on HEAD' if commits.empty?

      is_valid = commits.all? { |commit| commit.match?(COMMIT_PATTERN) }
      raise Error, 'Git returned an invalid commit sequence' unless is_valid

      commits.reverse
    end

    def report_launch(repository, pane_id, review)
      @output.puts 'Hunk launched.'
      @output.puts "Repository: #{repository}"
      @output.puts "Commit: #{review.commit}" if review.commit
      @output.puts "Review sequence: #{review.sequence.join(' ')}" if review.sequence
      @output.puts review.summary if review.summary
      @output.puts "Pane: #{pane_id}"
    end

    def validate_hunk!
      result = command('hunk', '--version')
      raise Error, 'Hunk is unavailable on PATH' unless result.exit_status.zero?
    end

    def validate_working_tree_diff!(repository)
      diff = command('git', '-C', repository, 'diff', '--quiet', '--exit-code', '--')
      return if diff.exit_status == 1
      raise Error, 'Unable to inspect the working-tree diff' unless diff.exit_status.zero?

      untracked = command('git', '-C', repository, 'ls-files', '--others', '--exclude-standard')
      raise Error, 'Unable to inspect untracked files' unless untracked.exit_status.zero?
      raise Error, 'No working-tree diff for Hunk to display' if untracked.stdout.strip.empty?
    end

    def resolve_right_pane(current_pane_id)
      panes = panes_in_current_window(current_pane_id)
      current = find_current_pane(panes, current_pane_id)
      candidates = directly_adjacent_right_panes(panes, current)

      raise Error, 'No directly adjacent right pane is available' if candidates.empty?
      raise Error, 'Hunkit requires exactly one directly adjacent right pane' unless candidates.one?

      candidates.first
    end

    def panes_in_current_window(current_pane_id)
      window = command('tmux', 'display-message', '-p', '-t', current_pane_id, WINDOW_FORMAT)
      raise Error, 'Unable to resolve the current tmux window' unless window.exit_status.zero?

      result = command('tmux', 'list-panes', '-t', window.stdout.strip, '-F', PANE_FORMAT)
      raise Error, 'Unable to inspect panes in the current tmux window' unless result.exit_status.zero?

      result.stdout.lines.filter_map { |line| parse_pane(line) }
    end

    def find_current_pane(panes, current_pane_id)
      panes.find { |pane| pane.id == current_pane_id } ||
        raise(Error, 'Current Pi pane is missing from its tmux window')
    end

    def directly_adjacent_right_panes(panes, current)
      right_edge = current.left + current.width + 1
      panes.reject { |pane| pane.id == current.id }.select do |pane|
        pane.left == right_edge && vertically_overlaps?(current, pane)
      end
    end

    def parse_pane(line)
      id, left, top, width, height, pane_command, dead = line.strip.split('|', 7)
      return if [id, left, top, width, height, pane_command, dead].any?(&:nil?)

      Pane.new(
        id: id,
        left: Integer(left, 10),
        top: Integer(top, 10),
        width: Integer(width, 10),
        height: Integer(height, 10),
        command: pane_command,
        is_dead: dead == '1'
      )
    rescue ArgumentError
      nil
    end

    def vertically_overlaps?(first, second)
      first_bottom = first.top + first.height - 1
      second_bottom = second.top + second.height - 1
      first.top <= second_bottom && second.top <= first_bottom
    end

    def validate_idle_shell!(pane)
      shell = File.basename(@env['SHELL'].to_s)
      raise Error, 'SHELL is unavailable' if shell.empty?

      return if !pane.is_dead && pane.command == shell

      raise Error, "Right pane #{pane.id} must be an idle #{shell} shell"
    end

    def launch_hunk(repository, target_pane, commit)
      review_command = commit ? "hunk show #{commit}" : 'hunk diff --watch'
      pane_command = "(cd #{repository.shellescape} && #{review_command})"
      result = command('tmux', 'send-keys', '-t', target_pane, pane_command, 'C-m')
      return if result.exit_status.zero?

      detail = result.stderr.strip
      message = "Failed to launch Hunk in pane #{target_pane}"
      message = "#{message}: #{detail}" unless detail.empty?
      raise Error, message
    end
  end

  def self.cli(argv, env: ENV, output: $stdout, error: $stderr, runner_class: Runner)
    runner_class.new(env: env, output: output, review: parse_options(argv)).run
    0
  rescue Error => e
    error.puts e.message
    2
  end

  def self.parse_options(argv)
    return { last_count: 1 } if argv.empty?
    return parse_last_options(argv) if argv.first == '--last'
    return { is_squash: true } if argv == ['--squash']

    parse_single_option(argv)
  end

  def self.parse_last_options(argv)
    count = argv[1]
    raise Error, HELP unless argv.length == 2 && count.match?(/\A[1-9]\d*\z/)

    { last_count: Integer(count, 10) }
  end

  def self.parse_single_option(argv)
    raise Error, HELP unless argv.length == 1

    argument = argv.first
    raise Error, HELP if argument.start_with?('-') && argument != '--diff'

    argument == '--diff' ? {} : { commit_ref: argument }
  end
end

exit Hunkit.cli(ARGV) if $PROGRAM_NAME == __FILE__
