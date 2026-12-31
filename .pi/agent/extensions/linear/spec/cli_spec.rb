# frozen_string_literal: true

require 'rspec'
require 'tempfile'
require_relative '../scripts/linear'

RSpec.describe LinearCli do
  let(:client) { instance_double(Linear::Client) }
  let(:registry) { instance_double(Linear::Registry, workspace: 'acme') }
  let(:body) { "A **Markdown** reply.\n\nKeep the trailing newline.\n" }
  let(:comment) { { 'id' => 'comment-uuid', 'body' => body } }

  it 'posts a Markdown file as a comment without changing its contents' do
    Tempfile.create(['linear-comment-', '.md']) do |file|
      file.write(body)
      file.flush
      allow(client).to receive(:create_comment).with('QA-123', body).and_return(comment)

      expect { described_class.run(['comment-issue', 'QA-123', file.path], client: client, registry: registry) }
        .to output("#{JSON.pretty_generate(comment)}\n").to_stdout
      expect(client).to have_received(:create_comment).with('QA-123', body).once
    end
  end

  it 'reads a comment for verification' do
    allow(client).to receive(:get_comment).with('comment-uuid').and_return(comment)

    expect { described_class.run(%w[get-comment comment-uuid], client: client, registry: registry) }
      .to output("#{JSON.pretty_generate(comment)}\n").to_stdout
  end

  it 'forwards a multi-word search query and prints the complete result' do
    result = { 'issues' => [], 'issues_count' => 0, 'is_complete' => true }
    allow(client).to receive(:search_issues).with('cached prices and savings', workspace: 'acme').and_return(result)

    expect do
      described_class.run(['search-issues', 'cached prices and savings'], client: client, registry: registry)
    end.to output("#{JSON.pretty_generate(result)}\n").to_stdout
  end

  it 'rejects missing or unquoted extra search arguments before querying' do
    expect { described_class.run(['search-issues'], client: client, registry: registry) }
      .to raise_error(Linear::Error, /query/)
    expect { described_class.run(%w[search-issues cached prices], client: client, registry: registry) }
      .to raise_error(Linear::Error, /quote/)
  end

  it 'prints no results when a search is incomplete' do
    allow(client).to receive(:search_issues).and_raise(Linear::Error, 'Search incomplete')
    expect do
      expect do
        described_class.run(['search-issues', 'cached prices'], client: client, registry: registry)
      end.to raise_error(Linear::Error, /incomplete/)
    end.to output('').to_stdout
  end

  it 'prints the complete assigned issue listing' do
    listing = { 'issues' => [{ 'identifier' => 'QA-123' }], 'issues_count' => 1 }
    allow(client).to receive(:list_my_issues).with(workspace: 'acme').and_return(listing)

    expect { described_class.run(['list-my-issues'], client: client, registry: registry) }
      .to output("#{JSON.pretty_generate(listing)}\n").to_stdout
  end

  it 'does not print partial listing output on API failure' do
    allow(client).to receive(:list_my_issues).and_raise(Linear::Error, 'Later page failed')

    expect do
      expect { described_class.run(['list-my-issues'], client: client, registry: registry) }
        .to raise_error(Linear::Error, /Later page failed/)
    end.to output('').to_stdout
  end

  it 'changes an explicitly requested multi-word status and prints the verified issue' do
    saved = { 'identifier' => 'QA-123', 'state' => { 'name' => 'Ready for Development' } }
    allow(client).to receive(:set_issue_status).with('QA-123', 'Ready for Development').and_return(saved)

    expect do
      described_class.run(['set-issue-status', 'QA-123', 'Ready for Development'], client: client, registry: registry)
    end.to output("#{JSON.pretty_generate(saved)}\n").to_stdout
  end

  it 'requires exactly one status argument before changing status' do
    expect do
      described_class.run(%w[set-issue-status QA-123], client: client, registry: registry)
    end.to raise_error(Linear::Error, /status name/)
    expect do
      described_class.run(%w[set-issue-status QA-123 In Progress], client: client, registry: registry)
    end.to raise_error(Linear::Error, /quote/)
  end

  it 'prints no success result when the status change cannot be verified' do
    allow(client).to receive(:set_issue_status).and_raise(Linear::Error, 'Status change could not be verified')

    expect do
      expect do
        described_class.run(%w[set-issue-status QA-123 Done], client: client, registry: registry)
      end.to raise_error(Linear::Error, /could not be verified/)
    end.to output('').to_stdout
  end

  it 'passes parent creation JSON unchanged to the shared client' do
    payload = { 'title' => 'Child', 'type' => 'Feature', 'parent' => 'QA-503' }
    config = { 'workspace' => 'acme' }
    allow(registry).to receive(:config).with('qa').and_return(config)
    allow(client).to receive(:discover).with(config).and_return({})
    allow(client).to receive(:create_issue).with(payload, {}).and_return('identifier' => 'QA-504')

    expect do
      described_class.run(['create-issue', 'qa', JSON.generate(payload)], client: client, registry: registry)
    end.to output(/QA-504/).to_stdout
  end

  it 'passes an optional parent and requester to draft conversion' do
    task = instance_double(Linear::Task)
    allow(Linear::Task).to receive(:new).with(client: client, registry: registry).and_return(task)
    allow(task).to receive(:convert).with('qa', '/draft/task.md', 'Feature',
                                          assignee_id: 'requester', parent: 'QA-503')
                                    .and_return('identifier' => 'QA-504')

    expect do
      described_class.run(%w[convert-draft qa /draft/task.md Feature --parent QA-503 requester],
                          client: client, registry: registry)
    end.to output(/QA-504/).to_stdout
  end

  it 'preserves conversion without a parent option' do
    task = instance_double(Linear::Task)
    allow(Linear::Task).to receive(:new).with(client: client, registry: registry).and_return(task)
    allow(task).to receive(:convert).with('qa', '/draft/task.md', 'Bug',
                                          assignee_id: nil, parent: nil).and_return('identifier' => 'QA-504')

    expect do
      described_class.run(%w[convert-draft qa /draft/task.md Bug], client: client, registry: registry)
    end.to output(/QA-504/).to_stdout
  end

  it 'routes a draft without creation arguments through conversion' do
    task = instance_double(Linear::Task)
    allow(Linear::Task).to receive(:new).with(client: client, registry: registry).and_return(task)
    allow(task).to receive(:convert).with('qa', '/draft/task.md', nil,
                                          assignee_id: nil, parent: nil).and_return('identifier' => 'QA-123')

    expect do
      described_class.run(%w[convert-draft qa /draft/task.md], client: client, registry: registry)
    end.to output(/QA-123/).to_stdout
  end

  it 'rejects missing, repeated or unsupported conversion options before creation' do
    [%w[--parent], %w[--parent QA-503 --parent QA-502], %w[--unknown QA-503]].each do |options|
      expect do
        described_class.run(%w[convert-draft qa /draft/task.md Bug] + options, client: client, registry: registry)
      end.to raise_error(Linear::Error)
    end
  end

  it 'requires a source file before posting' do
    expect { described_class.run(%w[comment-issue QA-123], client: client, registry: registry) }
      .to raise_error(Linear::Error, /comment.md path/)
  end
end
