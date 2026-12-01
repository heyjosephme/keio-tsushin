require "test_helper"

class CourseGuideTest < ActiveSupport::TestCase
  test "splits a confirmed file into its sections, in order" do
    guide = CourseGuide.find("phil101")

    assert_equal [ "Report question", "Learning guide", "Notes" ], guide.sections.map(&:title)
    assert_includes guide.sections.first.body, "Discuss **one** problem"
    assert_not_includes guide.sections.first.body, "Learning guide"
  end

  test "reads the PDF and page from the end of a heading" do
    report, learning, notes = CourseGuide.find("phil101").sections

    assert_equal [ "reports_humanities", 12 ], [ report.document, report.page ]
    assert_equal [ "handbook", 30 ], [ learning.document, learning.page ]
    assert report.linked?
    assert_equal [ nil, 7 ], [ notes.document, notes.page ]
    assert_not notes.linked?
  end

  test "a draft file is not a guide" do
    assert_nil CourseGuide.find("logic101")
  end

  test "a course without a file, or a key that is not a plain word, has no guide" do
    assert_nil CourseGuide.find("eng101")
    assert_nil CourseGuide.find("../courses/phil101")
    assert_nil CourseGuide.find(nil)
  end

  test "every report PDF key can be linked from a section" do
    assert_empty Course::REPORT_PDF_KEYS.values - CourseGuide::DOCUMENT_KEYS
  end
end
