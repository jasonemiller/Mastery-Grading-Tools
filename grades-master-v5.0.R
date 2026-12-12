# gradebook processing for mastery-based grading
# this file is the operational front-end
# use this file to 
# - set parameters
# - load data
# - initiate the analysis of gradebook data by grades-engine-v1.R
# - generate reports (using report_script.Rmd)

# vs on 24 May 2023
library(readr)

##----------- PARAMETERS --------------------------------------------

# ----------- SET WORKING DIRECTORY -----------
#
# FOR:  setting working directory for script; should contain these scripts
setwd("/Users/jason.miller/Library/CloudStorage/OneDrive-CSUCI/WORK/TEACH - Present/Fall 2026/MATH 151F26/grades/gradesM151F26")

# ----------- SET OUTPUT DIRECTORY FOR REPORTS -----------
#
# FOR:  create.gradereports function; PATH to directory into which reports should be written
output_dir = "/Users/jason.miller/Library/CloudStorage/OneDrive-CSUCI/WORK/TEACH - Present/Fall 2026/MATH 151F26/grades/gradesM151F26/reports-1210v2/"
MG_output_dir = output_dir

# ----------- SET LEARNING TARGET ORDER -----------
#
# FOR:  establishing order of LTs in the course
# We want the learning targets listed in order of the syllabus; this vector establishes that order
# NOTE:  this vector must be updated with new learning target IDs
learningtargetorder<-c("R1","R2","R3",
                       "I1","I2","I3","I4","I5","I6",
                       "N1","N2","N3",
                       "A1","A2","A3","A4","A5","A8",
                       "S1","S2","S3","S4",
                       "P1","P2")

# -------- establish grade cutoffs ----------

# Grade cut-offs for the course.  Used in the 'engine' script for plotting and assigning grades.

gradecutoffs<-c("A"=23,"B"=18,"C"=11,"D"=5,"F"=0) # 250918
#  gradecutoffs["A"]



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
dg <- read.csv("grades.csv",comment="%")

## ----- added for debugging purposes 261110
nrow(dg)
names(dg)
table(dg$lname)
tail(dg, 10)
## ----------

##-----------------------------------------------------------------------------
# ----------- PROCESS DATA ----------------------------------------------------
#
source("./grades-engine-v4.5.R", echo=TRUE)


##-----------------------------------------------------------------------------
##. debugging from ChatGPT 261110


# Find source records not represented in the mastery table

raw <- dg[dg$lname != "nobody", ]

# Normalize assessment IDs exactly as the engine does
raw$outcome <- raw$assID
raw$outcome <- gsub("a1", "", raw$outcome)
raw$outcome <- gsub("b1", "", raw$outcome)
raw$outcome <- gsub("[abcde]", "", raw$outcome)
raw$outcome <- gsub("final", "", raw$outcome)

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

