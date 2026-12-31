# frozen_string_literal: true

require 'rspec'
require 'webmock/rspec'
require_relative '../lib/client'

RSpec.describe 'Reading Linear issue labels' do
  let(:client) { Linear::Client.new(api_key: 'test-key') }
  let(:issue) do
    { 'id' => 'issue-uuid', 'identifier' => 'QA-617', 'title' => 'Fix', 'description' => 'Body',
      'url' => 'https://linear.app/acme/issue/QA-617/fix', 'branchName' => 'provider/qa-617-fix' }
  end
  let(:qa_label) { { 'id' => 'qa-uuid', 'name' => 'qa-required' } }

  def response_page(nodes, is_next: false, cursor: nil)
    labels = { 'nodes' => nodes, 'pageInfo' => { 'hasNextPage' => is_next, 'endCursor' => cursor } }
    { body: JSON.generate('data' => { 'issue' => issue.merge('labels' => labels) }) }
  end

  it 'includes every label name and ID, including a label on a later page' do
    bug = { 'id' => 'bug-uuid', 'name' => 'Bug' }
    stub_request(:post, Linear::Client::ENDPOINT)
      .to_return(response_page([bug], is_next: true, cursor: 'next'), response_page([qa_label]))

    expect(client.get_issue(issue.fetch('url'))).to eq(issue.merge('labels' => [bug, qa_label]))
    expect(WebMock).to(have_requested(:post, Linear::Client::ENDPOINT).with do |request|
      data = JSON.parse(request.body)
      data.fetch('query').include?('includeArchived: true') &&
        data.fetch('variables') == { 'id' => 'issue-uuid', 'after' => 'next' }
    end.once)
    expect(WebMock).not_to(have_requested(:post, Linear::Client::ENDPOINT).with do |request|
      JSON.parse(request.body).fetch('query').include?('mutation')
    end)
  end

  it 'returns an empty array when the issue has no labels' do
    stub_request(:post, Linear::Client::ENDPOINT).to_return(response_page([]))
    expect(client.get_issue('QA-617').fetch('labels')).to eq([])
  end

  it 'does not return a partial label list after a later page fails' do
    stub_request(:post, Linear::Client::ENDPOINT)
      .to_return(response_page([qa_label], is_next: true, cursor: 'next'), { status: 503 })
    expect { client.get_issue('QA-617') }.to raise_error(Linear::Error, /503/)
  end

  it 'rejects partial GraphQL responses rather than reporting a label as absent' do
    response = { 'data' => { 'issue' => issue }, 'errors' => [{ 'message' => 'Labels unavailable' }] }
    stub_request(:post, Linear::Client::ENDPOINT).to_return(body: JSON.generate(response))
    expect { client.get_issue('QA-617') }.to raise_error(Linear::Error, /Labels unavailable/)
  end

  [nil, {}, { 'nodes' => [], 'pageInfo' => { 'hasNextPage' => false } }].each do |labels|
    it "rejects an incomplete labels connection: #{labels.inspect}" do
      stub_request(:post, Linear::Client::ENDPOINT)
        .to_return(body: JSON.generate('data' => { 'issue' => issue.merge('labels' => labels) }))
      expect { client.get_issue('QA-617') }.to raise_error(Linear::Error, /pagination/)
    end
  end

  [{ 'id' => 'qa-uuid' }, { 'name' => 'qa-required' }, nil].each do |label|
    it "rejects incomplete label identity: #{label.inspect}" do
      stub_request(:post, Linear::Client::ENDPOINT).to_return(response_page([label]))
      expect { client.get_issue('QA-617') }.to raise_error(Linear::Error, /incomplete.*label/)
    end
  end
end
