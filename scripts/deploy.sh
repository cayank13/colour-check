#!/usr/bin/env bash
# Creates or updates the environment, then releases one Git commit to it.
# The pipeline runs this script. Needs: STACK_NAME, AWS_REGION, MY_IP, ALERT_EMAIL, RELEASE.
set -euo pipefail

: "${STACK_NAME:?}" "${AWS_REGION:?}" "${MY_IP:?}" "${ALERT_EMAIL:?}" "${RELEASE:?}"

echo "== 1. Infrastructure (CloudFormation) =="
status=$(aws cloudformation describe-stacks --stack-name "$STACK_NAME" \
  --query 'Stacks[0].StackStatus' --output text 2>/dev/null || true)
if [[ "$status" == "ROLLBACK_COMPLETE" ]]; then
  echo "The first creation failed last time, so that empty stack is removed first."
  aws cloudformation delete-stack --stack-name "$STACK_NAME"
  aws cloudformation wait stack-delete-complete --stack-name "$STACK_NAME"
fi
vpc_id=$(aws ec2 describe-vpcs --filters Name=is-default,Values=true \
  --query 'Vpcs[0].VpcId' --output text)
aws cloudformation deploy \
  --stack-name "$STACK_NAME" \
  --template-file infra/template.yaml \
  --parameter-overrides "VpcId=$vpc_id" "MyIP=$MY_IP" "AlertEmail=$ALERT_EMAIL" \
  --tags Project=colour-contrast-checker ManagedBy=cloudformation \
  --no-fail-on-empty-changeset

output() {
  aws cloudformation describe-stacks --stack-name "$STACK_NAME" \
    --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue" --output text
}
instance_id=$(output InstanceId)
bucket=$(output ArtefactBucketName)
log_group=$(output LogGroupName)

echo "== 2. Package the release =="
archive=$(mktemp)
tar -czf "$archive" app ansible requirements.txt
checksum=$(sha256sum "$archive" | cut -d' ' -f1)
aws s3 cp "$archive" "s3://$bucket/releases/$RELEASE.tar.gz" --only-show-errors
echo "Stored releases/$RELEASE.tar.gz (SHA-256 $checksum)"

echo "== 3. Wait for the server =="
# The Learner Lab stops the server when a session ends, so start it if needed.
aws ec2 start-instances --instance-ids "$instance_id" >/dev/null
aws ec2 wait instance-running --instance-ids "$instance_id"
for attempt in {1..40}; do
  ping=$(aws ssm describe-instance-information \
    --filters "Key=InstanceIds,Values=$instance_id" \
    --query 'InstanceInformationList[0].PingStatus' --output text)
  [[ "$ping" == "Online" ]] && break
  if [[ "$attempt" == 40 ]]; then
    echo "The server never connected to Systems Manager. Check that it has LabInstanceProfile." >&2
    exit 1
  fi
  sleep 10
done
echo "Server is online"

echo "== 4. Configure and release (Ansible, through Systems Manager) =="
remote_script=$(cat <<REMOTE
set -euo pipefail
work=\$(mktemp -d)
trap 'rm -rf "\$work"' EXIT
aws s3 cp "s3://$bucket/releases/$RELEASE.tar.gz" "\$work/release.tar.gz" --region "$AWS_REGION" --only-show-errors
echo "$checksum  \$work/release.tar.gz" | sha256sum --check
tar -xzf "\$work/release.tar.gz" -C "\$work"
rpm -q ansible-core >/dev/null || dnf install -y -q ansible-core
cd "\$work/ansible"
export HOME=/root LC_ALL=C.UTF-8
ansible-playbook -i localhost, site.yml -e "release=$RELEASE" -e "source_dir=\$work" -e "log_group_name=$log_group"
REMOTE
)
parameters=$(jq -n --arg script "$remote_script" \
  '{commands: ["bash <<'"'"'SCRIPT'"'"'\n" + $script + "\nSCRIPT"], executionTimeout: ["900"]}')
command_id=$(aws ssm send-command \
  --instance-ids "$instance_id" \
  --document-name AWS-RunShellScript \
  --comment "Release ${RELEASE:0:7}" \
  --parameters "$parameters" \
  --query 'Command.CommandId' --output text)

result=Pending
while [[ "$result" =~ ^(Pending|InProgress|Delayed)$ ]]; do
  sleep 5
  result=$(aws ssm get-command-invocation --command-id "$command_id" \
    --instance-id "$instance_id" --query Status --output text)
done
aws ssm get-command-invocation --command-id "$command_id" --instance-id "$instance_id" \
  --query 'StandardOutputContent' --output text
if [[ "$result" != "Success" ]]; then
  aws ssm get-command-invocation --command-id "$command_id" --instance-id "$instance_id" \
    --query 'StandardErrorContent' --output text >&2
  echo "Release failed with status: $result" >&2
  exit 1
fi

echo "== 5. Done =="
host=$(aws ec2 describe-instances --instance-ids "$instance_id" \
  --query 'Reservations[0].Instances[0].PublicDnsName' --output text)
echo "Website:   http://$host"
echo "Dashboard: $(output DashboardUrl)"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    echo "### Released ${RELEASE:0:7}"
    echo "- Website: http://$host"
    echo "- Dashboard: $(output DashboardUrl)"
  } >>"$GITHUB_STEP_SUMMARY"
fi
