# Gradebook v6: Personal comments

Install the three R files beside grades.csv, and report_script-v6.Rmd in `report scripting/`. Put the empty comments.md beside grades.csv. Keep the v5.2 files as backups. Run from the gradebook directory using `source("grades-master-v6.R", echo=TRUE)`. The existing single-student report command is retained.

## Writing feedback

Append records to comments.md using this exact header format:

```markdown
<!-- student: example_student; date: 2026-12-10 -->

Your work was excellent.

- First observation.
- Second observation.
```

Replace example_student with an exact identifier from studentlist. The separate comments-example.md is illustrative and is not read by default. Use UTF-8, ISO dates, blank lines between paragraphs, Markdown lists and quotes, or supported LaTeX math and environments. Ordinary single line breaks may be folded by Markdown; use two trailing spaces for a hard break. Do not use record headers inside comment bodies. Use only trusted instructor-authored markup; do not include executable code, LaTeX file inclusion commands or external resources. Inline R in feedback is not evaluated by this chunk.

## Configuration and behavior

The new comments settings are in grades-config-v6.R. Disable include.comments to skip reading and rendering comments. An empty file is valid; a missing enabled file, malformed header, invalid date, empty body or unknown student stops processing before report generation. Comments are selected by exact identifier and sorted oldest first, with same-day entries in file order. With the default plot settings, comments start on the third page if the preceding content fits two pages; otherwise they start on the next available page. No comments means no additional page. Comments do not affect grades. Keep comments.md and reports confidential; do not distribute the combined input file.

## Checking

After running the master, inspect `student.comments(studentlist[1])` locally. Test with two distinct students, out-of-order dates, and a student with no comments. Check the PDFs for correct ownership, ordering and formatting before distributing. The existing report and grading code are retained. R and PDF rendering were not executed in the creation environment.
