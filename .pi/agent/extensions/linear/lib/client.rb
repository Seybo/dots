# frozen_string_literal: true

require 'json'
require 'net/http'
require 'uri'
require_relative 'markdown'

module Linear
  class Error < StandardError; end

  class Client
    ENDPOINT = 'https://api.linear.app/graphql'
    ISSUE_FIELDS = 'id identifier title description url branchName archivedAt state { id name } ' \
                   'team { id key name } parent { id identifier url }'
    COMMENT_FIELDS = "id body url issue { #{ISSUE_FIELDS} }".freeze
    SUMMARY_FIELDS = 'id identifier title url archivedAt team { id key name } state { id name type }'
    TYPES = %w[Bug Feature Improvement Chore].freeze
    WRITE_WARNING = 'Write outcome may be uncertain; inspect Linear before retrying. Do not blindly repeat the write.'
    STATUS_READ_DELAYS = [0, 1, 2, 4, 8, 16].freeze

    def initialize(api_key: ENV.fetch('LINEAR_API_KEY', nil))
      @api_key = api_key
    end

    def get_issue(selector)
      id = identifier(selector)
      issue = nil
      query = "query($id: String!, $after: String) { issue(id: $id) { #{ISSUE_FIELDS} " \
              'labels(first: 100, after: $after, includeArchived: true) { nodes { id name } ' \
              'pageInfo { hasNextPage endCursor } } } }'
      labels = paginate do |cursor|
        data = request(query, { 'id' => id, 'after' => cursor })
        current = validate_issue(data['issue'])
        issue ||= current
        id = issue.fetch('id')
        current['labels']
      end
      unless labels.all? { |label| valid_strings?(label, %w[id name]) }
        raise Error, 'Linear returned incomplete issue label data'
      end

      issue.merge('labels' => labels)
    end

    def list_my_issues(workspace:)
      query = 'query($after: String) { organization { urlKey } viewer { id ' \
              'assignedIssues(first: 100, after: $after, includeArchived: true) { ' \
              "nodes { #{SUMMARY_FIELDS} } pageInfo { hasNextPage endCursor } } } }"
      issues = paginate do |cursor|
        data = request(query, { 'after' => cursor })
        verify_workspace(data, workspace)

        viewer = data['viewer']
        raise Error, 'Linear returned incomplete viewer data' unless valid_strings?(viewer, %w[id])

        viewer['assignedIssues']
      end
      issues.each { |issue| validate_listing_issue(issue) }
      { 'issues' => issues.map { |issue| issue.merge('is_archived' => !issue.fetch('archivedAt').nil?) },
        'issues_count' => issues.size }
    end

    def search_issues(term, workspace:)
      term = term.strip
      raise Error, 'Search query must not be blank' if term.empty?

      query = 'query($term: String!, $after: String) { organization { urlKey } ' \
              'searchIssues(term: $term, first: 100, after: $after, includeArchived: true, includeComments: false) { ' \
              "nodes { #{SUMMARY_FIELDS} assignee { id name } } pageInfo { hasNextPage endCursor } } }"
      issues = paginate do |cursor|
        data = request(query, { 'term' => term, 'after' => cursor })
        verify_workspace(data, workspace)

        data['searchIssues']
      end
      issues.each do |issue|
        validate_listing_issue(issue)
        unless issue.key?('assignee') && (issue['assignee'].nil? || valid_strings?(issue['assignee'], %w[id name]))
          raise Error, 'Linear returned incomplete search assignee data'
        end
      end
      {
        'query' => term,
        'scope' => "#{workspace}: all accessible teams and assignees; all statuses and archives; " \
                   'titles and descriptions only, no comments',
        'is_complete' => true,
        'completeness' => 'All pages exposed by Linear for this query; not proof that every related issue was found.',
        'provider_limits' => 'Linear caps retrieved candidates, so matching issues may be omitted; ' \
                             'search is limited to 30 requests/minute.',
        'issues' => issues.map { |issue| issue.merge('is_archived' => !issue.fetch('archivedAt').nil?) },
        'issues_count' => issues.size
      }
    rescue Error => error
      raise Error, "Linear issue search incomplete: #{error.message}"
    end

    def get_comment(uuid)
      data = request("query($id: String!) { comment(id: $id) { #{COMMENT_FIELDS} } }", { 'id' => uuid })
      validate_comment(data['comment'])
    end

    def create_comment(selector, body)
      raise Error, 'Comment body must not be blank' if body.strip.empty?

      issue = get_issue(selector)
      query = 'mutation($input: CommentCreateInput!) { commentCreate(input: $input) ' \
              "{ success comment { #{COMMENT_FIELDS} } } }"
      input = { 'issueId' => issue.fetch('id'), 'body' => body }
      begin
        data = request(query, { 'input' => input }, is_write: true).fetch('commentCreate')
        raise Error, "Linear mutation did not confirm success. #{WRITE_WARNING}" unless data['success'] == true

        validate_comment(data['comment'])
      rescue Error, KeyError => error
        raise Error, "#{error.message} #{WRITE_WARNING}" unless error.message.include?(WRITE_WARNING)

        raise
      end
    end

    def identifier(selector)
      value = selector.to_s
      if value.start_with?('https://linear.app/')
        value = URI.parse(value).path.split('/').then { |parts| parts[parts.index('issue').to_i + 1] }
      end
      return value if value&.match?(/\A[A-Z][A-Z0-9]*-\d+\z/)

      raise Error, 'Use a full issue identifier (ACME-123) or a linear.app issue URL'
    end

    def discover(config)
      data = request('{ viewer { id } organization { id name urlKey } }')
      verify_workspace(data, config.fetch('workspace'))

      team = exact(connection('teams', 'id name key'), config.fetch('team'), 'team')
      team_id = team.fetch('id')
      states = connection('states', 'id name type', team_id: team_id)
      state = exact(states, config.fetch('status'), 'status')
      labels = connection('labels', 'id name', team_id: team_id)
      destination = {
        'workspace' => data.fetch('organization'), 'team_id' => team_id, 'team_key' => team.fetch('key'),
        'state_id' => state.fetch('id'), 'status' => state.fetch('name'),
        'viewer_id' => data.fetch('viewer').fetch('id'),
        'labels' => TYPES.to_h { |type| [type, exact(labels, type, 'type label').fetch('id')] }
      }
      if config['project']
        project = exact(connection('projects', 'id name', team_id: team_id), config.fetch('project'), 'Project')
        destination['project_id'] = project.fetch('id')
      end
      destination
    end

    def create_issue(params, destination)
      allowed = %w[title type description description_path assignee_id parent]
      unless params.is_a?(Hash) && (params.keys - allowed).empty?
        raise Error,
              "create-issue only accepts #{allowed.join(', ')}"
      end
      raise Error, 'create-issue requires title' if params['title'].to_s.strip.empty?
      raise Error, "type must be #{TYPES.join(', ')}" unless TYPES.include?(params['type'])
      if params.key?('description') && params.key?('description_path')
        raise Error, 'Use description or description_path, not both'
      end

      input = {
        'title' => params.fetch('title').strip, 'teamId' => destination.fetch('team_id'),
        'stateId' => destination.fetch('state_id'),
        'assigneeId' => params['assignee_id'] || destination.fetch('viewer_id'),
        'labelIds' => [destination.fetch('labels').fetch(params.fetch('type'))]
      }
      input['projectId'] = destination['project_id'] if destination['project_id']
      input['description'] = params['description'] if params.key?('description')
      if params['description_path']
        input['description'] =
          Markdown.parse(File.read(File.expand_path(params.fetch('description_path')))).fetch('description')
      end
      parent = get_issue(params.fetch('parent')) if params.key?('parent')
      input['parentId'] = parent.fetch('id') if parent
      created = mutation('issueCreate', 'IssueCreateInput!', input)
      if parent && created.dig('parent', 'id') != parent.fetch('id')
        raise Error, "Created #{created.fetch('identifier')} #{created.fetch('url')}, but its parent relationship " \
                     'could not be verified. Inspect Linear. Do not recreate this issue.'
      end
      created
    end

    def update_issue(uuid, input)
      raise Error, 'Updates only accept title and description' unless (input.keys - %w[title description]).empty?

      mutation('issueUpdate', 'IssueUpdateInput!', input, uuid: uuid)
    end

    def set_issue_status(selector, name)
      raise Error, 'Status name must not be blank' if name.strip.empty?

      issue = get_issue(selector)
      raise Error, 'Linear returned incomplete issue team data' unless valid_strings?(issue['team'], %w[id])

      states = connection('states', 'id name', team_id: issue.fetch('team').fetch('id'))
      state = exact(states, name, 'status')
      raise Error, 'Linear returned incomplete workflow status data' unless valid_strings?(state, %w[id name])

      write_error = nil
      begin
        mutation('issueUpdate', 'IssueUpdateInput!', { 'stateId' => state.fetch('id') }, uuid: issue.fetch('id'))
      rescue Error => error
        write_error = error.message
      end
      verify_status(issue.fetch('id'), state.fetch('id'), write_error)
    end

    private

    def verify_workspace(data, workspace)
      return if workspace && data.dig('organization', 'urlKey') == workspace

      raise Error, 'Linear workspace does not match configuration'
    end

    def verify_status(issue_id, state_id, write_error)
      # Linear can acknowledge a status change before its issue reads reflect it.
      delays = write_error ? [0] : STATUS_READ_DELAYS
      delays.each do |delay|
        sleep(delay) if delay.positive?
        saved = read_issue(issue_id)
        return saved if valid_strings?(saved['state'], %w[id name]) && saved.dig('state', 'id') == state_id
      end
      raise Error, 'Saved status does not match the requested status'
    rescue Error => error
      if write_error
        raise Error, "Status change could not be verified: #{write_error}; #{error.message}. " \
                     'Inspect Linear before another status request.'
      end

      raise Error, "Linear accepted the status update, but verification is pending: #{error.message}. " \
                   'Read the issue again; do not retry the write.'
    end

    def read_issue(id)
      data = request("query($id: String!) { issue(id: $id) { #{ISSUE_FIELDS} } }", { 'id' => id })
      validate_issue(data['issue'])
    end

    def connection(field, fields, team_id: nil)
      paginate do |cursor|
        arguments = 'first: 100, after: $after'
        selection = "#{field}(#{arguments}) { nodes { #{fields} } pageInfo { hasNextPage endCursor } }"
        query = if team_id
                  "query($id: String!, $after: String) { team(id: $id) { #{selection} } }"
                else
                  "query($after: String) { #{selection} }"
                end
        variables = { 'after' => cursor }
        variables['id'] = team_id if team_id
        data = request(query, variables)
        (team_id ? data.fetch('team') : data).fetch(field)
      end
    end

    def paginate
      nodes = []
      cursors = []
      cursor = nil
      loop do
        page = yield(cursor)
        info = page['pageInfo'] if page.is_a?(Hash)
        unless page.is_a?(Hash) && page['nodes'].is_a?(Array) && info.is_a?(Hash) &&
               [true, false].include?(info['hasNextPage']) && info.key?('endCursor')
          raise Error, 'Linear returned incomplete pagination data'
        end

        nodes.concat(page.fetch('nodes'))
        break unless info.fetch('hasNextPage')

        cursor = info['endCursor']
        unless cursor.is_a?(String) && !cursor.empty? && !cursors.include?(cursor)
          raise Error, 'Linear pagination returned a missing or repeated cursor'
        end

        cursors << cursor
      end
      nodes
    end

    def valid_strings?(value, fields)
      value.is_a?(Hash) && fields.all? { |field| value[field].is_a?(String) && !value[field].empty? }
    end

    def validate_listing_issue(issue)
      unless valid_strings?(issue, %w[id identifier title url]) &&
             valid_strings?(issue['team'], %w[id key name]) && valid_strings?(issue['state'], %w[id name type]) &&
             issue.key?('archivedAt') && (issue['archivedAt'].nil? || issue['archivedAt'].is_a?(String))
        raise Error, 'Linear returned incomplete issue listing data'
      end
    end

    def exact(nodes, name, kind)
      matches = nodes.select { |node| node.fetch('name') == name }
      unless matches.size == 1
        raise Error,
              "Expected exactly one Linear #{kind} named #{name.inspect}; found #{matches.size}"
      end

      matches.first
    end

    def mutation(name, input_type, input, uuid: nil)
      declaration = uuid ? '$id: String!, ' : ''
      id_argument = uuid ? 'id: $id, ' : ''
      variables = { 'input' => input }
      variables['id'] = uuid if uuid
      query = "mutation(#{declaration}$input: #{input_type}) { #{name}(#{id_argument}input: $input) " \
              "{ success issue { #{ISSUE_FIELDS} } } }"
      data = request(query, variables, is_write: true).fetch(name)
      unless data.is_a?(Hash) && data['success'] == true
        raise Error, "Linear mutation did not confirm success. #{WRITE_WARNING}"
      end

      validate_issue(data['issue'])
    rescue Error, KeyError => error
      raise Error, "#{error.message} #{WRITE_WARNING}" unless error.message.include?(WRITE_WARNING)

      raise
    end

    def validate_issue(issue)
      fields = %w[id identifier title url branchName]
      unless issue.is_a?(Hash) && fields.all? { |field| issue[field].is_a?(String) && !issue[field].empty? }
        raise Error, 'Linear did not return a complete issue'
      end

      issue
    end

    def validate_comment(comment)
      fields = %w[id body url]
      unless comment.is_a?(Hash) && fields.all? { |field| comment[field].is_a?(String) && !comment[field].empty? }
        raise Error, 'Linear did not return a complete comment'
      end

      validate_issue(comment['issue'])
      comment
    end

    def request(query, variables = {}, is_write: false)
      raise Error, 'Set LINEAR_API_KEY in your environment' if @api_key.nil? || @api_key.empty?

      uri = URI(ENDPOINT)
      request = Net::HTTP::Post.new(uri)
      request['Content-Type'] = 'application/json'
      request['Authorization'] = @api_key
      request.body = JSON.generate(query: query, variables: variables)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        # Net::HTTP retries idempotent methods only; POST mutations are never retried.
        http.request(request)
      end
      raise Error, "Linear API returned HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      result = JSON.parse(response.body)
      raise Error, 'Linear returned an invalid response' unless result.is_a?(Hash)

      if result['errors']&.any?
        message = result.fetch('errors').map { |error| error.fetch('message', 'GraphQL error') }.join('; ')
        raise Error, "Linear GraphQL error: #{message.gsub(@api_key, '[REDACTED]')}"
      end
      data = result.fetch('data')
      raise Error, 'Linear returned incomplete response data' unless data.is_a?(Hash)

      data
    rescue JSON::ParserError, KeyError
      raise Error, "Linear returned an invalid response. #{WRITE_WARNING if is_write}"
    rescue Timeout::Error, IOError, SystemCallError, SocketError, OpenSSL::SSL::SSLError => error
      raise Error, "Linear request failed (#{error.class}). #{WRITE_WARNING if is_write}"
    end
  end
end
