#!/bin/bash
# =============================================================
# deploy.sh — Script untuk deploy semua microservices ke Kubernetes
# Jalankan dari root project: bash k8s/deploy.sh
# =============================================================

set -e  # Stop jika ada error

echo "=================================================="
echo "   🚀 DEPLOY MICROSERVICES KE KUBERNETES"
echo "=================================================="

# ---- Step 1: Build Docker images ----
echo ""
echo "📦 Step 1: Build Docker images dari source..."
echo "--------------------------------------------------"

SERVICES=("eureka-service" "auth-service" "product" "order" "email")
BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"

for svc in "${SERVICES[@]}"; do
  echo "→ Building JAR: $svc"
  cd "$BASE_DIR/$svc"
  ./mvnw clean package -DskipTests -q
  echo "→ Building Docker image: $svc:latest"
  docker build -t "$svc:latest" .
  cd "$BASE_DIR"
done

echo "✅ Semua image berhasil di-build!"

# ---- Step 2: Apply Kubernetes manifests ----
echo ""
echo "☸️  Step 2: Apply manifests ke Kubernetes..."
echo "--------------------------------------------------"

cd "$BASE_DIR/k8s"

echo "→ Membuat namespace..."
kubectl apply -f namespace.yaml

echo "→ Membuat Secret..."
kubectl apply -f secret.yaml

echo "→ Membuat ConfigMap..."
kubectl apply -f configmap.yaml
kubectl create configmap mysql-init-sql --from-file=../init.sql -n microservices -o yaml --dry-run=client | kubectl apply -f -

echo "→ Deploy infrastruktur (MySQL, RabbitMQ)..."
kubectl apply -f infrastructure.yaml

echo "→ Menunggu MySQL siap (30 detik)..."
sleep 30

echo "→ Deploy Eureka Service..."
kubectl apply -f eureka-service.yaml

echo "→ Menunggu Eureka siap (30 detik)..."
kubectl rollout status deployment/eureka-service -n microservices --timeout=120s

echo "→ Deploy Auth Service..."
kubectl apply -f auth-service.yaml

echo "→ Deploy Product Service..."
kubectl apply -f product.yaml

echo "→ Deploy Order Service..."
kubectl apply -f order.yaml

echo "→ Deploy Email Service..."
kubectl apply -f email.yaml

# ---- Step 3: Cek status ----
echo ""
echo "📊 Step 3: Status semua Pod..."
echo "--------------------------------------------------"
kubectl get pods -n microservices
echo ""
echo "🌐 Services (akses via NodePort):"
kubectl get svc -n microservices

echo ""
echo "=================================================="
echo "   ✅ DEPLOY SELESAI!"
echo "=================================================="
echo ""
echo "Akses services:"
echo "  Eureka  : http://localhost:30761"
echo "  Auth    : http://localhost:30091"
echo "  Product : http://localhost:30082"
echo "  Order   : http://localhost:30081"
echo "  Email   : http://localhost:30083"
echo ""
echo "Monitor dengan:"
echo "  kubectl get pods -n microservices -w"
echo "  kubectl logs -f deployment/order -n microservices"
