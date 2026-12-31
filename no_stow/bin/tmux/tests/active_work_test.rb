# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'minitest/autorun'
require 'open3'
require 'rbconfig'
require 'tmpdir'

class ActiveWorkTest < Minitest::Test
  HELPER = File.expand_path('../active-work.rb', __dir__)
  THREAD_ID = 'test-thread-1'

  def setup
    @root = Dir.mktmpdir
    @project = File.join(@root, 'qa')
    @checkout = File.join(@project, '1st')
    @other_checkout = File.join(@project, '2nd')
    @file = File.join(@project, 'active-work.json')
    config = File.join(@root, '.private')
    tools = File.join(@root, 'bin')
    FileUtils.mkdir_p([@checkout, @other_checkout, config, tools])
    File.write(File.join(config, 'projects.yml'),
               'projects: {qa: {checkout_layout: ordinal_workspaces, code_root: qa}}')
    tmux = File.join(tools, 'tmux')
    File.write(tmux, <<~SH)
      #!/bin/sh
      [ "$1" = display-message ] && [ "$4" = "$TMUX_PANE" ] || exit 1
      printf 'acme_store\t3\t2\n'
    SH
    File.chmod(0o700, tmux)
    @env = { 'STOW_DIR' => @root, 'DEV_ROOT' => @root, 'PATH' => "#{tools}:#{ENV.fetch('PATH')}",
             'TMUX_PANE' => '%37', 'T3CODE_THREAD_ID' => nil, 'PI_SESSION_ID' => 'first' }
  end

  def teardown = FileUtils.remove_entry(@root)

  def test_records_one_entry_per_pane_across_project_checkouts
    assert_success('register', @checkout, 'pi', 'QA-574', '11509')
    expected = { 'pane_id' => '%37', 'tmux_session' => 'acme_store', 'window' => 3, 'pane' => 2,
                 'checkout' => '1st', 'agent' => 'pi', 'session_id' => 'first', 'task_id' => 'QA-574', 'pr' => 11_509 }
    assert_equal({ '%37' => expected }, entries)
    assert_equal 0o600, File.stat(@file).mode & 0o777

    assert_success('register', @other_checkout, 'pi', env: { 'TMUX_PANE' => '%38' })
    assert_equal %w[%37 %38], entries.keys.sort
    assert_equal '2nd', entries.fetch('%38').fetch('checkout')
    refute_path_exists File.join(@other_checkout, 'active-work.json')
  end

  def test_replacing_a_pane_preserves_the_other_pane
    assert_success('register', @checkout, 'pi', 'QA-574', '11509')
    assert_success('register', @other_checkout, 'pi', env: { 'TMUX_PANE' => '%38' })
    assert_success('register', @checkout, 'pi', env: { 'PI_SESSION_ID' => 'second' })
    refute entries.fetch('%37').key?('pr')
    assert_equal %w[%37 %38], entries.keys.sort
    assert_equal 'second', entries.fetch('%37').fetch('session_id')
  end

  def test_resuming_a_t3_thread_updates_only_that_thread_even_with_an_inherited_pane
    assert_success('register', @checkout, 'pi', 'QA-1')
    pane = entries.fetch('%37')
    env = { 'T3CODE_THREAD_ID' => THREAD_ID, 'TMUX_PANE' => nil, 'PI_SESSION_ID' => 'second' }
    assert_success('register', @other_checkout, 'pi', 'QA-2', env:)
    expected = { 'thread_id' => THREAD_ID, 'checkout' => '2nd', 'agent' => 'pi',
                 'session_id' => 'second', 'task_id' => 'QA-2' }
    assert_equal({ '%37' => pane, "t3:#{THREAD_ID}" => expected }, entries)

    assert_success('register', @other_checkout, 'pi', 'QA-2', '123', env: { 'T3CODE_THREAD_ID' => THREAD_ID })
    updated = expected.merge('pr' => 123, 'session_id' => 'first')
    assert_equal({ '%37' => pane, "t3:#{THREAD_ID}" => updated }, entries)
  end

  def test_records_the_full_cli_thread_id
    thread_id = 'mcp:12345678-1234-4567-8910-123456789abc'
    assert_success('register', @other_checkout, 'pi', 'QA-2', env: { 'T3CODE_THREAD_ID' => thread_id })
    entry = entries.fetch("t3:#{thread_id}")
    assert_equal thread_id, entry.fetch('thread_id')
    assert_equal '2nd', entry.fetch('checkout')
  end

  def test_skips_unknown_locations_and_unregistered_checkouts
    assert_success('register', @checkout, 'pi', env: { 'TMUX_PANE' => nil })
    assert_success('register', @root, 'pi')
    assert_success('register', @root, 'pi', env: { 'T3CODE_THREAD_ID' => THREAD_ID })
    refute_path_exists @file
  end

  def test_a_linked_worktree_uses_its_registered_checkout
    worktree = File.join(@root, 'task-worktree')
    git('init', '--quiet')
    git('-c', 'user.email=test@example.com', '-c', 'user.name=Test', 'commit', '--allow-empty', '-qm', 'Initial commit')
    git('worktree', 'add', '--quiet', '--detach', worktree)

    assert_success('register', worktree, 'pi')
    assert_equal '1st', entries.fetch('%37').fetch('checkout')
    refute_path_exists File.join(worktree, 'active-work.json')
  end

  def test_concurrent_registrations_preserve_panes_and_threads
    locations = [{}, { 'TMUX_PANE' => '%38' }, { 'T3CODE_THREAD_ID' => THREAD_ID, 'TMUX_PANE' => nil }]
    registrations = locations.map { |env| Thread.new { run_helper('register', @checkout, 'pi', env:) } }
    registrations.each do |registration|
      _output, error, status = registration.value
      assert_predicate status, :success?, error
    end
    assert_equal ['%37', '%38', "t3:#{THREAD_ID}"], entries.keys.sort
  end

  def test_failed_read_does_not_overwrite_existing_state
    File.write(@file, 'invalid JSON')
    _output, error, status = run_helper('register', @checkout, 'pi')
    refute_predicate status, :success?
    assert_includes error, 'active-work:'
    assert_equal 'invalid JSON', File.read(@file)
  end

  private

  def git(*args)
    _output, error, status = Open3.capture3('git', '-C', @checkout, *args)
    assert_predicate status, :success?, error
  end

  def assert_success(*args, env: {})
    _output, error, status = run_helper(*args, env:)
    assert_predicate status, :success?, error
  end

  def run_helper(*args, env: {})
    Open3.capture3(@env.merge(env), RbConfig.ruby, HELPER, *args)
  end

  def entries = JSON.parse(File.read(@file))
end
