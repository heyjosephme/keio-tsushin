require "test_helper"

class DocumentsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as(users(:one)) }

  test "browser mode (the default) accepts no uploads" do
    with_document_storage(nil) do
      assert_no_difference -> { ActiveStorage::Blob.count } do
        post document_file_path("syllabus"), params: { file: pdf_upload }
      end
      assert_response :not_found

      get check_document_path("syllabus")
      assert_response :not_found
    end
  end

  test "server mode stores the PDF on the signed-in user only" do
    with_document_storage("server") do
      post document_file_path("syllabus"), params: { file: pdf_upload }
      assert_response :created
      assert_equal 1, users(:one).documents.count

      get check_document_path("syllabus")
      assert_equal({ "exists" => true }, response.parsed_body)

      sign_in_as(users(:two))
      get check_document_path("syllabus")
      assert_equal({ "exists" => false }, response.parsed_body)
    end
  end

  private

  def pdf_upload
    Rack::Test::UploadedFile.new(StringIO.new("%PDF-1.4\n%%EOF\n"), "application/pdf", original_filename: "syllabus.pdf")
  end

  def with_document_storage(mode)
    previous = ENV["DOCUMENT_STORAGE"]
    ENV["DOCUMENT_STORAGE"] = mode
    yield
  ensure
    ENV["DOCUMENT_STORAGE"] = previous
  end
end
