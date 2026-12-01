# frozen_string_literal: true

# Everything there is to study a course from, shown on both course pages
# (Views::Catalog::Show and Views::Enrollments::Show):
#
#   render Components::CourseMaterials.new(course:, guide:)
#
# First a card of links: the course's page on Keio's syllabus site and its pages in
# the student's own PDFs (all from `references` in config/courses.yml). Then one card
# per section of the course's CourseGuide (report question, learning guide, …), when
# a confirmed guide file exists. Renders nothing for a course with neither.
class Components::CourseMaterials < Components::Base
  include Phlex::Rails::Helpers::LinkTo

  # Guide files are local and reviewed, but they are still rendered through a safe
  # list: markdown formatting and tables, no scripts, styles or images.
  ALLOWED_TAGS = %w[
    p br hr strong em b i del code pre blockquote ul ol li dl dt dd
    h3 h4 h5 h6 a table thead tbody tr th td sup sub
  ].freeze
  ALLOWED_ATTRIBUTES = %w[href].freeze

  LINK_CLASS = "flex items-center gap-3 p-3 bg-gray-50 rounded-lg hover:bg-gray-100 transition"

  def initialize(course:, guide: nil)
    @course = course
    @guide = guide
  end

  def view_template
    return unless @course

    render_references if @course.has_references?
    @guide&.sections&.each { |guide_section| render_section(guide_section) }
  end

  private

  def render_references
    div(class: "bg-white rounded-lg shadow p-6 mb-6") do
      h2(class: "text-lg font-semibold text-gray-900 mb-4") { t("shared.references.title") }

      div(class: "space-y-3") do
        if @course.syllabus_url
          reference_link(
            @course.syllabus_url, :external,
            t("shared.references.online_syllabus"), t("shared.references.online_syllabus_hint"),
            target: "_blank", rel: "noopener noreferrer"
          )
        end

        if @course.syllabus_page
          reference_link(
            documents_path(pdf: "syllabus", page: @course.syllabus_page), :book,
            t("shared.references.syllabus"), t("shared.page", page: @course.syllabus_page)
          )
        end

        if @course.report_page && @course.report_pdf
          reference_link(
            documents_path(pdf: @course.report_pdf, page: @course.report_page), :report,
            t("shared.references.report_guide"), t("shared.page", page: @course.report_page)
          )
        end
      end
    end
  end

  def reference_link(url, icon, title, detail, **attributes)
    link_to(url, class: LINK_CLASS, **attributes) do
      render Components::Icon.new(icon, class: "size-5 shrink-0 text-primary-600")
      div do
        p(class: "text-sm font-medium text-gray-900") { title }
        p(class: "text-xs text-gray-500") { detail }
      end
    end
  end

  def render_section(guide_section)
    section(class: "bg-white rounded-lg shadow p-6 mb-6") do
      div(class: "flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 mb-4") do
        h2(class: "text-lg font-semibold text-gray-900") { guide_section.title }
        render_source(guide_section)
      end

      div(class: "guide-prose") { raw safe(to_html(guide_section.body)) }
    end
  end

  def render_source(section)
    return unless section.page

    if section.linked?
      link_to(
        documents_path(pdf: section.document, page: section.page),
        class: "inline-flex items-center gap-1 text-sm text-primary-700 hover:text-primary-900"
      ) do
        render Components::Icon.new(:book, class: "size-4 shrink-0")
        plain t(".open_pdf", page: section.page)
      end
    else
      span(class: "text-sm text-gray-500") { t("shared.page", page: section.page) }
    end
  end

  def to_html(markdown)
    html = Kramdown::Document.new(markdown, auto_ids: false).to_html
    Rails::HTML::Sanitizer.best_supported_vendor.safe_list_sanitizer.new
      .sanitize(html, tags: ALLOWED_TAGS, attributes: ALLOWED_ATTRIBUTES)
  end
end
