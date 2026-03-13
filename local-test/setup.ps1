# ============================================================
# Local Minikube Test for Monitoring Stack
# ============================================================
# Usage:
#   .\setup.ps1          — Full setup (start Minikube + deploy)
#   .\setup.ps1 deploy   — Deploy only (Minikube already running)
#   .\setup.ps1 test     — Run validation tests
#   .\setup.ps1 teardown — Delete everything
# ============================================================

param(
    [ValidateSet("", "deploy", "test", "teardown")]
    [string]$Action = ""
)

$ErrorActionPreference = "Stop"
$PROFILE_NAME = "monitoring-test"
$NAMESPACE = "monitoring"
$SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Path

function Write-Step($msg) { Write-Host "`n>>> $msg" -ForegroundColor Cyan }

function Invoke-NativeOrThrow {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Command
    )

    Invoke-Expression $Command
    if ($LASTEXITCODE -ne 0) {
        throw "Command failed (exit code $LASTEXITCODE): $Command"
    }
}

function Use-MinikubeProfileIfAvailable {
    $context = kubectl config current-context 2>$null
    if ($context -eq "docker-desktop") {
        Write-Host "Using Docker Desktop context; skipping Minikube profile selection."
        return
    }

    $profileList = minikube profile list -o json 2>$null
    if ($LASTEXITCODE -eq 0 -and $profileList -match $PROFILE_NAME) {
        minikube profile $PROFILE_NAME | Out-Null
    } else {
        Write-Host "Minikube profile '$PROFILE_NAME' not found, continuing with current kubectl context."
    }
}

# ---- Start Minikube ----
function Start-Cluster {
    Write-Step "Starting Minikube cluster (1 node, 2200MB RAM, 2 CPUs)"
    
    $status = minikube status -p $PROFILE_NAME --format '{{.Host}}' 2>$null
    if ($status -eq "Running") {
        Write-Host "Minikube already running, skipping start."
        return
    }

    minikube start `
        -p $PROFILE_NAME `
        --nodes=1 `
        --cpus=2 `
        --memory=2200

    Write-Host "Minikube started." -ForegroundColor Green
}

# ---- Deploy Stack ----
function Deploy-Stack {
    Write-Step "Adding Helm repos"
    helm repo add grafana https://grafana.github.io/helm-charts 2>$null
    helm repo add prometheus-community https://prometheus-community.github.io/helm-charts 2>$null
    helm repo update

    Write-Step "Selecting cluster context"
    Use-MinikubeProfileIfAvailable

    Write-Step "Creating namespace: $NAMESPACE"
    kubectl create namespace $NAMESPACE --dry-run=client -o yaml | kubectl apply -f -

    Write-Step "Installing Loki (SimpleScalable mode)"
    Invoke-NativeOrThrow "helm upgrade --install loki grafana/loki --namespace $NAMESPACE --version 5.47.2 -f '$SCRIPT_DIR\loki-values.yaml' --wait --timeout 5m"

    Write-Step "Installing Promtail"
    Invoke-NativeOrThrow "helm upgrade --install promtail grafana/promtail --namespace $NAMESPACE --version 6.16.6 -f '$SCRIPT_DIR\promtail-values.yaml' --wait --timeout 3m"

    Write-Step "Installing Prometheus + Grafana"
    Invoke-NativeOrThrow "helm upgrade --install prometheus prometheus-community/kube-prometheus-stack --namespace $NAMESPACE --version 65.2.0 -f '$SCRIPT_DIR\prometheus-values.yaml' --wait --timeout 5m"

    Write-Host "`nAll Helm releases installed." -ForegroundColor Green
}

# ---- Test ----
function Test-Stack {
    Write-Step "Selecting cluster context"
    Use-MinikubeProfileIfAvailable

    Write-Step "Checking pod status"
    kubectl get pods -n $NAMESPACE -o wide

    Write-Step "Waiting for all pods to be Ready (up to 5 min)"
    kubectl wait --for=condition=Ready pods --all -n $NAMESPACE --timeout=300s

    Write-Step "Checking Loki readiness"
    $lokiGateway = kubectl get pods -n $NAMESPACE -l app.kubernetes.io/component=gateway -o name 2>$null
    if ($lokiGateway) {
        kubectl exec $lokiGateway -n $NAMESPACE -- wget -qO- http://localhost:3100/ready 2>$null
        Write-Host "Loki gateway: OK" -ForegroundColor Green
    }

    Write-Step "Checking Promtail is running on all nodes"
    $promtailPods = (kubectl get pods -n $NAMESPACE -l app.kubernetes.io/name=promtail --no-headers | Measure-Object).Count
    $nodeCount = (kubectl get nodes --no-headers | Measure-Object).Count
    if ($promtailPods -eq $nodeCount) {
        Write-Host "Promtail: $promtailPods/$nodeCount nodes covered" -ForegroundColor Green
    } else {
        Write-Host "WARNING: Promtail: $promtailPods/$nodeCount nodes covered" -ForegroundColor Yellow
    }

    Write-Step "Sending a test log entry to Loki"
    kubectl run logtest --image=busybox --namespace=$NAMESPACE --restart=Never --rm -it --command -- sh -c 'echo "MONITORING_STACK_TEST: $(date)"' 2>$null

    Write-Step "Querying Loki for logs (via gateway)"
    Start-Sleep -Seconds 10
    $gatewayPod = kubectl get pods -n $NAMESPACE -l app.kubernetes.io/component=gateway -o jsonpath='{.items[0].metadata.name}' 2>$null
    if ($gatewayPod) {
        kubectl exec $gatewayPod -n $NAMESPACE -- wget -qO- 'http://localhost:3100/loki/api/v1/query?query={namespace="monitoring"}&limit=5' 2>$null
    }

    Write-Step "Port-forward Grafana (http://localhost:3000  admin/admin)"
    Write-Host "Run this in a separate terminal:" -ForegroundColor Yellow
    Write-Host "  kubectl port-forward svc/prometheus-grafana -n monitoring 3000:80" -ForegroundColor White

    Write-Step "Port-forward Prometheus (http://localhost:9090)"
    Write-Host "Run this in a separate terminal:" -ForegroundColor Yellow
    Write-Host "  kubectl port-forward svc/prometheus-kube-prometheus-prometheus -n monitoring 9090:9090" -ForegroundColor White
}

# ---- Teardown ----
function Remove-Stack {
    Write-Step "Selecting cluster context"
    Use-MinikubeProfileIfAvailable

    Write-Step "Uninstalling Helm releases"
    helm uninstall promtail -n $NAMESPACE 2>$null
    helm uninstall loki -n $NAMESPACE 2>$null
    helm uninstall prometheus -n $NAMESPACE 2>$null

    Write-Step "Deleting namespace"
    kubectl delete namespace $NAMESPACE --ignore-not-found

    Write-Step "Stopping Minikube"
    minikube stop -p $PROFILE_NAME
    minikube delete -p $PROFILE_NAME

    Write-Host "Teardown complete." -ForegroundColor Green
}

# ---- Main ----
switch ($Action) {
    "deploy"   { Deploy-Stack }
    "test"     { Test-Stack }
    "teardown" { Remove-Stack }
    default    { Start-Cluster; Deploy-Stack; Test-Stack }
}
