#!/usr/bin/env ruby
# frozen_string_literal: true

# Renders README.md into docs/README.en.md for the documentation site.
#
# Link and image targets are rewritten so they work from inside docs/:
# - targets under docs/ lose the docs/ prefix;
# - other repository-relative targets point to the file (blob) or directory
#   (tree) on GitHub;
# - URLs with a scheme (http, https, mailto) and # anchors stay unchanged.
#
# Usage: ruby scripts/site/render-english-readme.rb [--source PATH] [--output PATH]

require 'optparse'
require 'pathname'

module EnglishReadme
  REPOSITORY_URL = 'https://github.com/Franklindot04/k8s-internal-developer-platform'
  BRANCH = 'main'
  HEADER = '<!-- This page is generated from README.md during the site build. Edit README.md instead of this file. -->'
  SCHEME = /\A[a-z][a-z0-9+.-]*:/i
  INLINE_LINK = /(!?\[(?:[^\[\]]|\[[^\]]*\])*\]\()(\s*)([^)\s]+)((?:\s+"[^"]*")?\s*\))/
  REFERENCE_DEFINITION = /\A(\s{0,3}\[[^\]]+\]:\s*)(\S+)(.*)\z/m
  FENCE = /\A\s{0,3}(```|~~~)/

  class Error < StandardError; end

  module_function

  def rewrite_target(target, repository_root)
    return target if target.empty? || target.start_with?('#') || target.match?(SCHEME)

    path, anchor = target.split('#', 2)
    suffix = anchor.nil? ? '' : "##{anchor}"
    relative = Pathname.new(path.sub(%r{\A/+}, '')).cleanpath.to_s
    if relative == '..' || relative.start_with?('../')
      raise Error, "link target escapes the repository: #{target}"
    end

    return "#{relative.delete_prefix('docs/')}#{suffix}" if relative.start_with?('docs/')

    kind = path.end_with?('/') || File.directory?(File.join(repository_root, relative)) ? 'tree' : 'blob'
    "#{REPOSITORY_URL}/#{kind}/#{BRANCH}/#{relative}#{suffix}"
  end

  def render(content, repository_root)
    in_fence = false
    body = content.each_line.map do |line|
      if line.match?(FENCE)
        in_fence = !in_fence
        next line
      end
      next line if in_fence

      rewrite_line(line, repository_root)
    end
    "#{HEADER}\n#{body.join}"
  end

  def rewrite_line(line, repository_root)
    definition = line.match(REFERENCE_DEFINITION)
    if definition
      return "#{definition[1]}#{rewrite_target(definition[2], repository_root)}#{definition[3]}"
    end

    line.gsub(INLINE_LINK) do
      match = Regexp.last_match
      "#{match[1]}#{match[2]}#{rewrite_target(match[3], repository_root)}#{match[4]}"
    end
  end

  def run(argv)
    repository_root = File.expand_path('../..', __dir__)
    source = File.join(repository_root, 'README.md')
    output = File.join(repository_root, 'docs', 'README.en.md')

    OptionParser.new do |parser|
      parser.banner = 'Usage: render-english-readme.rb [--source PATH] [--output PATH]'
      parser.on('--source PATH', 'Markdown source to render') { |value| source = value }
      parser.on('--output PATH', 'Rendered Markdown destination') { |value| output = value }
    end.parse!(argv)

    content = File.read(source, encoding: 'UTF-8')
    File.write(output, render(content, File.dirname(File.expand_path(source))))
    puts "[ok] rendered #{File.basename(source)} into #{File.basename(output)}"
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    EnglishReadme.run(ARGV)
  rescue EnglishReadme::Error, OptionParser::ParseError, SystemCallError => e
    warn "[error] #{e.message}"
    exit 1
  end
end
