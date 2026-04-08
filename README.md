# Bayesian_Logistic_Regression_Pima
Predicting diabetes using Bayesian model with JAGS, final project for Bayesian Method for Data Science

Please see Diabetes Prediction_Group 11_PPT.pdf for a brief idea of the project, and Final Report_Group11.pdf and the code for all the details.

## Web API and UI
A simple backend and frontend have been added so you can input feature values and get a model prediction.

### Run the backend
1. Open a terminal in the project folder.
2. Run:
   ```powershell
   & "C:\Program Files\R\R-4.4.2\bin\Rscript.exe" run_backend.R
   ```
3. The API will start at `http://127.0.0.1:8000`.

### Use the frontend
1. Open `frontend.html` in your browser.
2. Enter the feature values and click **Predict**.
3. The result will be displayed immediately.

### Stored prediction data
Each prediction submission is also recorded in `prediction_logs/predictions_log.json`.
The file stores an array of all website requests with:
- `timestamp`
- submitted `input` values
- predicted `probability`
- `predicted_class`

### API endpoints
- `GET /` - health check
- `GET /predict` - predict using query parameters
- `POST /predict` - predict using JSON input

### Example JSON request
```json
{
  "Pregnancies": 2,
  "Glucose": 120,
  "BloodPressure": 70,
  "SkinThickness": 20,
  "Insulin": 79,
  "BMI": 32.0,
  "DiabetesPedigreeFunction": 0.5,
  "Age": 33
}
```

The backend uses a logistic regression model trained on `diabetes.csv`.
