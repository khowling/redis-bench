# Redis Benchmark — Azure Managed Redis Performance Testing

Distributed [memtier_benchmark](https://github.com/Redis/memtier_benchmark) workload on AKS to maximise throughput (ops/sec) and measure latencies against Azure Managed Redis.

> **Latest results:** [718K ops/sec on 24GB Balanced](results-24gb-balanced.md) with sub-30ms p99.9 latency

## Architecture

```
┌─────────────┐     ┌──────────────────────────────────┐
│  ACR         │     │  AKS Cluster (Standard)          │
│  (build +   │────▶│  ┌──────────┐  ┌──────────┐      │
│   store)     │     │  │memtier-0 │  │memtier-1 │      │
└─────────────┘     │  └─────┬────┘  └─────┬────┘      │
                    │  ┌─────┴────┐  ┌─────┴────┐      │
                    │  │memtier-2 │  │memtier-3 │      │
                    │  └─────┬────┘  └─────┬────┘      │
                    │        └──────┬──────┘           │
                    │   Same VNet / Accelerated Net     │
                    └───────────────┼───────────────────┘
                                    │ Private Endpoint
                    ┌───────────────▼───────────────────┐
                    │  Azure Managed Redis               │
                    │  Balanced_B20 (24 GB)              │
                    │  EnterpriseCluster + TLS           │
                    └────────────────────────────────────┘
```

### Network Optimisation

| Technique | Purpose |
|-----------|---------|
| **Same VNet** | AKS and Redis PE in the same VNet — zero cross-VNet hops |
| **Private Endpoint** | All traffic stays on the Azure backbone, no public internet |
| **Accelerated Networking** | Standard_D4s_v5 nodes with SR-IOV — up to 12.5 Gbps |
| **Host Networking** | Pods use `hostNetwork: true` — bypasses kube-proxy/iptables |
| **Pod Anti-affinity** | 1 pod per node — avoids single-NIC bottleneck |

### Infrastructure Components

| Component | Resource | SKU / Config |
|-----------|----------|-------------|
| Redis | `Microsoft.Cache/redisEnterprise` | Balanced_B20 (24 GB), EnterpriseCluster, TLS, port 10000 |
| AKS | `Microsoft.ContainerService/managedClusters` | 1× D2s_v5 system + 4× D4s_v5 bench nodes |
| ACR | `Microsoft.ContainerRegistry/registries` | Basic (for build tasks) |
| Network | VNet + 2 subnets | 10.0.0.0/22 (AKS), 10.0.4.0/24 (Redis PE) |

## Prerequisites

- **Azure CLI** (`az`) — logged in with a subscription that has quota for:
  - 4× Standard_D4s_v5 + 1× Standard_D2s_v5
  - Azure Managed Redis Enterprise
- **kubectl**
- **jq** and **bc** (for results aggregation)

## Quick Start

```bash
# Deploy everything end-to-end: infra → container build → benchmark → results
./scripts/deploy.sh
```

### Configuration

Override defaults via environment variables:

```bash
RESOURCE_GROUP=my-rg LOCATION=swedencentral BASE_NAME=mybench ./scripts/deploy.sh
```

| Variable | Default | Description |
|----------|---------|-------------|
| `RESOURCE_GROUP` | `redisbench-rg` | Azure resource group name |
| `LOCATION` | `swedencentral` | Azure region (must support D4s_v5 + Redis Enterprise) |
| `BASE_NAME` | `redisbench` | Prefix for all resource names |

## Step-by-Step (Manual)

```bash
# 1. Deploy infrastructure (~20 min — Redis Enterprise provisioning)
az group create -n redisbench-rg -l swedencentral
az deployment group create -g redisbench-rg \
  --template-file infra/main.bicep \
  --parameters infra/parameters.bicepparam

# 2. Build container image via ACR build task (~1 min)
./scripts/build-image.sh <acr-name> ./container

# 3. Get AKS credentials
az aks get-credentials -g redisbench-rg -n <aks-name>

# 4. Create K8s config (get access key from portal or CLI)
kubectl create configmap bench-config --from-literal=REDIS_HOST=<redis-hostname>
kubectl create secret generic bench-secret --from-literal=REDIS_PASSWORD=<access-key>

# 5. Run benchmarks (SET/GET first, then HSET/HGET)
ACR_LOGIN_SERVER=<acr>.azurecr.io ./scripts/run-benchmark.sh

# 6. Collect and aggregate results
./scripts/collect-results.sh
```

## Benchmark Modes

### SET/GET (baseline)

Standard Redis string operations with configurable write/read ratio.

- Default: 1:10 (10% SET, 90% GET)
- 256-byte payloads
- 4 threads × 50 clients × pipeline 10 per pod (800 total connections)

### HSET/HGET (hash sets)

Redis hash operations via memtier `--command` flag.

- 1:10 HSET:HGET ratio
- 256-byte field values
- Same thread/client/pipeline configuration

## Tuning Parameters

Edit environment variables in `k8s/job-setget.yaml` or `k8s/job-hset.yaml`:

| Parameter | Default | Notes |
|-----------|---------|-------|
| `THREADS` | 4 | Match to vCPU count per node |
| `CLIENTS` | 50 | Per-thread connections (total = threads × clients × pods) |
| `PIPELINE` | 10 | Commands pipelined per round-trip |
| `DATA_SIZE` | 256 | Payload size in bytes |
| `TEST_TIME` | 120 | Test duration in seconds |
| `RATIO` | 1:10 | Write:Read ratio (SET/GET mode only) |
| `KEY_MINIMUM` | 1 | Minimum key ID in keyspace |
| `KEY_MAXIMUM` | 10000000 | Maximum key ID in keyspace |

### Scaling Tips

- **More throughput:** Increase `CLIENTS` or `PIPELINE`
- **Lower latency:** Decrease `PIPELINE` (trades throughput for latency)
- **More parallelism:** Add nodes to AKS bench pool and increase job `completions`/`parallelism`
- **Larger keyspace:** Increase `KEY_MAXIMUM` to reduce hot-key contention

## Results

Results are collected from all pod JSON outputs and aggregated:

- **Ops/sec**: Summed across all pods (total throughput)
- **Latencies**: Averaged across pods (p50, p99, p99.9)

```
============================================
  AGGREGATE SET/GET RESULTS (4 pods)
============================================
  Total Ops/sec:  718080.60
  Avg p50:        10.847ms
  Avg p99:        19.967ms
  Avg p99.9:      29.343ms
============================================
```

See [results-24gb-balanced.md](results-24gb-balanced.md) for detailed benchmark results.

## Cleanup

```bash
az group delete -n redisbench-rg --yes --no-wait
```

## Project Structure

```
redis-bench/
├── README.md                        # This file
├── results-24gb-balanced.md         # Benchmark results for 24GB Balanced
├── infra/                           # Bicep infrastructure-as-code
│   ├── main.bicep                   # Orchestrator — deploys all modules
│   ├── parameters.bicepparam        # Default parameter values
│   └── modules/
│       ├── network.bicep            # VNet, subnets, NSGs
│       ├── redis.bicep              # Azure Managed Redis + private endpoint + DNS
│       ├── acr.bicep                # Azure Container Registry
│       └── aks.bicep                # AKS cluster + node pools
├── container/                       # Benchmark container image
│   ├── Dockerfile                   # memtier_benchmark from source
│   └── entrypoint.sh               # Configurable entrypoint (SET/GET or HSET/HGET)
├── k8s/                             # Kubernetes job manifests
│   ├── job-setget.yaml              # SET/GET benchmark (4 parallel pods)
│   └── job-hset.yaml                # HSET/HGET benchmark (4 parallel pods)
└── scripts/                         # Deployment and orchestration
    ├── deploy.sh                    # End-to-end: infra → build → run → collect
    ├── build-image.sh               # Build + push via ACR build tasks
    ├── run-benchmark.sh             # Apply K8s jobs, wait for completion
    └── collect-results.sh           # Aggregate results from pod logs
```

## Key Technical Decisions

| Decision | Rationale |
|----------|-----------|
| **EnterpriseCluster** (not OSSCluster) | OSS cluster mode causes TLS SNI failures with private endpoints — Enterprise proxy mode works cleanly |
| **TLS with `--tls-skip-verify`** | Azure Managed Redis requires TLS; skip verify avoids certificate chain issues in benchmark context |
| **Port 10000** | Azure Managed Redis Enterprise uses port 10000, not 6379 |
| **K8s Jobs** (not Deployments) | Jobs run to completion, making log collection straightforward |
| **Host networking** | Eliminates kube-proxy overhead — critical for saturating network |
| **JSON output** | `--json-out-file` enables machine-parseable aggregation across pods |
| **Access keys enabled** | Required for `memtier_benchmark` authentication (Entra ID not supported by memtier) |
