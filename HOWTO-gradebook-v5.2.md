# HOWTO: Mastery-based gradebook (v5.2)

## 1. Purpose and file organization

This R application reads assessment records, determines the best quiz mark for each learning target, adds area-level final examination credits, and produces individualized PDF reports and cumulative progress plots.

``` text
gradesM151F26/
  grades.csv
  grades-config-v5.2.R
  grades-master-v5.2.R
  grades-engine-v5.2.R
  report scripting/
    report_script-v5.2.Rmd
  reports-1210v2/              # configured output directory
```

  ------------------------------------------------------------------------------------------------------------------------------------------
  File                                Responsibility
  ----------------------------------- ------------------------------------------------------------------------------------------------------
  `grades.csv`                        Raw assessment records; update throughout the semester.

  `grades-config-v5.2.R`              Course settings, learning targets, cutoffs, report switches and plot appearance. Edit each semester.

  `grades-master-v5.2.R`              Loads configuration and data, sources the engine, prints diagnostics and requests reports.

  `grades-engine-v5.2.R`              Computes mastery, area totals and cumulative histories; defines report and plot functions.

  `report_script-v5.2.Rmd`            Formats one student's PDF using an explicit student parameter and the calculated data.
  ------------------------------------------------------------------------------------------------------------------------------------------

Execution: master loads config -\> reads CSV into `dg` -\> sources engine -\> calls `create.gradereports()` -\> renders the R Markdown template once per selected student. Each render uses a fresh evaluation environment with access to the engine's objects.

## 2. Installation and first run

Install R (R 4.1 or newer for the native pipe), Pandoc (normally bundled with RStudio), and a LaTeX distribution such as MacTeX or TinyTeX. The scripts load the following R packages:

``` r
install.packages(c("readr", "tidyr", "tidyverse", "dplyr",
  "ggplot2", "ggthemes", "reshape2", "xtable", "DT",
  "stringr", "knitr", "markdown", "rmarkdown", "anytime"))
```

Use a current ggplot2 release (the plots use `linewidth`). If using TinyTeX, install it with `install.packages("tinytex")` and `tinytex::install_tinytex()`. The template declares a Tufte output format, but the engine explicitly renders with `pdf_document`; the `tufte` package may be needed if rendering with the template's declared format separately.

1.  Put the files in the locations shown above.
2.  Edit `working.dir`, `output.dir`, and other course settings in the configuration file.
3.  Start a fresh R session in the directory containing the master and configuration files (`setwd()` if necessary).
4.  Run `source("grades-master-v5.2.R", echo=TRUE)`.

The supplied master currently requests only `create.gradereports(c("atia"))`. Replace this with a valid student identifier for a test, or comment it out to process data without rendering. To generate all reports, enable `create.gradereports(studentlist)` and disable the single-student call.

Reports are saved as `grade-report-<student><YYYY-MM-DD>.pdf` in the configured output directory. Re-running on the same day can overwrite a report with the same name.

## 3. Configure a course

Edit `grades-config-v5.2.R`. The master derives the legacy variables `learningtargetorder`, `areas`, `gradecutoffs`, `course.year`, `output_dir`, and `MG_output_dir` from `config`.

  --------------------------------------------------------------------------------------------------------------------------------------------------
  Setting                                                    Meaning
  ---------------------------------------------------------- ---------------------------------------------------------------------------------------
  `course.number`, `course.title`, `semester`, `year`        Course metadata; title appears in report and year determines assessment dates.

  `instructor`, `instructor.email`                           Report author and confidentiality notice.

  `working.dir`, `input.file`, `output.dir`, `report.file`   File locations. Relative input and template paths resolve from the working directory.

  `learning.targets`                                         Named list of areas and their target IDs; list order determines quiz table order.

  `grade.cutoffs`                                            Minimum total mastery credits for each letter grade.

  `final.enabled`, `final.suffix`, `final.areas`             Whether area-level final credits are allowed and how their IDs are recognized.

  `final.summary.areas`                                      Areas listed in the final-credit paragraph.
  --------------------------------------------------------------------------------------------------------------------------------------------------

Current course: MATH 151, Calculus II, Fall 2026. Targets: R1-R3; I1-I6; N1-N3; A1-A5 and A8; S1-S4; P1-P2 (24 total). Cutoffs: A=23, B=18, C=11, D=5, F=0.

The box chart still has course-specific area requirements embedded in the R Markdown template. It groups S and P together as Series. Changing the configuration alone does not change those checkbox thresholds or chart columns. The reported letter grade is the total-credit requirement only, not a determination that all area requirements have been met.

## 4. Maintain grades.csv

Required columns: `date` (or `datetaken`), `assID`, `lname`, `grade`. Additional columns are permitted. Use MMDD dates, consistent unique student identifiers and uppercase marks. The reader treats `%` as a comment character.

``` csv
date,assID,lname,grade
0801,A1,nobody,N
0915,A1a,example,S
0922,A2a,example,P
1005,A2b,example,E
1210,Afinal,example,S
```

The example is illustrative, not a complete course file. Existing dummy `nobody` records may be retained; they do not generate student reports or plotted curves. The engine also restores configured target names when no quiz has been attempted.

Quiz IDs use the existing suffix convention (`a` through `e`, `a1`, `b1`); the engine strips these to obtain the learning target. Use exact configured target IDs and avoid unrelated lowercase letters in IDs. Best-mark precedence is E, S, P, N. Both E and S count as mastery; repeat successes on one quiz target count only once in mastery totals.

Final records use an area name plus the configured suffix, e.g. `Afinal`, `Ifinal`, `Sfinal`. Each S or E row adds one credit, even if the student already mastered all quiz targets in that area. Duplicate successful final rows are additive, so check for accidental duplicates. P and N add no final credit. Final credits do not change the quiz table or quiz-attempt counts. Disabling final credits while recognized final records exist stops processing.

## 5. Inspect the calculated objects

After sourcing the master (or loading config, aliases, CSV and engine in that order), the following objects are available in the R session:

  ------------------------------------------------------------------------------------------------------------------------------------------------------------------
  Object                                                           Contents
  ---------------------------------------------------------------- -------------------------------------------------------------------------------------------------
  `dg`                                                             Imported records; engine adds or converts `date` to an R Date.

  `progress_report`                                                Non-final records with normalized quiz IDs.

  `final.records`                                                  Recognized final records with area column.

  `mastery`                                                        Best quiz grade per target and student; missing grades shown as Not attempted.

  `counts`                                                         Counts of best E, S, P, N quiz marks by student.

  `quiz.marks`, `final.marks`, `marks`                             Area-level quiz mastery, final credits, and their sum.

  `studentlist`                                                    Report identifiers, excluding nobody.

  `dprogressS/E/P/N`                                               Daily counts of individual non-final marks (four separate frames).

  `dcumprogressS/E/P/N`                                            Cumulative versions of those four frames.

  `dcumMastery`                                                    First successful configured quiz target plus each successful final record, accumulated by date.

  `dcumMastery.melt`, `dcumprogressP.melt`, `dcumprogressS.melt`   Long-format plotting data, excluding nobody.
  ------------------------------------------------------------------------------------------------------------------------------------------------------------------

Use `outcome` rather than historical row names to select learning areas; the legacy row names of `marks` do not consistently match the area labels.

``` r
id <- studentlist[1]
mastery[, c("outcome", id)]
quiz.marks[, c("outcome", id)]
final.marks[, c("outcome", id)]
marks[, c("outcome", id)]
sum(marks[[id]])
```

## 6. Generate reports and plots

``` r
create.gradereports(studentlist)           # entire class
create.gradereports("example")            # one valid identifier
create.gradereports(c("example", "other")) # selected students
```

The report includes a box chart, optional final-credit and E-mark paragraphs, quiz-attempt and mastery totals, and the best quiz results table. The E paragraph counts individual E records in `progress_report` (not just distinct mastered targets). The quiz-attempt total counts only configured targets. The optional plots follow page breaks.

Set these switches in the configuration (TRUE or FALSE): `include.final.summary`, `include.E.summary`, `include.progress.plot`, `include.attempts.plot`. Defaults are TRUE, TRUE, TRUE, FALSE. The final-credit paragraph additionally requires `final.enabled`.

``` r
progress.plot(id) # distinct quiz mastery + final credits, versus peers
attempts.plot(id) # cumulative P marks, versus peers
single.plot(id)   # own mastery and P history together
progress.plot(id, output_dir="./plots")
```

These functions save PNGs and return their paths. The report uses temporary PNG files. Step curves show cumulative counts on a shared daily calendar from one day before the earliest dated record through the latest dated record. `attempts.plot()` counts P marks, not all attempts; legacy mark histories include non-final records even outside the configured target list.

Plot settings: `plot.width` and `plot.height` (inches), `plot.dpi`, `plot.student.color`, `plot.attempt.color`, `plot.classmates.color`, `plot.grade.label.side` (left/right), `plot.date.breaks`, and `plot.date.labels`. The current caption says Grey for classmates even if their color is changed.

## 7. Troubleshooting and verification

-   Missing results: inspect `missing_targets`, `missing_students`, `table(dg$lname)` and `studentlist`. Correct typos in student IDs; check target IDs and the configured list. Final records are intentionally excluded from the missing-quiz diagnostic.
-   Empty column name in pivot: check `which(is.na(dg$lname) | trimws(dg$lname)=="")`. The engine rejects empty IDs and reserved IDs `date`, `assID`, `outcome`.
-   Missing student in report: use the exact ID in `studentlist`; the template uses `params$student` and exact matching. Do not add inline R expressions referring to `student` in YAML comments.
-   Missing dates: check `which(is.na(dg$date))` after processing. Invalid dates are warned about and excluded from plots, but can still contribute to mastery totals.
-   Deprecated dplyr functions: ensure the master sources v5.2; this engine uses `summarise()` with `across()` instead of `summarise_each()`.
-   PDF errors: verify Pandoc and LaTeX installation, template path and output permissions; run one report before a batch. Use `rlang::last_trace()` after a tidyverse error.

Consistency checks (after processing):

``` r
for (id in studentlist) {
  stopifnot(all(marks[[id]] == quiz.marks[[id]] + final.marks[[id]]))
  if (nrow(dcumMastery) && tail(dcumMastery[[id]], 1) != sum(marks[[id]]))
    message("Cumulative mastery differs for ", id)
}
```

A cumulative discrepancy can result from invalid dates or final areas that are not configured learning areas. Keep final areas within the named learning-target list. Check reports against known records before distributing them; they contain confidential student information.

## 8. Starting a new semester

Copy the four scripts and create a new CSV. Update the course metadata, year, paths, target list, cutoffs and final/report options in config. Check the box chart requirements in the R Markdown template and update them if the grading policy changes. Select the desired report call in the master. Run a single report and verify totals before generating the full class. Keep prior versions and data securely archived.

## 9. Current limitations and scope

This guide documents the actual v5.2 source files, not a new revision. Stages 1-3 of the configuration reorganization are implemented; configurable box-chart requirements, a single results object and removal of global dependencies remain future work. The optional class-summary function requires `report scripting/report_script-summary.Rmd`, which is not part of this four-script set. No scripts were modified for this guide. Source inspection was performed, but R execution and PDF rendering were not tested in this environment.
