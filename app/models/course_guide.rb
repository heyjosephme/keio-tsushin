# frozen_string_literal: true

# CourseGuide is the study notes for one course: the report question, the passage
# from the official learning guide and whatever else is worth having on the course
# page. It is read from <knowledge_dir>/courses/<course_key>.md, a markdown file
# distilled from Keio's PDFs with the /distill-knowledge skill. Those files are
# git-ignored (the text is Keio's), so a course without one simply has no guide.
#
#   ---
#   course: phil101
#   status: confirmed          # anything else (e.g. draft) keeps the file off the site
#   ---
#
#   ## レポート課題 [reports_humanities p.12]
#
#   Markdown body…
#
# Every `## ` heading starts a section, shown in file order. A heading may end with
# `[<document key> p.<page>]`, which links the section to that page of the PDF in
# the /documents viewer; `[p.<page>]` alone is dropped from the title without a link.
# Text before the first `## ` heading is ignored.
#
# Files are read on every request, so edits show up without a restart.
class CourseGuide
  # The PDFs a section can link to (the keys of the /documents page)
  DOCUMENT_KEYS = ([ "syllabus", "handbook" ] + Course::REPORT_PDF_KEYS.values).freeze

  FRONT_MATTER = /\A---\s*\n(.*?)\n---\s*\n(.*)\z/m
  SOURCE = /\s*\[(?:(\w+)\s+)?p\.(\d+)(?:-\d+)?\]\s*\z/

  Section = Data.define(:title, :body, :document, :page) do
    # Whether the section points at a page of a PDF the viewer knows
    def linked?
      DOCUMENT_KEYS.include?(document)
    end
  end

  attr_reader :key, :sections

  class << self
    def root
      Pathname(Rails.configuration.x.knowledge_dir).join("courses")
    end

    # The confirmed guide for a course key, or nil
    def find(key)
      return unless key.to_s.match?(/\A\w+\z/)

      path = root.join("#{key}.md")
      return unless path.file?

      front_matter, body = parse(path.read)
      new(key: key.to_s, body: body) if front_matter["status"] == "confirmed"
    rescue Psych::Exception, SystemCallError => e
      Rails.logger.warn("CourseGuide: could not read #{path}: #{e.message}")
      nil
    end

    private

    def parse(text)
      match = text.match(FRONT_MATTER)
      return [ {}, text ] unless match

      front_matter = YAML.safe_load(match[1], permitted_classes: [ Date ])
      [ front_matter.is_a?(Hash) ? front_matter : {}, match[2] ]
    end
  end

  def initialize(key:, body:)
    @key = key
    @sections = split(body)
  end

  private

  def split(body)
    body.split(/^## +/).drop(1).filter_map do |chunk|
      heading, text = chunk.split("\n", 2)
      source = heading.match(SOURCE)
      title = heading.sub(SOURCE, "").strip
      next if title.empty?

      Section.new(title: title, body: text.to_s.strip, document: source&.[](1), page: source&.[](2)&.to_i)
    end
  end
end
