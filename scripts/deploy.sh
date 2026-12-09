#!/usr/bin/env	bash

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

LOCK_FILE="$HOME/.wisecow-deploy.lock"
FAILED_RELEASE_FILE="$HOME/.wisecow-failed-release"

exec 9>"$LOCK_FILE"

if ! flock -n 9; then
    echo "Unable to acquire deployment lock. Skipping execution."
    exit 1
fi

REGISTRY="ghcr.io"
OWNER="akashranjan15"
IMAGE_NAME="wisecow"
NAMESPACE="wisecow"
DEPLOYMENT="wisecow"
CONTAINER="wisecow"
BRANCH="main"

LATEST_SHA=$(git ls-remote origin "refs/heads/$BRANCH" | awk '{print $1}')

if [ -z "$LATEST_SHA" ]; then
    echo "Unable to retrieve latest commit"
    exit 1
fi

LATEST_IMAGE="$REGISTRY/$OWNER/$IMAGE_NAME:$LATEST_SHA"

echo "Latest commit: $LATEST_SHA"
echo "Latest image: $LATEST_IMAGE"

CURRENT_IMAGE=$(minikube kubectl -- get deployment "$DEPLOYMENT" -n "$NAMESPACE" -o jsonpath='{.spec.template.spec.containers[0].image}')

if [ -z "$CURRENT_IMAGE" ]; then
    echo "Unable to retrieve current image"
    exit 1
fi

echo "Current image: $CURRENT_IMAGE"

if [ "$LATEST_IMAGE" = "$CURRENT_IMAGE" ]; then
    minikube kubectl -- rollout status deployment/"$DEPLOYMENT" \
        -n "$NAMESPACE" \
        --timeout=120s

    echo "Application is already up to date"
    exit 0
else
    echo "New application version available"
fi

if [ -f "$FAILED_RELEASE_FILE" ]; then
    FAILED_SHA=$(cat "$FAILED_RELEASE_FILE")

    if [ "$LATEST_SHA" = "$FAILED_SHA" ]; then
        echo "This release previously failed. Skipping deployment."
        exit 0
    fi
fi

if docker manifest inspect "$LATEST_IMAGE" > /dev/null; then
    echo "Image is available in GHCR"
else
    echo "Unable to retrieve image from GHCR"
    exit 1
fi

echo "Verifying existing deployment..."

minikube kubectl -- rollout status deployment/"$DEPLOYMENT" \
    -n "$NAMESPACE" \
    --timeout=120s

echo "Deploying new application version..."

minikube kubectl -- set image deployment/"$DEPLOYMENT" \
    "$CONTAINER=$LATEST_IMAGE" \
    -n "$NAMESPACE"

if minikube kubectl -- rollout status deployment/"$DEPLOYMENT" \
    -n "$NAMESPACE" \
    --timeout=120s; then

    echo "Deployment completed successfully"
    rm -f "$FAILED_RELEASE_FILE"
else
    echo "Deployment failed. Restoring previous image..."
    echo "$LATEST_SHA" > "$FAILED_RELEASE_FILE"

    minikube kubectl -- set image deployment/"$DEPLOYMENT" \
        "$CONTAINER=$CURRENT_IMAGE" \
        -n "$NAMESPACE"

    minikube kubectl -- rollout status deployment/"$DEPLOYMENT" \
        -n "$NAMESPACE" \
        --timeout=120s

    echo "Previous image restored successfully"
    exit 1
fi
