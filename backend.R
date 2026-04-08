# backend.R
# Diabetes prediction backend using a trained logistic regression model.
# Run with: Rscript run_backend.R
packages <- c("plumber", "jsonlite")
new_packages <- packages[!(packages %in% rownames(installed.packages()))]
if (length(new_packages)) {
  install.packages(new_packages, repos = "https://cran.r-project.org/")
}

library(plumber)
library(jsonlite)

load_prediction_model <- function(csv_path = "diabetes.csv") {
  data <- read.csv(csv_path, stringsAsFactors = FALSE)
  bio_vars <- c("Glucose", "BloodPressure", "SkinThickness", "Insulin", "BMI", "DiabetesPedigreeFunction", "Age")
  for (col in bio_vars) {
    data[[col]][data[[col]] == 0] <- NA
  }
  data <- data[complete.cases(data), ]
  glm(Outcome ~ Pregnancies + Glucose + BloodPressure + SkinThickness + Insulin + BMI + DiabetesPedigreeFunction + Age,
      data = data, family = binomial(link = "logit"))
}

model_path <- "diabetes_model.rds"
if (file.exists(model_path)) {
  prediction_model <- readRDS(model_path)
} else {
  prediction_model <- load_prediction_model()
  saveRDS(prediction_model, model_path)
}

predict_one <- function(input_data) {
  required_vars <- c("Pregnancies", "Glucose", "BloodPressure", "SkinThickness", "Insulin", "BMI", "DiabetesPedigreeFunction", "Age")
  missing_vars <- required_vars[!required_vars %in% names(input_data)]
  if (length(missing_vars) > 0) {
    stop(sprintf("Missing input values: %s", paste(missing_vars, collapse = ", ")))
  }
  df <- data.frame(
    Pregnancies = as.numeric(input_data$Pregnancies),
    Glucose = as.numeric(input_data$Glucose),
    BloodPressure = as.numeric(input_data$BloodPressure),
    SkinThickness = as.numeric(input_data$SkinThickness),
    Insulin = as.numeric(input_data$Insulin),
    BMI = as.numeric(input_data$BMI),
    DiabetesPedigreeFunction = as.numeric(input_data$DiabetesPedigreeFunction),
    Age = as.numeric(input_data$Age)
  )
  if (any(is.na(df))) {
    stop("All input values must be numeric and provided.")
  }
  probability <- predict(prediction_model, newdata = df, type = "response")
  list(
    probability = as.numeric(round(probability, 4)),
    predicted_class = ifelse(probability >= 0.5, 1L, 0L),
    features = df
  )
}

script_dir <- dirname(normalizePath("backend.R"))
log_dir <- file.path(script_dir, "prediction_logs")
if (!dir.exists(log_dir)) {
  dir.create(log_dir, recursive = TRUE, showWarnings = FALSE)
}
log_file <- file.path(log_dir, "predictions_log.json")

flatten_log_entries <- function(entries) {
  if (!is.list(entries)) {
    return(entries)
  }
  if (is.data.frame(entries)) {
    return(lapply(seq_len(nrow(entries)), function(i) as.list(entries[i, , drop = FALSE])))
  }
  if (is.null(names(entries))) {
    flat <- list()
    for (entry in entries) {
      if (is.list(entry) && is.null(names(entry))) {
        flat <- c(flat, flatten_log_entries(entry))
      } else {
        flat <- c(flat, list(flatten_log_entries(entry)))
      }
    }
    return(flat)
  }
  entries[] <- lapply(entries, flatten_log_entries)
  entries
}

append_log_entry <- function(entry) {
  if (!file.exists(log_file)) {
    jsonlite::write_json(list(entry), log_file, pretty = TRUE, auto_unbox = TRUE)
  } else {
    existing <- tryCatch(jsonlite::fromJSON(log_file, simplifyVector = FALSE), error = function(e) NULL)
    if (is.null(existing)) {
      existing <- list()
    }
    existing <- flatten_log_entries(existing)
    if (!is.list(existing) || length(existing) == 0 || !is.list(existing[[1]]) || is.null(existing[[1]]$timestamp)) {
      existing <- list(existing)
    }
    existing[[length(existing) + 1]] <- entry
    jsonlite::write_json(existing, log_file, pretty = TRUE, auto_unbox = TRUE)
  }
}

create_log_entry <- function(input_data, prediction) {
  list(
    timestamp = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
    input = input_data,
    prediction = list(
      probability = prediction$probability,
      predicted_class = prediction$predicted_class
    )
  )
}

log_prediction <- function(input_data, prediction) {
  entry <- create_log_entry(input_data, prediction)
  append_log_entry(entry)
}

#* @filter cors
function(req, res) {
  res$setHeader("Access-Control-Allow-Origin", "*")
  res$setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
  res$setHeader("Access-Control-Allow-Headers", "Content-Type")
  if (req$REQUEST_METHOD == "OPTIONS") {
    res$status <- 200
    return(list())
  }
  plumber::forward()
}

#* @apiTitle Diabetes Prediction API
#* @serializer unboxedJSON
#* @get /
function() {
  list(status = "ok", message = "Diabetes prediction API is running", version = "1.0")
}

#* @param Pregnancies:numeric
#* @param Glucose:numeric
#* @param BloodPressure:numeric
#* @param SkinThickness:numeric
#* @param Insulin:numeric
#* @param BMI:numeric
#* @param DiabetesPedigreeFunction:numeric
#* @param Age:numeric
#* @get /predict
function(Pregnancies, Glucose, BloodPressure, SkinThickness, Insulin, BMI, DiabetesPedigreeFunction, Age, res) {
  input_data <- list(
    Pregnancies = Pregnancies,
    Glucose = Glucose,
    BloodPressure = BloodPressure,
    SkinThickness = SkinThickness,
    Insulin = Insulin,
    BMI = BMI,
    DiabetesPedigreeFunction = DiabetesPedigreeFunction,
    Age = Age
  )
  result <- tryCatch(
    predict_one(input_data),
    error = function(e) {
      res$status <- 400
      return(list(error = e$message))
    }
  )
  if (!is.list(result) || is.null(result$error)) {
    log_prediction(input_data, result)
  }
  result
}

#* @param input:json
#* @post /predict
function(req, res) {
  body <- tryCatch(jsonlite::fromJSON(req$postBody), error = function(e) NULL)
  if (is.null(body) || !is.list(body)) {
    res$status <- 400
    return(list(error = "Request body must be valid JSON with numeric feature values."))
  }
  result <- tryCatch(
    predict_one(body),
    error = function(e) {
      res$status <- 400
      return(list(error = e$message))
    }
  )
  if (!is.list(result) || is.null(result$error)) {
    log_prediction(body, result)
  }
  result
}
