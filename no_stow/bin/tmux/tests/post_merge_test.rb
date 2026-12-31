# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'minitest/autorun'
require 'open3'
require 'rbconfig'
require 'tmpdir'

class PostMergeTest < Minitest::Test
  HELPER = File.expand_path('../post-merge.rb', __dir__)

  def setup
    @root = Dir.mktmpdir
    @project = File.join(@root, 'qa')
    @checkout = File.join(@project, '1st')
    @file = File.join(@project, 'post-merge.json')
    config = File.join(@root, '.private')
    FileUtils.mkdir_p([@checkout, config])
    File.write(File.join(config, 'projects.yml'), <<~YAML)
      projects:
        qa:
          checkout_layout: ordinal_workspaces
          code_root: qa
    YAML
    @env = { 'STOW_DIR' => @root, 'DEV_ROOT' => @root, 'TMUX_PANE' => nil }
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_later_pr_updates_the_task_entry_without_touching_other_tasks
    record('task_id' => 'QA-101', 'actions' => ['Check staging', 'Check logs'])
    record('task_id' => 'QA-102', 'actions' => ['Enable the flag'])
    record('task_id' => 'QA-101', 'pr' => 7, 'actions' => ['Check logs'])

    assert_equal({ 'pr:7' => { 'task_id' => 'QA-101', 'pr' => 7, 'actions' => ['Check logs'] },
                   'task:QA-102' => { 'task_id' => 'QA-102', 'actions' => ['Enable the flag'] } }, entries)
    assert_equal 0o600, File.stat(@file).mode & 0o777
    refute_path_exists File.join(@checkout, 'post-merge.json')
    refute_path_exists File.join(@project, 'active-work.json')
  end

  def test_an_empty_action_list_only_removes_the_matching_entry
    record('pr' => 7, 'actions' => [])
    refute_path_exists @file

    record('pr' => 7, 'actions' => ['Check staging'])
    record('pr' => 8, 'actions' => ['Check logs'])
    record('pr' => 7, 'actions' => [])
    assert_equal({ 'pr:8' => { 'pr' => 8, 'actions' => ['Check logs'] } }, entries)
  end

  def test_a_task_only_update_keeps_the_known_pr_number
    record('task_id' => 'QA-101', 'pr' => 7, 'actions' => ['Check staging'])
    record('task_id' => 'QA-101', 'actions' => ['Check logs'])
    assert_equal({ 'pr:7' => { 'task_id' => 'QA-101', 'pr' => 7, 'actions' => ['Check logs'] } }, entries)
  end

  def test_missing_actions_does_not_remove_an_entry
    record('pr' => 7, 'actions' => ['Check staging'])
    _output, error, status = run_helper('pr' => 7)
    refute_predicate status, :success?
    assert_includes error, 'actions'
    assert_equal ['Check staging'], entries.fetch('pr:7').fetch('actions')
  end

  private

  def record(data)
    _output, error, status = run_helper(data)
    assert_predicate status, :success?, error
  end

  def run_helper(data)
    Open3.capture3(@env, RbConfig.ruby, HELPER, @checkout, stdin_data: JSON.generate(data))
  end

  def entries = JSON.parse(File.read(@file))
end
