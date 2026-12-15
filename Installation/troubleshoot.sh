#!/bin/bash
# Sets up EBS storage on EKS: Pod Identity Agent, IAM role, EBS CSI driver, gp3 StorageClass.
# Safe to re-run.  Usage: ./setup-ebs-csi.sh [cluster-name] [region]
set -euo pipefail

CLUSTER=${1:-task-flow-app-eks-cluster}
REGION=${2:-us-east-1}
ROLE=taskflow-ebs-csi
SA=ebs-csi-controller-sa
POLICY=arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy

addon_exists() {
  aws eks describe-addon --cluster-name "$CLUSTER" --region "$REGION" \
    --addon-name "$1" >/dev/null 2>&1
}
wait_addon() {
  aws eks wait addon-active --cluster-name "$CLUSTER" --region "$REGION" --addon-name "$1"
}

echo "==> Connecting kubectl to $CLUSTER"
aws eks update-kubeconfig --name "$CLUSTER" --region "$REGION"

echo "==> Pod Identity Agent"
addon_exists eks-pod-identity-agent || aws eks create-addon --cluster-name "$CLUSTER" \
  --region "$REGION" --addon-name eks-pod-identity-agent >/dev/null
wait_addon eks-pod-identity-agent

echo "==> IAM role"
if ! aws iam get-role --role-name "$ROLE" >/dev/null 2>&1; then
  aws iam create-role --role-name "$ROLE" --assume-role-policy-document '{
    "Version": "2012-10-17",
    "Statement": [{
      "Effect": "Allow",
      "Principal": {"Service": "pods.eks.amazonaws.com"},
      "Action": ["sts:AssumeRole", "sts:TagSession"]
    }]
  }' >/dev/null
  sleep 10   # give IAM time to propagate
fi
aws iam attach-role-policy --role-name "$ROLE" --policy-arn "$POLICY"
ROLE_ARN=$(aws iam get-role --role-name "$ROLE" --query Role.Arn --output text)

echo "==> EBS CSI driver"
EXISTING=$(aws eks list-pod-identity-associations --cluster-name "$CLUSTER" --region "$REGION" \
  --namespace kube-system --service-account "$SA" --query 'length(associations)' --output text)

ARGS=(--cluster-name "$CLUSTER" --region "$REGION" --addon-name aws-ebs-csi-driver)
if [ "$EXISTING" = "0" ]; then
  ARGS+=(--pod-identity-associations "serviceAccount=$SA,roleArn=$ROLE_ARN")
fi

if ! addon_exists aws-ebs-csi-driver; then
  aws eks create-addon "${ARGS[@]}" >/dev/null
elif [ "$EXISTING" = "0" ]; then
  aws eks update-addon "${ARGS[@]}" --resolve-conflicts OVERWRITE >/dev/null
else
  echo "    driver and association already exist"
fi

kubectl rollout restart deployment ebs-csi-controller -n kube-system
kubectl rollout status deployment ebs-csi-controller -n kube-system --timeout=5m
wait_addon aws-ebs-csi-driver

echo "==> gp3 StorageClass"
if ! kubectl get storageclass gp3 >/dev/null 2>&1; then
  kubectl apply -f - <<YAML
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: gp3
  annotations:
    storageclass.kubernetes.io/is-default-class: "true"
provisioner: ebs.csi.aws.com
volumeBindingMode: WaitForFirstConsumer
parameters:
  type: gp3
YAML
fi

if kubectl get statefulset auth-db -n taskflow >/dev/null 2>&1; then
  echo "==> Waiting for databases, then restarting services"
  kubectl rollout status statefulset auth-db -n taskflow --timeout=5m
  kubectl rollout status statefulset task-db -n taskflow --timeout=5m
  kubectl rollout restart deployment auth-service task-service -n taskflow
  kubectl rollout status deployment auth-service -n taskflow --timeout=5m
  kubectl rollout status deployment task-service -n taskflow --timeout=5m
  kubectl get pods,pvc -n taskflow
  kubectl get svc frontend -n taskflow
fi

echo "Done."
