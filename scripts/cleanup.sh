#!/bin/bash
# Nettoyage FinOps ShopOps : a lancer AVANT de fermer une session ou de rendre le projet
# A executer dans Git Bash :   bash scripts/cleanup.sh        (garde l'etat Terraform)
#                              bash scripts/cleanup.sh --all  (supprime aussi bucket d'etat + verrou)

REGION=us-east-1
CLUSTER=eks-shopops
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text) || { echo "Identifiants AWS invalides : recopie-les (Start Lab)"; exit 1; }
echo "Compte : $ACCOUNT_ID"

# ---------- 1) Ce que KUBERNETES a cree (Terraform ne le connait pas) ----------
echo "== 1/4 Suppression des ressources Kubernetes (LoadBalancers, volumes EBS)"
if aws eks update-kubeconfig --name "$CLUSTER" --region "$REGION" >/dev/null 2>&1 && kubectl get nodes >/dev/null 2>&1; then
  kubectl delete deployment load -n retail --ignore-not-found
  kubectl delete hpa --all -n retail --ignore-not-found
  helm uninstall retail -n retail 2>/dev/null || true
  kubectl delete svc --all -n retail --ignore-not-found          # supprime le LoadBalancer AWS de la boutique
  helm uninstall monitoring -n monitoring 2>/dev/null || true
  kubectl delete pvc --all -n monitoring --ignore-not-found      # supprime les volumes EBS
  kubectl delete svc --all -n monitoring --ignore-not-found
  echo "Attente de la suppression cote AWS (90 s)..."
  sleep 90
else
  echo "ATTENTION : cluster injoignable. Si la boutique ou Grafana etaient installes,"
  echo "le LoadBalancer et les volumes peuvent bloquer 'terraform destroy' (voir etape 4)."
fi

# ---------- 2) Ce que TERRAFORM a cree ----------
echo "== 2/4 terraform destroy"
cd "$(dirname "$0")/../terraform/learnerlab" || exit 1
terraform destroy -auto-approve || { echo "ECHEC de destroy : voir l'etape 4 ci-dessous, puis relance ce script"; }

# ---------- 3) Optionnel : etat Terraform ----------
if [ "$1" = "--all" ]; then
  echo "== 3/4 Suppression du bucket d'etat et de la table de verrou"
  aws s3 rb "s3://shopops-tfstate-${ACCOUNT_ID}" --force 2>/dev/null || true
  aws dynamodb delete-table --table-name shopops-tflock --region "$REGION" >/dev/null 2>&1 || true
else
  echo "== 3/4 Bucket d'etat et verrou conserves (presque gratuits). Utilise --all pour tout effacer."
fi

# ---------- 4) Verification : il ne doit rien rester qui coute ----------
echo "== 4/4 Verification des restes"
echo "- Load balancers :"
aws elb describe-load-balancers --region "$REGION" --query 'LoadBalancerDescriptions[].LoadBalancerName' --output text
aws elbv2 describe-load-balancers --region "$REGION" --query 'LoadBalancers[].LoadBalancerName' --output text
echo "- Volumes EBS non attaches :"
aws ec2 describe-volumes --region "$REGION" --filters Name=status,Values=available --query 'Volumes[].VolumeId' --output text
echo "- Clusters EKS :"
aws eks list-clusters --region "$REGION" --query 'clusters' --output text
echo "- Instances EC2 en cours :"
aws ec2 describe-instances --region "$REGION" --filters Name=instance-state-name,Values=running --query 'Reservations[].Instances[].InstanceId' --output text
echo "Si une ligne s'affiche ci-dessus, supprime-la a la main (console AWS) puis relance 'terraform destroy'."
