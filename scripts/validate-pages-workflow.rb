#!/usr/bin/env ruby
# frozen_string_literal: true

# Validates the documentation site Pages workflow. Accepts an optional path
# argument so the checks can be exercised against a modified copy.

require 'yaml'

DEFAULT_PATH = '.github/workflows/pages.yml'
DEPLOY_JOB = 'deploy'
DEPLOY_PERMISSIONS = { 'pages' => 'write', 'id-token' => 'write' }.freeze
DEPLOY_CONDITION = "(github.event_name == 'push' || github.event_name == 'workflow_dispatch') && github.ref == 'refs/heads/main'"
LOCK_PATH = 'tools/site/requirements.lock'
RENDER_ENGLISH_README = 'ruby scripts/site/render-english-readme.rb'

def fail_with(message)
  warn "[error] #{message}"
  exit 1
end

def normalize_expression(value)
  value.to_s.strip.sub(/\A\$\{\{\s*/, '').sub(/\s*\}\}\z/, '').gsub(/\s+/, ' ')
end

def write_grants(permissions)
  case permissions
  when Hash then permissions.select { |_scope, access| access.to_s == 'write' }.keys
  when String then permissions == 'write-all' ? ['write-all'] : []
  else []
  end
end

path = ARGV.fetch(0, DEFAULT_PATH)
fail_with("#{path} is missing") unless File.file?(path)

content = File.read(path)
workflow = YAML.safe_load(content)
fail_with("#{path} is not a workflow mapping") unless workflow.is_a?(Hash)

# Every action must be pinned to a full commit SHA with a release comment.
content.each_line.with_index(1) do |line, number|
  next unless line.match?(/^\s*(-\s+)?uses:/)

  action = line[/uses:\s+([^\s#]+)/, 1]
  next if action.nil? || action.start_with?('./')

  ref = action.split('@', 2)[1]
  fail_with("#{path}:#{number} uses an action not pinned to a 40-character commit SHA: #{action}") unless ref&.match?(/\A[0-9a-f]{40}\z/)
  fail_with("#{path}:#{number} pinned action is missing a '# vX.Y.Z' release comment: #{action}") unless line.match?(/#\s+v\d+\.\d+\.\d+\s*$/)
end

fail_with("#{path} must not reference secrets") if content.include?('secrets.')
fail_with("#{path} must not use pull_request_target") if content.include?('pull_request_target')

# Psych follows YAML 1.1 and may load the `on` key as boolean true.
triggers = workflow.key?('on') ? workflow['on'] : workflow[true]
trigger_names = triggers.is_a?(Hash) ? triggers.keys : Array(triggers)
%w[pull_request push workflow_dispatch].each do |trigger|
  fail_with("#{path} must define the #{trigger} trigger") unless trigger_names.include?(trigger)
end

fail_with("#{path} top-level permissions must be exactly contents: read") unless workflow['permissions'] == { 'contents' => 'read' }

# Workflow-level concurrency would let pull request builds replace a pending
# deploy from main; only the deploy job is serialized.
fail_with("#{path} must not define workflow-level concurrency; serialize the deploy job only") if workflow.key?('concurrency')

jobs = workflow['jobs']
fail_with("#{path} must define jobs") unless jobs.is_a?(Hash) && !jobs.empty?
fail_with("#{path} must define the #{DEPLOY_JOB} job") unless jobs.key?(DEPLOY_JOB)

jobs.each do |id, job|
  fail_with("#{path} job #{id} must set timeout-minutes") unless job.is_a?(Hash) && job['timeout-minutes'].is_a?(Integer)
  next if id == DEPLOY_JOB

  granted = write_grants(job['permissions'])
  fail_with("#{path} job #{id} grants write permission outside the deploy job: #{granted.join(', ')}") unless granted.empty?
end

deploy = jobs[DEPLOY_JOB]
fail_with("#{path} deploy job permissions must be exactly pages: write and id-token: write") unless deploy['permissions'] == DEPLOY_PERMISSIONS
fail_with("#{path} deploy job must run only for push or workflow_dispatch on refs/heads/main") unless normalize_expression(deploy['if']) == DEPLOY_CONDITION
fail_with("#{path} deploy job must need a build job") if Array(deploy['needs']).empty?

deploy_concurrency = deploy['concurrency']
deploy_group = deploy_concurrency.is_a?(Hash) ? deploy_concurrency['group'] : deploy_concurrency
fail_with("#{path} deploy job must define a concurrency group") if deploy_group.to_s.strip.empty?
unless deploy_concurrency.is_a?(Hash) && deploy_concurrency['cancel-in-progress'] == false
  fail_with("#{path} deploy job concurrency must set cancel-in-progress: false")
end

environment = deploy['environment']
fail_with("#{path} deploy job must use the github-pages environment") unless environment.is_a?(Hash) && environment['name'] == 'github-pages'
fail_with("#{path} deploy job environment url must come from the deploy step") unless environment['url'].to_s.include?('steps.deployment.outputs.page_url')

deploy_steps = Array(deploy['steps'])
fail_with("#{path} deploy job must use actions/deploy-pages") unless deploy_steps.any? { |step| step['uses'].to_s.start_with?('actions/deploy-pages@') }

build_steps = jobs.reject { |id, _job| id == DEPLOY_JOB }.values.flat_map { |job| Array(job['steps']) }

checkout_steps = jobs.values.flat_map { |job| Array(job['steps']) }.select { |step| step['uses'].to_s.start_with?('actions/checkout@') }
fail_with("#{path} must check out the repository with actions/checkout") if checkout_steps.empty?
checkout_steps.each do |step|
  with = step['with'].is_a?(Hash) ? step['with'] : {}
  fail_with("#{path} checkout step must set persist-credentials: false") unless with['persist-credentials'] == false
end
run_commands = build_steps.filter_map { |step| step['run'] }.flat_map { |run| run.lines.map(&:strip) }

builds = run_commands.select { |command| command.match?(/\bzensical\s+build\b/) }
fail_with("#{path} must build the site with zensical build") if builds.empty?
builds.each do |command|
  fail_with("#{path} site build must use strict mode: #{command}") unless command.match?(/(\s--strict|\s-s)(\s|\z)/)
end

installs = run_commands.select { |command| command.match?(/\bpip3?\s+install\b/) }
fail_with("#{path} must install locked site dependencies") if installs.empty?
installs.each do |command|
  fail_with("#{path} dependency install must use --require-hashes: #{command}") unless command.include?('--require-hashes')
  fail_with("#{path} dependency install must use #{LOCK_PATH}: #{command}") unless command.match?(/-r\s+#{Regexp.escape(LOCK_PATH)}(\s|\z)/)
end

render_index = build_steps.index { |step| step['run'].to_s.lines.map(&:strip).include?(RENDER_ENGLISH_README) }
build_index = build_steps.index { |step| step['run'].to_s.match?(/\bzensical\s+build\b/) }
fail_with("#{path} build job must render the English README page with #{RENDER_ENGLISH_README}") if render_index.nil?
fail_with("#{path} English README page must be rendered before the strict site build") if build_index && render_index > build_index

fail_with("#{path} build job must upload the site with actions/upload-pages-artifact") unless build_steps.any? { |step| step['uses'].to_s.start_with?('actions/upload-pages-artifact@') }

puts "[ok] Pages workflow validation passed for #{path}"
