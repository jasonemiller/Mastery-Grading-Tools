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
  tmp<-x
  for (i in 1:dim(x)[1]){
      tmp[i,2:dim(x)[2]]<-colSums(x[1:i,2:dim(x)[2]],na.rm=TRUE)
  }
  tmp
}

# creates reports for a vector of student names using explicit R Markdown parameters
create.gradereports<-function(x,
                              report_file = "./report scripting/report_script-v4.4.Rmd"){
  if (anyNA(x) || any(!x %in% studentlist)) {
    stop("Unknown or missing student identifier in report request.")
  }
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

# creates a plot that shows a student's progress over time against the progress of their classmates
# inspired by process here:  https://socviz.co/refineplots.html
progress.plot<-function(x){ 
  p0<-ggplot(data=dcumprogressS.melt, aes(date,value, group=variable)) +
    theme_tufte(base_size = 11, base_family = "serif", ticks = TRUE)+
    scale_x_date(date_breaks = "1 week", date_labels = "%b, %W")
  p1<-p0 + 
    geom_smooth(data = subset(dcumprogressS.melt,variable != x), aes(date,value, group=variable),se=FALSE,color="grey70")
  p2<-p1 +
    geom_smooth(data = subset(dcumprogressS.melt,variable == x), aes(date,value, group=variable),se=FALSE,color="red")
  p3<-p2 +
    geom_point(data = subset(dcumprogressS.melt,variable == x), aes(date,value, group=variable),se=FALSE,color="black")
  p3 + xlab("Date")+
    ylab("Total Number of 'S' earned")+
    ggtitle("Your Progress Toward Course Mastery") +
    theme(plot.title = element_text(hjust = 0.5)) + # centers title
    theme(legend.position="top") +
    theme(axis.text.x = element_text(angle = 90))+
    geom_hline(yintercept=gradecutoffs["A"], linetype="dashed", color = "green") +
    geom_hline(yintercept=gradecutoffs["B"], linetype="dashed", color = "blue") +
    geom_hline(yintercept=gradecutoffs["C"], linetype="dashed", color = "orange") +
    geom_hline(yintercept=gradecutoffs["D"], linetype="dashed", color = "red")
  time<-format(Sys.time(), "%Y%m%d%H%M%S")
  output_plot = paste("progress-plot-", x, time, ".png", sep='')
  ggsave(output_plot)
  output_plot
}

# creates a plot that shows a student's unsuccessful attempts over time against the attempts of their classmates
attempts.plot<-function(x){ 
  p0<-ggplot(data=dcumprogressP.melt, aes(date,value, group=variable)) +
    theme_tufte(base_size = 11, base_family = "serif", ticks = TRUE)+
    scale_x_date(date_breaks = "1 week", date_labels = "%b, %W")
  p1<-p0 + 
    geom_smooth(data = subset(dcumprogressP.melt,variable != x), aes(date,value, group=variable),se=FALSE,color="grey70")
  p2<-p1 +
    geom_smooth(data = subset(dcumprogressP.melt,variable == x), aes(date,value, group=variable),se=FALSE,color="yellow")
  p3<-p2 +
    geom_point(data = subset(dcumprogressP.melt,variable == x), aes(date,value, group=variable),se=FALSE,color="black")
  p3 + xlab("Date")+
    ylab("Total Number of 'P' earned")+
    ggtitle("Your Attempts Toward Course Mastery") +
    theme(plot.title = element_text(hjust = 0.5)) + # centers title
    theme(legend.position="top") +
    theme(axis.text.x = element_text(angle = 90))
  time<-format(Sys.time(), "%Y%m%d%H%M%S")
  output_plot = paste("attempt-plot-", x, time, ".png", sep='')
  ggsave(output_plot)
  output_plot
}

#
# -------- DOES NOT WORK --------  200521
#
# trying:  https://stackoverflow.com/questions/21192002/how-to-combine-2-plots-ggplot-into-one-plot
# creates a plot that shows a student's unsuccessful attempts over time against the attempts of their classmates
single.plot<-function(x){ 
  p0<-ggplot()+
    theme_tufte(base_size = 11, base_family = "serif", ticks = TRUE)
  p1<-p0 +
    geom_point(data = subset(dcumprogressP.melt,variable == x), aes(date,value, group=variable),se=FALSE,color="black") +
    geom_smooth(data = subset(dcumprogressP.melt,variable == x), aes(date,value, group=variable),se=FALSE,color="yellow") +
    geom_point(data = subset(dcumprogressS.melt,variable == x), aes(date,value, group=variable),se=FALSE,color="black") +
    geom_smooth(data = subset(dcumprogressS.melt,variable == x), aes(date,value, group=variable),se=FALSE,color="red")
  p1 +
    xlab("Date (mmdd format)")+
    ylab("Total Number of 'S/P' earned")+
    ggtitle("Your Attempts Toward Course Mastery") +
    theme(plot.title = element_text(hjust = 0.5)) + # centers title
    theme(legend.position="top") +
    theme(axis.text.x = element_text(angle = 90))
  time<-format(Sys.time(), "%Y%m%d%H%M%S")
  output_plot = paste("work-plot-", x, time, ".png", sep='')
  ggsave(output_plot)
  output_plot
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
is.final<-grepl("^[RINASP]final$", dg$assID)
final.records<-dg[is.final, , drop=FALSE]
final.records$area<-sub("final$", "", final.records$assID)
progress_report<-dg[!is.final, , drop=FALSE]
#dg$date<-as.Date(paste("2020/",substr(dg$date, start = 1, stop = 2),"/",substr(dg$date, start = 3, stop = 4),sep=""),origin="2022-01-01")
dg$date<-anydate(paste("2023-",substr(dg$date, start = 1, stop = 2),"-",substr(dg$date, start = 3, stop = 4),sep=""))
# the assignment IDs consist of a learning target ID (two characters) concatenated with a 
# lowercase alpha to indicate a version of the assessment;
# these three command strip off the suffix from the assignment ID so the table focuses on the 
# learning targets.
progress_report$assID<-gsub("a1","",progress_report$assID)
progress_report$assID<-gsub("b1","",progress_report$assID)
progress_report$assID<-gsub("[abcde]","",progress_report$assID)
progress_report$assID<-gsub("final","",progress_report$assID)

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

Ecounts<-summarise_each(mastery, funs(char.countE))
Scounts<-summarise_each(mastery, funs(char.countS))
Pcounts<-summarise_each(mastery, funs(char.countP))
Ncounts<-summarise_each(mastery, funs(char.countN))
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
areas<-c("R","I","N","A","S","P")
quiz.marks<-data.frame(outcome=areas, stringsAsFactors=FALSE)
final.marks<-quiz.marks
marks<-quiz.marks

for (studentID in names(mastery)[-1]){
  quiz.marks[[studentID]]<-vapply(areas, function(area){
    grades<-mastery[[studentID]][which(str_detect(mastery$outcome, area))]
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
rownames(marks)<-c("R_LTQs","S_LTQs","P_LTQs","A_LTQs","I_LTQs","N_LTQs")

#----------------------------
# CUMULATIVE PROGRESS BY DATE

progress_calendar<-dg[!is.final, , drop=FALSE]
# the assignment IDs consist of a learning target ID (two characters) concatenated with a 
# lowercase alpha to indicate a version of the assessment;
# these three command strip off the suffix from the assignment ID so the table focuses on the 
# learning targets.
progress_calendar$assID<-gsub("a1","",progress_report$assID)
progress_calendar$assID<-gsub("b1","",progress_report$assID)
progress_calendar$assID<-gsub("[abcde]","",progress_report$assID)

# 5/24/2023
# progress_calendar$grade<-gsub("E","S",progress_report$grade)

# PROBLEM: R is returning higher counts on the number of LTQs a student has mastered.
# Looking at
# progress_calendar[which(progress_calendar$lname=='LNAME'),]
# for students who had this discrepancy reveals that they earned more than one 'S'
# on at least one LTQ.  TASK:  eliminate this double-counting

# PROGRESS frames
# - row for each date
# - dataframes whose entries are counts of 'S', one whose entries are counts 
#   of 'U', and one whose entries are 'N'
# - dataframes whose entries are cumulative counts of 'S', 'I', and 'N' respectively
# ----- success attempts ----
dprogressS<-as.data.frame(pivot_wider(progress_calendar,id_cols=date,names_from=lname,values_from=grade,values_fn=list(grade=char.countS)))
dprogressS <- dprogressS[is.na(dprogressS$date)==FALSE,]
dprogressS <- arrange(dprogressS,date)
dcumprogressS<-cumulative.frame(dprogressS)
# ---- exemplary work ----
dprogressE<-as.data.frame(pivot_wider(progress_calendar,id_cols=date,names_from=lname,values_from=grade,values_fn=list(grade=char.countE)))
dprogressE <- dprogressE[is.na(dprogressE$date)==FALSE,]
dprogressE <- arrange(dprogressE,date)
dcumprogressE<-cumulative.frame(dprogressE)
# ---- unsuccessful attempts ----
dprogressP<-as.data.frame(pivot_wider(progress_calendar,id_cols=date,names_from=lname,values_from=grade,values_fn=list(grade=char.countP)))
dprogressP <- dprogressP[is.na(dprogressP$date)==FALSE,]
dprogressP <- arrange(dprogressP,date)
dcumprogressP<-cumulative.frame(dprogressP)
# ---- 'no evidence' attempts ----
dprogressN<-as.data.frame(pivot_wider(progress_calendar,id_cols=date,names_from=lname,values_from=grade,values_fn=list(grade=char.countN)))
dprogressN <- dprogressN[is.na(dprogressN$date)==FALSE,]
dprogressN <- arrange(dprogressN,date)
dcumprogressN<-cumulative.frame(dprogressN)


#----------------------------
# GENERATE PLOTS

# PLOTS of cumulative progress
# - started with http://www.sthda.com/english/wiki/ggplot2-line-plot-quick-start-guide-r-software-and-data-visualization
# - need to figure out how to plot multiple curves on an axis, min curve, max curve, horizontal lines for grades, include future dates
# NOTE: this hint from stackoverflow concerning the 'melt' function will help with plotting (grouping)
# https://stackoverflow.com/questions/27998147/ggplot-with-data-frame-columns
dcumprogressS.melt<-melt(dcumprogressS,id.vars="date")
dcumprogressP.melt<-melt(dcumprogressP,id.vars="date")

# TESTING:  the following commands build a plot that shows student progress toward mastery
# progress.plot("lname")
# attempts.plot("lname")
# single.plot("lname")

#----------------------------
# PREP FOR REPORT GENERATION

# create a list of students with information to be reported
studentlist<-unique(colnames(mastery))[2:length(unique(colnames(mastery)))]
studentlist<-studentlist[!studentlist=="nobody"] # the 'nobody' student is part of a hack
