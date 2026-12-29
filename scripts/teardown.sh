#!/usr/bin/env bash
# Deletes the whole environment. Needs: STACK_NAME, AWS_REGION.
set -euo pipefail

: "${STACK_NAME:?}" "${AWS_REGION:?}"

bucket=$(aws cloudformation describe-stacks --stack-name "$STACK_NAME" \
  --query "Stacks[0].Outputs[?OutputKey=='ArtefactBucketName'].OutputValue" --output text)
if [[ -n "$bucket" && "$bucket" != "None" ]]; then
  aws s3 rm "s3://$bucket" --recursive --only-show-errors
fi
aws cloudformation delete-stack --stack-name "$STACK_NAME"
aws cloudformation wait stack-delete-complete --stack-name "$STACK_NAME"
echo "$STACK_NAME has been deleted"
