#!/usr/bin/env ruby
# frozen_string_literal: true

require 'fileutils'
require 'minitest/autorun'
require 'tmpdir'
require_relative 'render-english-readme'

class RenderEnglishReadmeTest < Minitest::Test
  ROOT = File.expand_path('../..', __dir__)
  BLOB = "#{EnglishReadme::REPOSITORY_URL}/blob/main"
  TREE = "#{EnglishReadme::REPOSITORY_URL}/tree/main"

  def setup
    @root = Dir.mktmpdir('render-english-readme')
    FileUtils.mkdir_p(File.join(@root, 'docs', 'runbooks'))
    FileUtils.mkdir_p(File.join(@root, 'services'))
    File.write(File.join(@root, 'CONTRIBUTING.md'), "# Contributing\n")
    File.write(File.join(@root, 'LICENSE'), "license\n")
  end

  def teardown
    FileUtils.rm_rf(@root)
  end

  def render(content)
    EnglishReadme.render(content, @root)
  end

  def body(content)
    render(content).lines.drop(1).join
  end

  def test_header_comment_is_first_line
    first_line = render("# Title\n").lines.first
    assert_equal "#{EnglishReadme::HEADER}\n", first_line
    assert_match(/\A<!--.*generated from README\.md during the site build.*Edit README\.md instead.*-->\n\z/, first_line)
  end

  def test_docs_targets_lose_docs_prefix
    assert_equal "[Overview](architecture/platform-overview.md)\n", body("[Overview](docs/architecture/platform-overview.md)\n")
    assert_equal "[Gitops](gitops.md#bootstrap)\n", body("[Gitops](docs/gitops.md#bootstrap)\n")
    assert_equal "[Walkthrough](runbooks/platform-walkthrough.md)\n", body("[Walkthrough](./docs/runbooks/platform-walkthrough.md)\n")
  end

  def test_repository_files_point_to_github_blob
    assert_equal "[Contributing](#{BLOB}/CONTRIBUTING.md)\n", body("[Contributing](CONTRIBUTING.md)\n")
    assert_equal "[License](#{BLOB}/LICENSE)\n", body("[License](LICENSE)\n")
    assert_equal "[Rules](#{BLOB}/CONTRIBUTING.md#pull-requests)\n", body("[Rules](CONTRIBUTING.md#pull-requests)\n")
  end

  def test_repository_directories_point_to_github_tree
    assert_equal "[Services](#{TREE}/services)\n", body("[Services](services)\n")
    assert_equal "[Services](#{TREE}/services)\n", body("[Services](services/)\n")
    assert_equal "[Planned](#{TREE}/not-yet-created)\n", body("[Planned](not-yet-created/)\n")
  end

  def test_urls_and_anchors_stay_unchanged
    text = "[Site](https://example.com/page) [Plain](http://example.com) [Mail](mailto:owner@example.com) [Here](#current-status)\n"
    assert_equal text, body(text)
  end

  def test_images_are_rewritten_with_the_same_rules
    assert_equal "![Diagram](assets/diagram.png)\n", body("![Diagram](docs/assets/diagram.png)\n")
    assert_equal "![Logo](#{BLOB}/assets/logo.png)\n", body("![Logo](assets/logo.png)\n")
    assert_equal "![Badge](https://example.com/badge.svg)\n", body("![Badge](https://example.com/badge.svg)\n")
  end

  def test_titles_and_reference_definitions_are_preserved
    assert_equal "[Overview](gitops.md \"GitOps\")\n", body("[Overview](docs/gitops.md \"GitOps\")\n")
    assert_equal "[contributing]: #{BLOB}/CONTRIBUTING.md\n", body("[contributing]: CONTRIBUTING.md\n")
  end

  def test_fenced_code_is_not_rewritten
    text = "```markdown\n[Overview](docs/gitops.md)\n```\n"
    assert_equal text, body(text)
  end

  def test_targets_outside_the_repository_fail
    assert_raises(EnglishReadme::Error) { body("[Outside](../other/README.md)\n") }
  end

  def test_cli_accepts_source_and_output
    source = File.join(@root, 'README.md')
    output = File.join(@root, 'docs', 'README.en.md')
    File.write(source, "# Title\n\n[Contributing](CONTRIBUTING.md) and [Overview](docs/gitops.md)\n")
    assert_output(/\[ok\] rendered README\.md into README\.en\.md/) do
      EnglishReadme.run(['--source', source, '--output', output])
    end
    rendered = File.read(output)
    assert rendered.start_with?("#{EnglishReadme::HEADER}\n# Title\n")
    assert_includes rendered, "[Contributing](#{BLOB}/CONTRIBUTING.md)"
    assert_includes rendered, '[Overview](gitops.md)'
  end

  def test_real_readme_has_no_links_leaving_the_site
    rendered = EnglishReadme.render(File.read(File.join(ROOT, 'README.md'), encoding: 'UTF-8'), ROOT)
    targets = rendered.scan(/!?\[(?:[^\[\]]|\[[^\]]*\])*\]\(\s*([^)\s]+)/).flatten
    refute_empty targets
    offending = targets.select { |target| target.start_with?('docs/', '../') }
    assert_empty offending, "rendered README still links outside the site: #{offending.join(', ')}"
    targets.reject { |target| target.start_with?('#') || target.match?(EnglishReadme::SCHEME) }.each do |target|
      path = target.split('#', 2).first
      assert File.file?(File.join(ROOT, 'docs', path)), "rendered README link does not resolve inside docs/: #{target}"
    end
  end
end
