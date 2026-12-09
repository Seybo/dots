# frozen_string_literal: true

require 'rspec'
require 'tmpdir'
require 'fileutils'
require_relative '../lib/task'

RSpec.describe Linear::Task do
  let(:client) { instance_double(Linear::Client) }
  let(:issue) do
    { 'id' => 'issue-uuid', 'identifier' => 'HC-123', 'title' => 'Fix checkout', 'description' => '# Body',
      'url' => 'https://linear.app/shakacode/issue/HC-123/fix', 'branchName' => 'provider/hc-123-fix',
      'team' => { 'id' => 'team', 'key' => 'HC' } }
  end
  let(:destination) { { 'team_id' => 'team' } }
  let(:task) { described_class.new(client: client, registry: @registry) }
  let(:source) { File.join(@task_root, 'draft01', 'task.md') }

  before do
    scratch = File.expand_path('../../../../../agents_tmp', __dir__)
    FileUtils.mkdir_p(scratch)
    @root = Dir.mktmpdir('linear-spec-', scratch)
    @task_root = File.join(@root, '_tasks')
    FileUtils.mkdir_p(File.dirname(source))
    File.write(source, "# Story details\n\nName: Fix checkout\n\n# Context\n\nBody\n")
    FileUtils.mkdir_p(File.join(@root, '.ai'))
    File.write(File.join(@root, '.ai/projects.yml'), { 'projects' => {
      'hc' => { 'checkout_layout' => 'direct', 'checkout_path' => @root, 'task_provider' => 'linear',
                'linear' => { 'workspace' => 'shakacode', 'team' => 'HC', 'status' => 'Ready for Development' } },
      'local' => { 'checkout_layout' => 'direct', 'checkout_path' => @root, 'task_provider' => 'local' }
    } }.to_yaml)
    @registry = Linear::Registry.new(env: { 'STOW_DIR' => @root })
    allow(client).to receive(:discover).and_return(destination)
    allow(client).to receive(:create_issue).and_return(issue)
    allow(client).to receive(:get_issue).and_return(issue)
    allow(client).to receive(:identifier).and_return('HC-123')
  end

  after { FileUtils.remove_entry(@root) }

  it 'converts a draft, adds the issue link and preserves the remaining authored content' do
    original = File.read(source)
    result = task.convert('hc', source, 'Bug')
    path = File.join(@task_root, 'HC-123-fix-checkout', 'task.md')
    expect(result).to include('task_path' => path, 'branchName' => 'provider/hc-123-fix')
    expect(File.read(path)).to eq(
      original.sub("Name: Fix checkout\n", "Name: Fix checkout\nLinear: #{issue.fetch('url')}\n")
    )
    expect(File.exist?(source)).to be(false)
    expect(File.exist?(File.join(@root, '.git'))).to be(false)
    expect(client).to have_received(:create_issue).with(
      { 'title' => 'Fix checkout', 'description' => "# Context\n\nBody\n", 'type' => 'Bug' }, destination
    )
    expect(JSON.parse(File.read(File.join(File.dirname(path), 'config.json'))).fetch('linear'))
      .to include('id' => 'issue-uuid', 'identifier' => 'HC-123', 'branch_name' => 'provider/hc-123-fix')
    expect(JSON.parse(File.read(File.join(File.dirname(path), 'config.json'))).keys).to eq(['linear'])
  end

  context 'with a draft for an existing issue' do
    before do
      File.write(source, "# Story details\n\nName: Fix checkout\nPR:\nExisting issue: HC-123\n\n" \
                         "# Context\n\n- [Design](https://example.com/design)\n")
      allow(client).to receive(:update_issue).and_return(issue)
    end

    it 'updates and verifies the issue before consuming the draft and storing its identity' do
      saved = issue.merge('description' => "# Context\n\n* [Design](<https://example.com/design>)",
                          'branchName' => 'provider/updated')
      allow(client).to receive(:get_issue).with('HC-123').and_return(issue, saved)

      result = task.convert('hc', source)

      expect(client).to have_received(:update_issue).once.with(
        'issue-uuid', 'title' => 'Fix checkout', 'description' => "# Context\n\n- [Design](https://example.com/design)\n"
      )
      expect(client).not_to have_received(:create_issue)
      expect(result).to include('identifier' => 'HC-123', 'branchName' => 'provider/updated')
      expect(File.exist?(source)).to be(false)
      path = result.fetch('task_path')
      expect(File.read(path)).to eq("# Story details\n\nName: Fix checkout\nLinear: #{issue.fetch('url')}\nPR:\n\n" \
                                    "# Context\n\n- [Design](https://example.com/design)\n")
      config = JSON.parse(File.read(File.join(File.dirname(path), 'config.json')))
      expect(config.fetch('linear')).to include('id' => 'issue-uuid')
    end

    it 'converts without writing to Linear if the published issue already matches' do
      issue['description'] = "# Context\n\n- [Design](https://example.com/design)"

      expect(task.convert('hc', source)).to include('identifier' => 'HC-123')
      expect(client).not_to have_received(:update_issue)
      expect(client).not_to have_received(:create_issue)
    end

    it 'keeps the draft intact on a mismatched read-back' do
      original = File.read(source)

      expect { task.convert('hc', source) }.to raise_error(Linear::Error, /read-back did not match/)
      expect(File.read(source)).to eq(original)
      expect(File.exist?(File.join(File.dirname(source), 'config.json'))).to be(false)
      expect(client).to have_received(:update_issue).once
      expect(client).not_to have_received(:create_issue)
    end

    it 'does not update an issue that already has a local task' do
      FileUtils.mkdir_p(File.join(@task_root, 'HC-123-other-title'))

      expect { task.convert('hc', source) }.to raise_error(Linear::Error, /already exists/)
      expect(client).not_to have_received(:update_issue)
      expect(client).not_to have_received(:create_issue)
    end

    it 'rejects creation arguments rather than falling back to a new issue' do
      expect { task.convert('hc', source, 'Bug') }.to raise_error(Linear::Error, /does not accept/)
      expect(client).not_to have_received(:update_issue)
      expect(client).not_to have_received(:create_issue)
    end

    it 'rejects an invalid target rather than falling back to a new issue' do
      File.write(source, File.read(source).sub('Existing issue: HC-123', 'Existing issue: 123'))

      expect { task.convert('hc', source, 'Bug') }.to raise_error(Linear::Error, /full Linear issue identifier/)
      expect(client).not_to have_received(:update_issue)
      expect(client).not_to have_received(:create_issue)
    end
  end

  it 'passes an explicit parent through conversion and returns the relationship' do
    issue['parent'] = { 'id' => 'parent-uuid', 'identifier' => 'HC-503', 'url' => 'https://linear.app/x/issue/HC-503' }
    result = task.convert('hc', source, 'Feature', parent: 'HC-503')

    expect(client).to have_received(:create_issue).with(hash_including('parent' => 'HC-503'), destination)
    expect(result.fetch('parent')).to eq(issue.fetch('parent'))
    expect(File.exist?(result.fetch('task_path'))).to be(true)
  end

  it 'leaves the draft unchanged when the parent cannot be resolved' do
    original = File.read(source)
    allow(client).to receive(:create_issue).and_raise(Linear::Error, 'Parent was not found')

    expect { task.convert('hc', source, 'Feature', parent: 'HC-503') }.to raise_error(Linear::Error, /Parent/)
    expect(File.read(source)).to eq(original)
    expect(File.exist?(File.join(File.dirname(source), 'config.json'))).to be(false)
  end

  it 'preserves unrelated task metadata' do
    File.write(File.join(File.dirname(source), 'config.json'), JSON.generate('other' => { 'value' => 1 }))
    result = task.convert('hc', source, 'Chore')
    config = JSON.parse(File.read(File.join(File.dirname(result.fetch('task_path')), 'config.json')))
    expect(config.fetch('other')).to eq('value' => 1)
  end

  it 'imports an existing issue without a mutation and exposes the title for later updates' do
    result = task.import('hc', 'HC-123')
    expect(File.read(result.fetch('task_path'))).to eq(
      "# Story details\n\nName: Fix checkout\nLinear: #{issue.fetch('url')}\n\n# Context\n\n# Body"
    )
    expect(client).not_to have_received(:create_issue)
    expect(result).to include('identifier' => 'HC-123', 'url' => issue.fetch('url'))
  end

  ['Plain-text description', "## Details\n\nBody", "Preamble\n\n# Details\n\nBody"].each do |description|
    it "preserves imported content on explicit update: #{description.lines.first.strip}" do
      issue['description'] = description
      result = task.import('hc', 'HC-123')
      allow(client).to receive(:update_issue).and_return(issue)

      task.update('HC-123', result.fetch('task_path'))

      expect(client).to have_received(:update_issue).with(
        'issue-uuid', 'title' => 'Fix checkout', 'description' => "# Context\n\n#{description}"
      )
    end
  end

  it 'leaves the draft untouched after failed or uncertain creation' do
    original = File.read(source)
    allow(client).to receive(:create_issue).and_raise(Linear::Error, 'Uncertain; inspect Linear')
    expect { task.convert('hc', source, 'Bug') }.to raise_error(Linear::Error, /inspect Linear/)
    expect(File.read(source)).to eq(original)
    expect(File.exist?(File.join(File.dirname(source), 'config.json'))).to be(false)
  end

  it 'records a successful remote creation even when a local destination collision prevents rename' do
    FileUtils.mkdir_p(File.join(@task_root, 'HC-123-fix-checkout'))
    expect { task.convert('hc', source, 'Bug') }.to raise_error(Linear::Error, /HC-123/)
    expect(File.exist?(source)).to be(true)
    expect { task.convert('hc', source, 'Bug') }.to raise_error(Linear::Error, /already associated/)
    expect(client).to have_received(:create_issue).once
  end

  it 'rejects an existing issue task before creating another remote issue' do
    FileUtils.mkdir_p(File.join(@task_root, 'HC-123-other-title'))
    expect { task.import('hc', 'HC-123') }.to raise_error(Linear::Error, /already exists/)
    expect(client).not_to have_received(:create_issue)
  end

  it 'rejects paths outside the project, nesting, unsupported providers and missing titles before creation' do
    expect { task.convert('hc', File.join(@root, 'task.md'), 'Bug') }.to raise_error(Linear::Error)
    expect { task.convert('local', source, 'Bug') }.to raise_error(Linear::Error, /task_provider/)
    nested = File.join(File.dirname(source), 'nested', 'task.md')
    FileUtils.mkdir_p(File.dirname(nested))
    File.write(nested, File.read(source))
    expect { task.convert('hc', nested, 'Bug') }.to raise_error(Linear::Error, /direct child/)
    File.write(source, '# Context')
    expect { task.convert('hc', source, 'Bug') }.to raise_error(Linear::Error, /Name:/)
    expect(client).not_to have_received(:create_issue)
  end

  it 'rejects an imported issue from a different team' do
    issue['team']['id'] = 'another-team'
    expect { task.import('hc', 'HC-123') }.to raise_error(Linear::Error, /team/)
  end

  it 'finds updates by the full identifier and rejects ambiguous folders' do
    result = task.convert('hc', source, 'Bug')
    expect(@registry.task_path('HC-123')).to eq(result.fetch('task_path'))
    allow(client).to receive(:update_issue).and_return(issue)
    task.update('HC-123')
    expect(client).to have_received(:update_issue).with(
      'issue-uuid', 'title' => 'Fix checkout', 'description' => "# Context\n\nBody\n"
    )
    second = File.join(@task_root, 'HC-123-other', 'task.md')
    FileUtils.mkdir_p(File.dirname(second))
    File.write(second, 'Other')
    expect { task.update('HC-123') }.to raise_error(Linear::Error, /exactly one/)
  end

  it 'uses recorded UUID identity for explicit updates and rejects mismatches' do
    result = task.convert('hc', source, 'Feature')
    allow(client).to receive(:update_issue).and_return(issue)
    task.update('HC-123', result.fetch('task_path'))
    expect(client).to have_received(:update_issue).with('issue-uuid', hash_including('title' => 'Fix checkout'))
    issue['id'] = 'different-uuid'
    expect { task.update('HC-123', result.fetch('task_path')) }.to raise_error(Linear::Error, /identity/)
  end
end
