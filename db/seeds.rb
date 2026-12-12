# Creates the demo account, or puts it back to its sample plan (see DemoAccount).
# Idempotent and safe in every environment: no other user is touched. The first
# production boot runs this through db:prepare, which is how the demo login gets there.
# Create your own account with `bin/rails user:create EMAIL=you@example.com`.

user = DemoAccount.reset!
puts "Demo account ready: #{user.email_address} / #{User::DEMO_PASSWORD} (#{user.enrollments.count} sample enrollments)"

# Seed documents (server mode only)
if ENV["DOCUMENT_STORAGE"] == "server"
  seed_docs_dir = Rails.root.join("db/seed_documents")

  if seed_docs_dir.exist?
    document_keys = %w[syllabus handbook reports_humanities reports_social reports_natural reports_foreign_lang reports_economics]

    seed_docs_dir.glob("*.pdf").each do |pdf_path|
      key = pdf_path.basename(".pdf").to_s
      next unless key.in?(document_keys)

      user.documents.attach(
        io: File.open(pdf_path),
        filename: pdf_path.basename.to_s,
        content_type: "application/pdf",
        metadata: { key: key }
      )
      puts "Attached seed document: #{key}"
    end
  end
end
