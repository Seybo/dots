# frozen_string_literal: true

require 'json'
require 'minitest/autorun'

require_relative '../scripts/hunkit'

# Exercises synthetic pull-request commit creation without a live Git repository.
class HunkitSquashSpec < Minitest::Test
  def setup
    @repository = '/repo'
    @head = 'a' * 40
    @base_ref = 'b' * 40
    @merge_base = 'c' * 40
    @tree = 'd' * 40
    @temporary_commit = 'e' * 40
    @responses = {}
    @calls = []
    add_success_responses
  end

  def test_creates_one_commit_for_the_exact_pushed_pull_request
    review = squash_review.create

    assert_equal @temporary_commit, review.commit
    assert_nil review.sequence
    assert_equal "Squashed PR #42: #{@merge_base}..#{@head}", review.summary
    pr_view = ['gh', 'pr', 'view', '--json', Hunkit::SquashReview::PR_FIELDS]
    assert_equal 2, @calls.count(pr_view)
    assert_includes @calls, ['git', '-C', @repository, 'pull', '--ff-only']
    assert_includes @calls, ['git', '-C', @repository, 'fetch', 'origin', 'main']
    assert_includes @calls, [
      'git', '-C', @repository, 'commit-tree', @tree,
      '-p', @merge_base, '-m', 'TEMP SQUASHED'
    ]
  end

  def test_rejects_a_dirty_checkout_before_pulling
    respond(git('status', '--porcelain'), stdout: " M app.rb\n")

    error = assert_raises(Hunkit::Error) { squash_review.create }

    assert_equal 'Squash review requires a clean working tree and index', error.message
    refute_includes @calls, git('pull', '--ff-only')
    refute(@calls.any? { |command| command.include?('commit-tree') })
  end

  def test_rejects_when_pulled_head_does_not_match_the_pr
    respond(git('rev-parse', '--verify', 'HEAD^{commit}'), stdout: "#{'f' * 40}\n")

    error = assert_raises(Hunkit::Error) { squash_review.create }

    assert_equal 'Pulled HEAD does not match PR #42 head', error.message
    refute(@calls.any? { |command| command.include?('commit-tree') })
  end

  def test_rejects_a_non_fast_forward_pull
    respond(git('pull', '--ff-only'), status: 1)

    error = assert_raises(Hunkit::Error) { squash_review.create }

    assert_equal 'Unable to fast-forward the current branch', error.message
    refute(@calls.any? { |command| command.include?('commit-tree') })
  end

  private

  def add_success_responses
    add_pull_request_responses
    add_commit_responses
  end

  def add_pull_request_responses
    respond(git('status', '--porcelain'))
    respond(git('branch', '--show-current'), stdout: "feature\n")
    respond(['gh', 'pr', 'view', '--json', Hunkit::SquashReview::PR_FIELDS], stdout: "#{pull_request_json}\n")
    respond(git('pull', '--ff-only'))
    respond(git('rev-parse', '--verify', 'HEAD^{commit}'), stdout: "#{@head}\n")
    respond(git('fetch', 'origin', 'main'))
  end

  def add_commit_responses
    respond(git('merge-base', @head, @base_ref), stdout: "#{@merge_base}\n")
    respond(git('diff', '--quiet', '--exit-code', @merge_base, @head, '--'), status: 1)
    respond(git('rev-parse', '--verify', "#{@head}^{tree}"), stdout: "#{@tree}\n")
    respond(
      git('commit-tree', @tree, '-p', @merge_base, '-m', 'TEMP SQUASHED'),
      stdout: "#{@temporary_commit}\n"
    )
  end

  def pull_request_json
    JSON.generate(
      'number' => 42,
      'state' => 'OPEN',
      'baseRefName' => 'main',
      'baseRefOid' => @base_ref,
      'headRefName' => 'feature',
      'headRefOid' => @head
    )
  end

  def git(*arguments)
    ['git', '-C', @repository, *arguments]
  end

  def respond(command, stdout: '', stderr: '', status: 0)
    @responses[command] = Hunkit::CommandResult.new(stdout, stderr, status)
  end

  def squash_review
    Hunkit::SquashReview.new(
      repository: @repository,
      command_runner: lambda do |command|
        @calls << command
        @responses.fetch(command) { raise "Unexpected command: #{command.inspect}" }
      end
    )
  end
end
