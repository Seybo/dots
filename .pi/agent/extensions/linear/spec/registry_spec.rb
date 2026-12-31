# frozen_string_literal: true

require 'tmpdir'
require_relative '../lib/registry'

RSpec.describe Linear::Registry do
  def registry(*workspaces)
    projects = { 'local' => { 'task_provider' => 'local' } }
    workspaces.each_with_index do |key, index|
      projects["app#{index}"] = { 'task_provider' => 'linear', 'linear' => { 'workspace' => key } }
    end
    Dir.mktmpdir do |root|
      Dir.mkdir(File.join(root, '.private'))
      File.write(File.join(root, '.private/projects.yml'), { 'projects' => projects }.to_yaml)
      described_class.new(env: { 'STOW_DIR' => root })
    end
  end

  it 'uses the shared workspace of Linear projects only' do
    expect(registry('example', 'example').workspace).to eq('example')
  end

  it 'does not guess a workspace when there is no unambiguous configuration' do
    [[], [nil], [' '], ['example', nil], %w[example other]].each do |keys|
      expect { registry(*keys).workspace }.to raise_error(Linear::Error, /workspace/)
    end
  end
end
