# frozen_string_literal: true

require 'minitest/autorun'
require 'stringio'

require_relative '../scripts/hunkit'

# Exercises command-line routing without entering the launch workflow.
class HunkitCliSpec < Minitest::Test
  class FakeRunner
    class << self
      attr_accessor :options
    end

    def initialize(**options)
      self.class.options = options
    end

    def run; end
  end

  def setup
    FakeRunner.options = nil
  end

  def test_without_arguments_reviews_the_latest_commit
    status = run_cli([])

    assert_equal 0, status
    assert_equal 1, FakeRunner.options.fetch(:review).fetch(:last_count)
  end

  def test_routes_a_last_commit_count
    status = run_cli(%w[--last 2])

    assert_equal 0, status
    assert_equal 2, FakeRunner.options.fetch(:review).fetch(:last_count)
  end

  def test_routes_a_squashed_pull_request
    status = run_cli(['--squash'])

    assert_equal 0, status
    assert_equal true, FakeRunner.options.fetch(:review).fetch(:is_squash)
  end

  def test_routes_the_working_tree_diff
    status = run_cli(['--diff'])

    assert_equal 0, status
    assert_empty FakeRunner.options.fetch(:review)
  end

  def test_routes_an_explicit_commit
    status = run_cli(['HEAD~2'])

    assert_equal 0, status
    assert_equal 'HEAD~2', FakeRunner.options.fetch(:review).fetch(:commit_ref)
  end

  def test_rejects_invalid_last_commit_counts
    %w[0 -1 two].each do |count|
      error = StringIO.new

      status = run_cli(['--last', count], error: error)

      assert_equal 2, status
      assert_includes error.string, 'Usage:'
    end
  end

  def test_rejects_multiple_arguments
    error = StringIO.new

    status = run_cli(%w[--diff HEAD], error: error)

    assert_equal 2, status
    assert_includes error.string, 'Usage:'
  end

  def test_rejects_unknown_options
    error = StringIO.new

    status = run_cli(['--staged'], error: error)

    assert_equal 2, status
    assert_includes error.string, 'Usage:'
  end

  private

  def run_cli(arguments, error: StringIO.new)
    Hunkit.cli(
      arguments,
      env: {},
      output: StringIO.new,
      error: error,
      runner_class: FakeRunner
    )
  end
end
