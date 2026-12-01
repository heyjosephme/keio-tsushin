# knowledge/

Markdown distilled from Keio's correspondence-program PDFs with the `/distill-knowledge`
skill, one topic per file, each reviewed and marked `status: confirmed` by a person.

Everything in this directory except this file is ignored by git: the repository is
public and the source material belongs to Keio.

`courses/<course_key>.md` holds the notes for one course (report question, learning-guide
passage, …). The app shows each `## ` section of a confirmed file on that course's pages;
see `app/models/course_guide.rb` for the format. The app reads this directory, or the one
named by `KNOWLEDGE_DIR`.
