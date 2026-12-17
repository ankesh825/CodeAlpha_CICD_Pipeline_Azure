# CodeAlpha_CICD_Pipeline_Azure

A **CodeAlpha DevOps Internship (Task 1)** project implementing an automated CI/CD pipeline using **Azure Pipelines**, **Docker**, **Azure Container Registry (ACR)**, **Azure App Service**, and **Bicep**.

---

## 1. Project Overview & Objectives

This project combines and improves implementation patterns from three student reference repositories into one working Python/Flask CI/CD project.

**Objectives:**
- Automate testing and Docker container builds on code pushes using **Azure Pipelines**.
- Store versioned container images securely in **Azure Container Registry (ACR)**.
- Provision Azure infrastructure with **Bicep** and deploy automatically to **Azure App Service (Linux)**.
- Monitor pipeline execution, unit test results, and post-deployment `/health` status.

---

## 2. Architecture Diagram

```mermaid
flowchart LR
    A["GitHub / Azure Repos<br/>(main / develop)"] --> B["Stage 1: Build & Test<br/>Python 3.12 + pytest + JUnit"]
    B --> C["Docker Build & Push<br/>ACR (Tag: BuildId & latest)"]
    C --> D["Stage 2: Deploy<br/>Bicep IaC + Azure App Service"]
    D --> E["Stage 3: Monitor<br/>GET /health HTTP 200 Check"]
```

---

## 3. Project Features

- **Flask Web Dashboard (`/`)**: Live status dashboard displaying real server uptime, build ID, host/region metadata, honest `Local Mode` vs. Azure deployment status, and functional `Refresh` and `Health Check` controls (no full-page reload needed).
- **Real Backend Endpoints**:
  - `GET /health` — Server status, real uptime seconds, UTC `started_at` timestamp, version, environment, and `build_id`.
  - `GET /api/info` — Hostname, container name, region, registry URL, App Service hostname, and `azure_configured` flag.
  - `GET /api/metrics` — Real average request latency (`avg_response_ms`), `psutil` CPU and memory usage, process RSS memory, 60-second rolling `requests_per_min`, and `total_requests`.
- **Automated 3-Stage CI/CD Pipeline (`azure-pipelines.yml`)**: `Build` (test + Docker build/push + Bicep artifact) -> `Deploy` (Bicep IaC + container deploy) -> `Monitor` (HTTP 200 `/health` check with retries).
- **Infrastructure as Code (`infrastructure/`) & Optional Observability (`monitoring/`)**: Modular Bicep templates with SystemAssigned Managed Identity (`AcrPull` role) and optional Application Insights + metric alerts.

---

## 4. Technologies Used

- **Backend**: Python 3.12, Flask `3.1.1`, Gunicorn `23.0.0`, `psutil` `6.1.1`
- **Frontend**: HTML5, CSS3, Vanilla JavaScript (`fetch` API)
- **Testing**: `pytest` (JUnit XML reporting)
- **Containerization**: Docker (`python:3.12-slim` + `HEALTHCHECK`)
- **CI/CD & Cloud**: Azure Pipelines, Azure Container Registry (ACR), Azure App Service (Linux), Azure Bicep

---

## 5. Project Folder Structure

```
CodeAlpha_CICD_Pipeline_Azure/
├── src/
│   ├── app.py                        # Flask app (/, /health, /api/info, /api/metrics)
│   ├── requirements.txt              # Python dependencies (flask, gunicorn, psutil)
│   ├── templates/
│   │   └── index.html                # Live dashboard UI
│   └── static/
│       └── style.css                 # Dashboard styles
├── tests/
│   └── test_app.py                   # 6 pytest unit tests
├── .azure/pipelines/
│   └── monitoring.yml                # Optional pipeline for App Insights, alerts & dashboard
├── infrastructure/
│   ├── main.bicep                    # Main Bicep template (ACR + App Service)
│   ├── parameters.json               # Default deployment parameters
│   └── modules/
│       ├── containerRegistry.bicep   # ACR resource (Basic SKU default)
│       └── appService.bicep          # App Service Plan (B1 default), Web App & AcrPull role
├── monitoring/
│   ├── application-insights.bicep    # Optional Log Analytics + Application Insights
│   ├── alerts.bicep                  # Optional Azure Monitor metric alerts
│   └── dashboard.json                # Optional Azure Portal dashboard JSON
├── azure-pipelines.yml               # Main 3-stage CI/CD pipeline
├── Dockerfile                        # Python 3.12 container with Gunicorn & HEALTHCHECK
├── .dockerignore                     # Docker build exclusions
├── .gitignore                        # Git ignore rules
├── LICENSE                           # MIT License (preserving Packt notice)
└── README.md                         # Project documentation
```

---

## 6. Local Setup & Testing Instructions

### Windows PowerShell

```powershell
cd CodeAlpha_CICD_Pipeline_Azure
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r src\requirements.txt
pip install pytest

# Run unit tests
$env:PYTHONPATH = "src"
python -m pytest tests\ -v

# Start the Flask app locally
python src\app.py
```

### Linux / macOS

```bash
cd CodeAlpha_CICD_Pipeline_Azure
python3 -m venv .venv
source .venv/bin/activate
pip install -r src/requirements.txt pytest

PYTHONPATH=src python -m pytest tests/ -v
python src/app.py
```

Open `http://localhost:5000`, `http://localhost:5000/health`, `http://localhost:5000/api/info`, and `http://localhost:5000/api/metrics`.

---

## 7. Docker Build & Run Instructions

```bash
# Build the container image
docker build -t flask-web-app .

# Run the container on port 5000
docker run -d --name codealpha-app -p 5000:5000 -e BUILD_ID=local-docker flask-web-app

# Verify running container and health status
docker ps
docker inspect --format='{{.State.Health.Status}}' codealpha-app
docker logs codealpha-app
```

*(Note: Gunicorn runs inside the Linux `python:3.12-slim` container. On Windows hosts without Docker, run `python src\app.py` directly for local testing.)*

---

## 8. Azure Configuration, Security & Cost Notes

### Security Best Practices
- **Never commit** passwords, ACR admin keys, client secrets, or `.env` files to GitHub.
- Authentication in `azure-pipelines.yml` uses **Azure DevOps Service Connections** (`Azure-Service-Connection` and `acr-service-connection`), and `infrastructure/modules/appService.bicep` grants the App Service a **SystemAssigned Managed Identity** with the `AcrPull` role scoped to the ACR.

### Cost & SKU Notice
- **ACR (`Basic` SKU default)**: ~\$5/month (lowest ACR tier; sufficient for student projects).
- **App Service Plan (`B1` Basic Linux default)**: ~\$13/month (supports `alwaysOn` and reliable container startup). You can pass `sku=F1` (Free tier) if you want zero cost, keeping in mind `F1` has 60 CPU minutes/day and does not support `alwaysOn`.
- **Optional Monitoring (`monitoring/`)**: Application Insights & Log Analytics are billed per GB ingested (with a free monthly allowance). Only deploy `.azure/pipelines/monitoring.yml` if you want cloud telemetry enabled.

### Manual Setup Required Before Running the Pipeline
1. **Azure Subscription** + **Azure DevOps Organization & Project**.
2. **Service Connection 1 (Azure Resource Manager)**:
   - Azure DevOps -> **Project Settings > Service Connections > New service connection > Azure Resource Manager** (Service principal automatic).
   - Name: `Azure-Service-Connection` (or update `azureSubscription` in `azure-pipelines.yml`).
3. **Create ACR (or let Bicep create it on first deploy) & Service Connection 2 (Docker Registry)**:
   - Azure DevOps -> **Project Settings > Service Connections > New service connection > Docker Registry > Azure Container Registry**.
   - Name: `acr-service-connection` (or update `acrServiceConnection` in `azure-pipelines.yml`).
4. **Update Placeholders in `azure-pipelines.yml` & `infrastructure/parameters.json`**:
   - Replace `acrName` (`accicddemo`) with a **globally unique** lowercase alphanumeric name.
   - Replace `appServiceName` (`app-cicd-demo`) with a **globally unique** App Service name.
   - Adjust `resourceGroup` (`rg-cicd-demo`) and `location` (`eastus`) if needed.

---

## 9. ACR & App Service Deployment Instructions

### Option A: Automated Deployment via Azure Pipelines (Recommended)
1. Push this folder to your GitHub repository.
2. In Azure DevOps, go to **Pipelines > Create Pipeline** -> **GitHub** -> select your repo -> **Existing Azure Pipelines YAML file** -> `/azure-pipelines.yml`.
3. Click **Run**. Pushing to `main` or `develop` triggers all 3 stages automatically (`Build` -> `Deploy` -> `Monitor`).

### Option B: Manual Pre-Provisioning via Azure CLI

```bash
az login
az group create --name rg-cicd-demo --location eastus
az acr create --resource-group rg-cicd-demo --name <your-unique-acr-name> --sku Basic --admin-enabled true
az appservice plan create --name <your-app-plan> --resource-group rg-cicd-demo --is-linux --sku B1
az webapp create --resource-group rg-cicd-demo --plan <your-app-plan> --name <your-unique-app-name> \
  --deployment-container-image-name <your-unique-acr-name>.azurecr.io/flask-web-app:latest
```

---

## 10. Monitoring Guide (Local vs. Azure)

| Layer | What It Monitors | Active When |
|---|---|---|
| **Local App Metrics (`/api/metrics`)** | Real Flask latency, `psutil` CPU/RAM, requests/min | Always active when Flask runs |
| **App Service Health (`/health` & `HEALTHCHECK`)** | HTTP 200 readiness, uptime, version, container health | Local Docker & Azure App Service |
| **Azure DevOps Pipeline Logs & Tests** | Stage logs (`Build`, `Deploy`, `Monitor`) & JUnit test report | Every Azure Pipelines run |
| **Application Insights & Alerts (Optional)** | Cloud request telemetry, Log Analytics, email alerts | Only after deploying `monitoring/` / `.azure/pipelines/monitoring.yml` |

*(Optional monitoring setup: replace `alertEmail` in `monitoring/alerts.bicep` and `SUBSCRIPTION_ID` in `monitoring/dashboard.json`, then run `.azure/pipelines/monitoring.yml` manually.)*

---
## 11. Verification Results, Limitations & Untested Items

### Verified Locally

- **Python syntax:** Application and test files validated.
- **Unit tests:** 6 tests passed using pytest.
- **Flask application:** Home page and API endpoints tested locally.
- **Docker build:** Successfully built `codealpha-cicd-app`.
- **Docker container:** Started successfully and reported healthy status.
- **Health endpoint:** `/health` returned healthy application status.
- **Azure CLI:** Azure CLI installed and verified.
- **Bicep compilation:** Main template and both infrastructure modules compiled successfully.

### GitHub Actions CI Verification

- **Workflow:** CodeAlpha CI-CD Pipeline.
- **Latest run:** Successful (Run #3).
- **Commit:** `54a26ca`.
- **Branch:** `main`.
- **Execution time:** 25 seconds.
- **Pipeline tasks:** Dependency installation, unit testing, Docker image build and image verification.

### Limitations & Untested Items

- **Azure subscription:** No Azure subscription is configured.
- **Azure deployment:** ACR creation, App Service deployment and cloud monitoring have not been executed.
- **Azure DevOps pipeline:** Real cloud execution requires an Azure subscription and configured service connections.
- **Cloud costs:** No Azure resources have been provisioned or billed through this project.
---

## 12. Screenshots (Placeholders)

> Add your own screenshots after running locally and deploying to Azure:
>
> - `![Local Dashboard](docs/screenshots/local-dashboard.png)` *(Replace with screenshot of `http://localhost:5000`)*
> - `![Azure Pipelines Run](docs/screenshots/azure-pipeline-run.png)` *(Replace with screenshot of 3 green stages in Azure DevOps)*
> - `![ACR Repository](docs/screenshots/acr-image.png)` *(Replace with screenshot of pushed image tag in ACR)*
> - `![Live Azure App Service](docs/screenshots/azure-webapp-live.png)` *(Replace with screenshot of `https://<your-app-name>.azurewebsites.net`)*

---

## 13. Troubleshooting

- **`ModuleNotFoundError: No module named 'app'`**: Set `PYTHONPATH=src` before running `pytest` (already configured in `azure-pipelines.yml`).
- **`az acr create` or `az webapp create` fails (name already exists)**: Change `acrName` and `appServiceName` to globally unique names.
- **App Service container times out on startup**: Confirm `WEBSITES_PORT=5000` matches `EXPOSE 5000` in `Dockerfile`, and inspect **Azure Portal > App Service > Log stream**.
- **ACR push unauthorized in pipeline**: Verify `acrServiceConnection` is a **Docker Registry** service connection pointing to your ACR.

---

## 14. License & Attribution

Licensed under the **MIT License** (see [LICENSE](LICENSE)), preserving `Copyright (c) 2023 Packt` and integrating code and patterns from:

1. [AliArafa1/CodeAlpha_CI-CD-Pipeline-using-Azure](https://github.com/AliArafa1/CodeAlpha_CI-CD-Pipeline-using-Azure)
2. [Aditya7426/CI-CD-Pipeline-Using-Azure](https://github.com/Aditya7426/CI-CD-Pipeline-Using-Azure) (`MIT License`, Copyright (c) 2023 Packt)
3. [mahnooriii/CodeAlpha_CICDPipelineAzure](https://github.com/mahnooriii/CodeAlpha_CICDPipelineAzure)
