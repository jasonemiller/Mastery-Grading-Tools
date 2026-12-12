# gradebook processing for mastery-based grading
# this file is the operational front-end
# use this file to 
# - set parameters
# - load data
# - initiate the analysis of gradebook data by grades-engine-v1.R
# - generate reports (using report_script.Rmd)

# vs on 24 May 2023
library(readr)

# Run from the directory containing this master and configuration file.
source("grades-config-v6.R")
setwd(config$working.dir)
# Compatibility aliases for the existing engine and report templates.
learningtargetorder <- unlist(config$learning.targets, use.names=FALSE)
areas <- names(config$learning.targets)
gradecutoffs <- config$grade.cutoffs
course.year <- config$year
output_dir <- config$output.dir
MG_output_dir <- output_dir

# ----------- LOAD GRADEBOOK DATA -----------
#
# FOR: the input CSV file file that contains grades
# FORMATTING:
# four columns:  
# - date (four digits), 
# - assignment ID (assID), 
# - unique name ID (lname), 
# - grade (grade)
# rows:  one row per learning outcome assessed
# NOTE (221119): include a 'nobody' student with an 'N' grade for each LTQ; this will make each LTQ 
# show up in the report summary table (as opposed to being obscured by a 'not attempted' label)

# FOR:  loading raw grade data as a data.frame (`dg` represents `d-grade`)
dg <- read.csv(config$input.file,comment.char="%", stringsAsFactors=FALSE)

## ----- added for debugging purposes 261110
nrow(dg)
names(dg)
table(dg$lname)
tail(dg, 10)
## ----------

##-----------------------------------------------------------------------------
# ----------- PROCESS DATA ----------------------------------------------------
#
source("./grades-engine-v6.R", echo=TRUE)

# Load and validate feedback once, before rendering any student report.
comments.records <- if (isTRUE(config$include.comments)) {
  read.comments(config$comments.file, studentlist)
} else {
  empty.comments()
}


##-----------------------------------------------------------------------------
##. debugging from ChatGPT 261110


# Find source records not represented in the mastery table

raw <- dg[dg$lname != "nobody" & !is.final, , drop=FALSE]

# Normalize assessment IDs exactly as the engine does
raw$outcome <- normalize.quiz.id(raw$assID)

# Find records with missing learning targets
missing_targets <- raw[
  !(raw$outcome %in% mastery$outcome),
]

# Find records whose student identifiers are missing
missing_students <- raw[
  !(raw$lname %in% colnames(mastery)),
]

cat("\nRecords excluded by learning-target filtering:\n")
print(missing_targets)

cat("\nRecords whose students are absent from mastery:\n")
print(missing_students)


##-----------------------------------------------------------------------------

##-----------------------------------------------------------------------------
# ----------- GENERATE GRADE REPORTS ------------------------------------------
#
# from:  https://www.reed.edu/data-at-reed/software/R/markdown_multiple_reports.html
# NOTE:  the following block uses a secondary Rmarkdown file, report_script.Rmd, 
#   to generate a customized report for each student

#create.gradereports(studentlist)
#create.classreport()

# --- CUSTOM REPORT SETS ---

create.gradereports(c("atia"))
#create.gradereports(c("poindexter","russell"))
#create.gradereports(c("vega","boberg","booth","vangelder","thomas","acosta","lologo"))
#create.gradereports(c("acosta","menendez","gramajo","williams","vega"))

