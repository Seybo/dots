# frozen_string_literal: true

require 'rspec'
require 'webmock/rspec'
require_relative '../lib/client'

RSpec.describe 'Searching Linear issues' do
  let(:client) { Linear::Client.new(api_key: 'test-key') }
  let(:issue) do
    { 'id' => 'issue-uuid', 'identifier' => 'QA-123', 'title' => 'Cached prices',
      'url' => 'https://linear.app/acme/issue/QA-123/cached-prices', 'archivedAt' => nil,
      'team' => { 'id' => 'team', 'key' => 'QA', 'name' => 'QA' },
      'state' => { 'id' => 'started', 'name' => 'In Progress', 'type' => 'started' },
      'assignee' => { 'id' => 'another-user', 'name' => 'Another developer' } }
  end

  def page(nodes, is_next: false, cursor: nil)
    { body: JSON.generate('data' => { 'organization' => { 'urlKey' => 'acme' }, 'searchIssues' => {
                            'nodes' => nodes, 'pageInfo' => { 'hasNextPage' => is_next, 'endCursor' => cursor }
                          } }) }
  end

  it 'searches every page without assignee/team/status filters or comment searching' do
    archived = issue.merge('id' => 'archived', 'identifier' => 'OPS-12', 'archivedAt' => '2026-01-01T00:00:00Z',
                           'team' => { 'id' => 'data', 'key' => 'OPS', 'name' => 'QA Data' },
                           'state' => { 'id' => 'done', 'name' => 'Done', 'type' => 'completed' }, 'assignee' => nil)
    canceled = issue.merge('id' => 'canceled',
                           'state' => { 'id' => 'canceled', 'name' => 'Canceled',
                                        'type' => 'canceled' })
    stub_request(:post, Linear::Client::ENDPOINT)
      .to_return(page([issue], is_next: true, cursor: 'next'), page([archived, canceled]))

    result = client.search_issues('cached prices', workspace: 'acme')
    expect(result).to include('query' => 'cached prices', 'issues_count' => 3, 'is_complete' => true)
    expect(result.fetch('issues')).to eq([issue.merge('is_archived' => false),
                                          archived.merge('is_archived' => true),
                                          canceled.merge('is_archived' => false)])
    expect(result.fetch('scope')).to include('acme:', 'titles and descriptions', 'no comments', 'all statuses')
    expect(result.fetch('completeness')).to include('pages exposed by Linear', 'not proof')
    expect(result.fetch('provider_limits'))
      .to include('30 requests/minute', 'caps retrieved candidates', 'matching issues may be omitted')
    expect(WebMock).to(have_requested(:post, Linear::Client::ENDPOINT).with do |request|
      data = JSON.parse(request.body)
      query = data.fetch('query')
      data.fetch('variables') == { 'term' => 'cached prices', 'after' => 'next' } &&
        query.include?('includeArchived: true') && query.include?('includeComments: false') &&
        !query.include?('filter:') && !query.include?('teamId:') && !query.include?('viewer') &&
        !query.include?('mutation')
    end.once)
  end

  it 'returns an empty complete result only after a successful search' do
    stub_request(:post, Linear::Client::ENDPOINT).to_return(page([]))
    result = client.search_issues('no matching symptom', workspace: 'acme')
    expect(result).to include('issues' => [], 'issues_count' => 0, 'is_complete' => true)
  end

  it 'rejects a blank query without a request' do
    expect { client.search_issues(" \n", workspace: 'acme') }.to raise_error(Linear::Error, /query/)
    expect(WebMock).not_to have_requested(:post, Linear::Client::ENDPOINT)
  end

  it 'does not return accumulated results after a later-page error' do
    stub_request(:post, Linear::Client::ENDPOINT)
      .to_return(page([issue], is_next: true, cursor: 'next'), { status: 429 })
    expect { client.search_issues('cached prices', workspace: 'acme') }.to raise_error(Linear::Error, /incomplete.*429/)
  end

  it 'rejects partial GraphQL data accompanied by errors' do
    response = { 'data' => { 'searchIssues' => { 'nodes' => [] } },
                 'errors' => [{ 'message' => 'Search unavailable' }] }
    stub_request(:post, Linear::Client::ENDPOINT).to_return(body: JSON.generate(response))
    expect { client.search_issues('cached prices', workspace: 'acme') }
      .to raise_error(Linear::Error, /incomplete.*Search unavailable/)
  end

  it 'fails on missing pagination rather than claiming completeness' do
    response = { 'data' => { 'organization' => { 'urlKey' => 'acme' }, 'searchIssues' => { 'nodes' => [] } } }
    stub_request(:post, Linear::Client::ENDPOINT).to_return(body: JSON.generate(response))
    expect { client.search_issues('cached prices', workspace: 'acme') }
      .to raise_error(Linear::Error, /incomplete.*pagination/)
  end

  it 'rejects another workspace instead of describing its matches as Acme issues' do
    response = { 'data' => { 'organization' => { 'urlKey' => 'other' } } }
    stub_request(:post, Linear::Client::ENDPOINT).to_return(body: JSON.generate(response))
    expect { client.search_issues('cached prices', workspace: 'acme') }.to raise_error(Linear::Error, /workspace/)
  end

  [->(value) { value.reject { |key| key == 'assignee' } },
   ->(value) { value.merge('assignee' => { 'id' => 'owner' }) },
   ->(value) { value.reject { |key| key == 'state' } }].each_with_index do |incomplete, index|
    it "rejects incomplete match data #{index}" do
      stub_request(:post, Linear::Client::ENDPOINT).to_return(page([incomplete.call(issue)]))
      expect { client.search_issues('cached prices', workspace: 'acme') }.to raise_error(Linear::Error, /incomplete/)
    end
  end
end
