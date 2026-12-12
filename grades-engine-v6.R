# gradebook analysis of data for mastery-based grading
# this file is the data processing back-end
# a user should not have to interact with this file at all
# this file is called by grades-master.R which passes parameter values

# v3: revisions on 24 May 2023
# ---------------------------------
# Required libraries

library(readr)
library(tidyr)
library(tidyverse)
library(dplyr)
library(ggplot2)
library(ggthemes)
library(reshape2)
library(xtable)

#library(leaflet)
library(DT)
library(stringr)
library(knitr)
library(markdown)
library(rmarkdown)

library(anytime)

# ---------------------------------
# FUNCTIONS

# because a student can take an assessment for a single learning target multiple times, they may have 
# multiple grades associated to some learning target.  In assessing their progress in the course, we 
# want to know when they show satisfactory mastery of a learning target, so we need to be able to look
# at a list of grades and 'see' when a student masters a topic.  This function takes a list of grades,
# orders them from best (evidence of mastery) to worst (no evidence) and returns the highest grade in 
# the list.  If the student hasn't taken as assessment for a learning target, then they will have a
# 'NULL' recorded for it and this function will report 'Not attempted'.

# take an entry in the pivot_wider table and grab the best grade in the entry
# uses:  https://stackoverflow.com/questions/17031039/how-to-sort-a-character-vector-according-to-a-specific-order
best.grade<-function(x){
  #  if(is.null(x)) return("Not attempted")
  #  if(is.na(x)) return("Not attempted")
  gradeorder<-c("E","S","P","N")
  out<-x[order(match(x,gradeorder))]
  out[[1]]
}
# NOTE:  The 'N' leads the order because once you earn an 'N' you 
# cannot retake the quiz.

# General function for counting occurrences of a grade.
# Missing grades are ignored; absent marks return zero rather than NA.
count.grade<-function(x, mark){
  sum(x == mark, na.rm = TRUE)
}

# Retain existing function names for compatibility with the rest of the engine.
char.countS<-function(x) count.grade(x, "S")
char.countU<-function(x) count.grade(x, "U") # legacy mark
char.countI<-function(x) count.grade(x, "I") # not used in the code
char.countN<-function(x) count.grade(x, "N")
char.countE<-function(x) count.grade(x, "E")
char.countP<-function(x) count.grade(x, "P")

# takes our progress frames and creates a cumulative count suitable for plotting
cumulative.frame<-function(x){
  x[-1]<-lapply(x[-1], function(v) cumsum(replace(v, is.na(v), 0)))
  x
}

# Parse MMDD (including numeric values with a lost leading zero).
assessment.dates<-function(x, year){
  if (inherits(x, "Date")) return(x)
  x<-trimws(as.character(x))
  ok<-!is.na(x) & grepl("^[0-9]{3,4}$", x)
  out<-rep(as.Date(NA_character_), length(x))
  out[ok]<-as.Date(paste0(year, sprintf("%04d", as.integer(x[ok]))),
                   format="%Y%m%d")
  out
}

# Personal feedback: parse exact record headers and preserve body formatting.
empty.comments<-function(){
  data.frame(lname=character(), date=as.Date(character()),
             text=character(), stringsAsFactors=FALSE)
}

read.comments<-function(filename, students){
  if (!file.exists(filename)) stop("Comments file not found: ", filename)
  lines<-readLines(filename, encoding="UTF-8", warn=FALSE)
  if (length(lines)) lines[1]<-sub("^\ufeff", "", lines[1])
  pattern<-"^\\s*<!--\\s*student:\\s*([^;[:space:]]+)\\s*;\\s*date:\\s*([0-9]{4}-[0-9]{2}-[0-9]{2})\\s*-->\\s*$"
  headers<-grep(pattern, lines, perl=TRUE)
  candidates<-grep("^\\s*<!--\\s*student\\b", lines, perl=TRUE, ignore.case=TRUE)
  bad<-setdiff(candidates, headers)
  if (length(bad)) stop("Malformed comment header at line(s): ", paste(bad, collapse=", "))
  if (!length(headers)) {
    if (any(nzchar(trimws(lines)))) stop("Comments file has text but no valid headers.")
    return(empty.comments())
  }
  if (headers[1]>1L && any(nzchar(trimws(lines[seq_len(headers[1]-1L)]))))
    stop("Unexpected text before first comment header.")
  ends<-c(headers[-1]-1L, length(lines))
  out<-empty.comments()
  for (i in seq_along(headers)){
    h<-headers[i]
    id<-sub(pattern, "\\1", lines[h], perl=TRUE)
    stamp<-sub(pattern, "\\2", lines[h], perl=TRUE)
    day<-as.Date(stamp, format="%Y-%m-%d")
    if (is.na(day) || format(day,"%Y-%m-%d")!=stamp)
      stop("Invalid comment date at line ", h)
    if (!id %in% students) stop("Unknown comment student identifier at line ", h, ": ", id)
    body<-if (ends[i]>h) paste(lines[seq.int(h+1L, ends[i])], collapse="\n") else ""
    if (!nzchar(trimws(body))) stop("Empty comment at line ", h)
    out[nrow(out)+1L,]<-list(id, day, body)
  }
  out
}

student.comments<-function(student){
  if (length(student)!=1L || is.na(student) || !student %in% studentlist)
    stop("Invalid student identifier for comments.")
  out<-comments.records[comments.records$lname==student, , drop=FALSE]
  if (isTRUE(config$comments.chronological))
    out<-out[order(out$date, seq_len(nrow(out))), , drop=FALSE]
  out
}

# creates reports for a vector of student names using explicit R Markdown parameters
create.gradereports<-function(x,
                              report_file = config$report.file){
  if (anyNA(x) || any(!x %in% studentlist)) {
    stop("Unknown or missing student identifier in report request.")
  }
  dir.create(MG_output_dir, recursive=TRUE, showWarnings=FALSE)
  for (student in x){
    rmarkdown::render(input = report_file,
                      output_format = "pdf_document",
                      output_file = paste("grade-report-", student, Sys.Date(), ".pdf", sep=''),
                      output_dir = MG_output_dir,
                      params = list(student = student),
                      envir = new.env(parent = environment(create.gradereports)))
  }
}

# creates report for the entire class
create.classreport<-function(x){
    rmarkdown::render(input = "./report scripting/report_script-summary.Rmd",
                      output_format = "pdf_document",
                      output_file = paste("grade-report-ALL-", Sys.Date(), ".pdf", sep=''),
                      output_dir = MG_output_dir)
}

# Shared plotting function. Save the explicit plot, not ggplot's last plot.
student.plot<-function(x, data, title, ylabel, prefix, colour,
                       cutoffs=FALSE, output_dir=MG_output_dir){
  if (length(x)!=1L || is.na(x) || !x %in% studentlist)
    stop("Unknown student identifier.")
  if (!nrow(data)) stop("No dated assessment records to plot.")
  peers<-data[data$variable != x, , drop=FALSE]
  own<-data[data$variable == x, , drop=FALSE]
  p<-ggplot(data, aes(date, value, group=variable)) +
    geom_step(data=peers, colour=config$plot.classmates.color, linewidth=0.5) +
    geom_step(data=own, colour=colour, linewidth=1) +
    geom_point(data=own, colour=colour, size=1.5) +
    theme_tufte(base_size=11, base_family="serif", ticks=TRUE) +
    scale_x_date(date_breaks=config$plot.date.breaks, date_labels=config$plot.date.labels) +
    scale_y_continuous(limits=c(0, NA)) +
    labs(title=title, x="Date", y=ylabel,
         caption="Grey: classmates; coloured: your record") +
    theme(plot.title=element_text(hjust=0.5),
          axis.text.x=element_text(angle=45, hjust=1))
  if (cutoffs){
    thresholds<-data.frame(letter=c("A","B","C","D"),
                           value=as.numeric(gradecutoffs[c("A","B","C","D")]))
    left <- config$plot.grade.label.side == "left"
    label.date <- if (left) min(data$date) else max(data$date)
    p<-p + geom_hline(data=thresholds, aes(yintercept=value),
                      colour="grey45", linetype="dashed") +
      geom_text(data=thresholds, aes(x=label.date, y=value, label=letter),
                inherit.aes=FALSE, hjust=if (left) 0 else 1, vjust=-0.4, size=3)
  }
  dir.create(output_dir, recursive=TRUE, showWarnings=FALSE)
  filename<-file.path(output_dir, paste0(prefix, x, "-",
                     format(Sys.time(), "%Y%m%d%H%M%S"), ".png"))
  ggsave(filename, plot=p, width=config$plot.width, height=config$plot.height, dpi=config$plot.dpi)
  filename
}

progress.plot<-function(x, output_dir=MG_output_dir){
  student.plot(x, dcumMastery.melt, "Your Progress Toward Course Mastery",
               "Cumulative mastery credits", "progress-plot-", config$plot.student.color,
               cutoffs=TRUE, output_dir=output_dir)
}

attempts.plot<-function(x, output_dir=MG_output_dir){
  student.plot(x, dcumprogressP.melt, "Your Attempts Toward Course Mastery",
               "Cumulative P marks", "attempt-plot-", config$plot.attempt.color,
               output_dir=output_dir)
}

# Combined view of the student's own mastery and P attempts.
single.plot<-function(x, output_dir=MG_output_dir){
  if (length(x)!=1L || is.na(x) || !x %in% studentlist)
    stop("Unknown student identifier.")
  d<-rbind(transform(subset(dcumMastery.melt, variable==x), series="Mastery"),
           transform(subset(dcumprogressP.melt, variable==x), series="P attempts"))
  if (!nrow(d)) stop("No dated assessment records to plot.")
  p<-ggplot(d, aes(date, value, colour=series)) + geom_step() + geom_point(size=1.5) +
    theme_tufte(base_size=11, base_family="serif", ticks=TRUE) +
    scale_x_date(date_breaks=config$plot.date.breaks, date_labels=config$plot.date.labels) +
    scale_colour_manual(values=c("Mastery"=config$plot.student.color, "P attempts"=config$plot.attempt.color)) +
    labs(x="Date", y="Cumulative count", colour=NULL, title="Your Work Toward Mastery")
  dir.create(output_dir, recursive=TRUE, showWarnings=FALSE)
  filename<-file.path(output_dir, paste0("work-plot-", x, "-",
                      format(Sys.time(), "%Y%m%d%H%M%S"), ".png"))
  ggsave(filename, plot=p, width=config$plot.width, height=config$plot.height, dpi=config$plot.dpi)
  filename
}

# assign grade according to cutoffs
# to calls a curve defined in 'grades-master' file
grade<-function(x){
  x<-as.numeric(x)
  if (x>=gradecutoffs["A"]) {
    "A"} else { 
      if (x>=gradecutoffs["B"] & x<=gradecutoffs["A"]-1) {
        "B"} else { 
          if (x>=gradecutoffs["C"] & x<=gradecutoffs["B"]-1) {
            "C"} else { 
              if (x>=gradecutoffs["D"] & x<=gradecutoffs["C"]-1) {
                "D"} else {
                  if (x<=gradecutoffs["D"] ) {
                    "F"}}
            }
        }
    }
}

# ---------------------------------
# BODY


#----------------------------
# PROGRESS REPORT

# Area-level final examination credits are separate from quiz records.
final.ids <- paste0(config$final.areas, config$final.suffix)
is.final <- dg$assID %in% final.ids
if (!config$final.enabled && any(is.final))
  stop("Final examination records found but final credits are disabled.")
final.records<-dg[is.final, , drop=FALSE]
final.records$area<-config$final.areas[match(final.records$assID, final.ids)]
if (!all(c("assID", "lname", "grade") %in% names(dg)))
  stop("Missing required gradebook columns.")
if (any(is.na(dg$lname) | trimws(dg$lname)==""))
  stop("Missing student identifiers in rows: ",
       paste(which(is.na(dg$lname) | trimws(dg$lname)==""), collapse=", "))
if (any(dg$lname %in% c("date", "assID", "outcome")))
  stop("Student identifier conflicts with a reserved column name.")
progress_report<-dg[!is.final, , drop=FALSE]
# Set course.year in the master script for the semester being reported.
if (!exists("course.year")) course.year<-as.integer(format(Sys.Date(), "%Y"))
date.column<-if ("date" %in% names(dg)) "date" else "datetaken"
dg$date<-assessment.dates(dg[[date.column]], course.year)
if (anyNA(dg$date)) warning("Undated or invalid assessment dates excluded from plots: ",
                           paste(which(is.na(dg$date)), collapse=", "))
# the assignment IDs consist of a learning target ID (two characters) concatenated with a 
# lowercase alpha to indicate a version of the assessment;
# these three command strip off the suffix from the assignment ID so the table focuses on the 
# learning targets.
normalize.quiz.id <- function(x){
  x <- gsub("a1", "", x)
  x <- gsub("b1", "", x)
  x <- gsub("[abcde]", "", x)
  gsub("final", "", x)
}
progress_report$assID <- normalize.quiz.id(progress_report$assID)

# replace the 'E' with an 'S' for counting masteries - this is an after-the-fact fix
# commented out on 5/24/2023
# progress_report$grade<-gsub("E","S",progress_report$grade)

# the data is pivoted so that it is organized by students and learning outcomes with best
# grades listed in the table
mastery<-as.data.frame(pivot_wider(progress_report,id_cols=assID,names_from=lname,values_from=grade,values_fn=list(grade=best.grade)))
mastery<-mastery[match(learningtargetorder, mastery$assID),]

# change the column name of 'assID' because it's too edgy
names(mastery)[names(mastery) == "assID"] <- "outcome"
# NOTE:  the above 'learningtargetorder' matching has the consequence of dropping the first day survey (FDS) record because
# its ID is not included in the ordering; this is OK
# Replace NA with "Not attempted (from https://stackoverflow.com/questions/34718771/r-change-na-values)
mastery$outcome<-learningtargetorder
mastery[is.na(mastery)]<-"Not attempted"
# Include students whose only assessment records are final credits.
for (studentID in setdiff(unique(final.records$lname), names(mastery))){
  mastery[[studentID]]<-rep("Not attempted", nrow(mastery))
}
# PROBLEM:  If there's an LTQ that nobody has taken, the _name_ of the LT gets replaced with a 'Not attempted'.
# This is not a preferred result.
# SOLUTION:  add a fake student to grades.csv with an 'N' for every LTQ

#----------------------------
# TOTAL MARKS COUNTED

# the following counts the number of 'S', 'I', and 'N' grades in the mastery dataframe.
# for each mark, adds a row to the mastery data frame with the count for that column
counts<-data.frame(matrix(NA, nrow = 1, ncol = dim(mastery)[2]))
colnames(counts)<-colnames(mastery)

Ecounts<-dplyr::summarise(mastery, dplyr::across(dplyr::everything(), char.countE))
Scounts<-dplyr::summarise(mastery, dplyr::across(dplyr::everything(), char.countS))
Pcounts<-dplyr::summarise(mastery, dplyr::across(dplyr::everything(), char.countP))
Ncounts<-dplyr::summarise(mastery, dplyr::across(dplyr::everything(), char.countN))
Ecounts[1]<-c("E")
Scounts[1]<-c("S")
Pcounts[1]<-c("P")
Ncounts[1]<-c("N")
counts[1,]<-Ecounts
counts[2,]<-Scounts
counts[3,]<-Pcounts
counts[4,]<-Ncounts
counts[is.na(counts)]<-0
rownames(counts)<-c("E_count","S_count","P_count","N_count")

# the counts dataframe contains counts of each type of mark the student earned

#----------------------------
# TOTAL LTQ SUCCESSES BY AREA

# Count mastered learning targets (S or E) for each student and area.
# Preserve the existing row order, column names, and legacy row labels
# because report templates may use either row positions or row names.
areas<-names(config$learning.targets)
quiz.marks<-data.frame(outcome=areas, stringsAsFactors=FALSE)
final.marks<-quiz.marks
marks<-quiz.marks

for (studentID in names(mastery)[-1]){
  quiz.marks[[studentID]]<-vapply(areas, function(area){
    grades<-mastery[[studentID]][which(mastery$outcome %in% config$learning.targets[[area]])]
    count.grade(grades, "S") + count.grade(grades, "E")
  }, integer(1), USE.NAMES=FALSE)
  final.marks[[studentID]]<-vapply(areas, function(area){
    grades<-final.records$grade[which(final.records$lname == studentID &
                                      final.records$area == area)]
    count.grade(grades, "S") + count.grade(grades, "E")
  }, integer(1), USE.NAMES=FALSE)
  marks[[studentID]]<-quiz.marks[[studentID]] + final.marks[[studentID]]
}

# Historical row labels are retained for compatibility with v4.6.
# The outcome column gives the actual area associated with each row.
rownames(marks) <- if (identical(areas, c("R","I","N","A","S","P")))
  c("R_LTQs","S_LTQs","P_LTQs","A_LTQs","I_LTQs","N_LTQs") else paste0(areas, "_LTQs")

#----------------------------
# CUMULATIVE PROGRESS BY DATE

# Keep legacy daily and cumulative counts of individual quiz marks.
# All students share a calendar; the artificial student is never plotted.
studentlist<-setdiff(names(mastery)[-1], "nobody")
progress_calendar<-dg[!is.final, , drop=FALSE]
progress_calendar$assID<-progress_report$assID
calendar<-sort(unique(dg$date[!is.na(dg$date)]))
if (length(calendar)) calendar<-seq(min(calendar)-1, max(calendar), by="day")

# Retain legacy wide frames, including nobody if present, for other reports.
daily.frame<-function(records){
  out<-data.frame(date=calendar)
  for (id in names(mastery)[-1]){
    dates<-records$date[which(records$lname==id)]
    out[[id]]<-tabulate(match(dates, calendar), nbins=length(calendar))
  }
  out
}
quiz.mark.frame<-function(mark){
  daily.frame(progress_calendar[which(progress_calendar$grade==mark), , drop=FALSE])
}
dprogressS<-quiz.mark.frame("S")
dprogressE<-quiz.mark.frame("E")
dprogressP<-quiz.mark.frame("P")
dprogressN<-quiz.mark.frame("N")
dcumprogressS<-cumulative.frame(dprogressS)
dcumprogressE<-cumulative.frame(dprogressE)
dcumprogressP<-cumulative.frame(dprogressP)
dcumprogressN<-cumulative.frame(dprogressN)

# Mastery is credited once per configured quiz target, on its first S or E.
# Final examination S/E records each add one area-level credit on their date.
quiz.success<-progress_calendar |>
  dplyr::filter(!is.na(date), assID %in% learningtargetorder,
                grade %in% c("S","E")) |>
  dplyr::arrange(date) |>
  dplyr::distinct(lname, assID, .keep_all=TRUE)
final.success<-dg[which(is.final & dg$grade %in% c("S","E") & !is.na(dg$date)), , drop=FALSE]
mastery.events<-rbind(quiz.success[,c("date","lname")],
                      final.success[,c("date","lname")])
dcumMastery<-cumulative.frame(daily.frame(mastery.events))

plot.long<-function(frame){
  if (!length(studentlist)) return(data.frame(date=as.Date(character()),
                                               variable=character(), value=numeric()))
  tidyr::pivot_longer(frame[,c("date",studentlist),drop=FALSE],
                      cols=-date, names_to="variable", values_to="value")
}
dcumprogressS.melt<-plot.long(dcumprogressS)
dcumprogressP.melt<-plot.long(dcumprogressP)
dcumMastery.melt<-plot.long(dcumMastery)
