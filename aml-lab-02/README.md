# AML Lab 02 – Dataset, trening modelu i rejestracja

## Uruchomienie

### 1. Data Prep Job
```bash
JOB_DATA=$(az ml job create --file data_job.yml --query name -o tsv)
az ml job stream --name $JOB_DATA
```

### 2. Pobranie danych i rejestracja Data Asset
```bash
az ml job download --name $JOB_DATA --download-path downloaded_data
az ml data create --name demo-data-48755 --path downloaded_data/outputs/data.csv --type uri_file
```

### 3. Training Job
```bash
JOB_TRAIN=$(az ml job create --file training_job.yml --query name -o tsv)
az ml job stream --name $JOB_TRAIN
```

### 4. Rejestracja modelu
```bash
az ml job download --name $JOB_TRAIN --download-path train_results
az ml model create --name sklearn-intro-48755 --type custom_model --path train_results/artifacts/outputs
```

## Wyniki
- Metryki: accuracy (Studio → Experiments → aml02-training)
- Data Asset: `demo-data-48755`
- Model: `sklearn-intro-48755`
