# run_backend.R
# Start the Plumber API server for the diabetes prediction backend.
packages <- c("plumber")
new_packages <- packages[!(packages %in% rownames(installed.packages()))]
if (length(new_packages)) {
  install.packages(new_packages, repos = "https://cran.r-project.org/")
}

library(plumber)
args <- commandArgs(trailingOnly = FALSE)
script_path <- sub("^--file=", "", args[grep("^--file=", args)])
script_dir <- if (length(script_path)) dirname(normalizePath(script_path)) else getwd()
setwd(script_dir)

pr <- plumber::plumb("backend.R")
pr$run(host = "127.0.0.1", port = 8000)
