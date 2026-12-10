#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 3 || $# -gt 5 ]]; then
  printf 'Usage: %s <aws-profile> <aws-account-id> <aws-region> [classic-stack] [aurora-stack]\n' "$0" >&2
  exit 2
fi

aws_cli=(aws --profile "$1" --region "$3")
classic_stack=${4:-bookstore-classic}
aurora_stack=${5:-bookstore-aurora}
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
actual_account=$("${aws_cli[@]}" sts get-caller-identity --query Account --output text)
[[ "$actual_account" == "$2" ]] || { printf 'Expected AWS account %s, got %s\n' "$2" "$actual_account" >&2; exit 1; }

classic_resource() {
  "${aws_cli[@]}" cloudformation describe-stack-resource --stack-name "$classic_stack" \
    --logical-resource-id "$1" --query StackResourceDetail.PhysicalResourceId --output text
}

vpc_id=$(classic_resource Vpc)
host_security_group=$(classic_resource HostSecurityGroup)
application_subnet=$(classic_resource ApplicationSubnet)
app_zone=$("${aws_cli[@]}" ec2 describe-subnets --subnet-ids "$application_subnet" \
  --query 'Subnets[0].AvailabilityZone' --output text)

engine_version=${AURORA_ENGINE_VERSION:-$("${aws_cli[@]}" rds describe-db-engine-versions \
  --engine aurora-postgresql --engine-version 16 --default-only \
  --query 'DBEngineVersions[?ServerlessV2FeaturesSupport.MinCapacity==`0`].EngineVersion | [0]' --output text)}
[[ "$engine_version" =~ ^16\.[0-9]+$ ]] || { printf 'No Aurora PostgreSQL 16 default with Serverless auto-pause is available in %s. Set AURORA_ENGINE_VERSION to a supported version.\n' "$3" >&2; exit 1; }

available_zones=$("${aws_cli[@]}" rds describe-orderable-db-instance-options \
  --engine aurora-postgresql --engine-version "$engine_version" --db-instance-class db.serverless \
  --vpc --query 'OrderableDBInstanceOptions[].AvailabilityZones[].Name' --output text)
zone_a=
zone_b=
while IFS= read -r zone; do
  if [[ "$zone" == "$app_zone" ]]; then
    zone_a=$zone
  elif [[ -z "$zone_b" && -n "$zone" && "$zone" != None ]]; then
    zone_b=$zone
  fi
done < <(printf '%s\n' "$available_zones" | tr '\t' '\n' | sort -u)
if [[ -z "$zone_a" || -z "$zone_b" ]]; then
  printf 'Aurora Serverless %s needs support in the app zone %s and a second Availability Zone.\n' "$engine_version" "$app_zone" >&2
  exit 1
fi

template=$(mktemp)
trap 'rm -f "$template"' EXIT
python3 "$script_dir/render-template.py" > "$template"

"${aws_cli[@]}" cloudformation deploy --stack-name "$aurora_stack" \
  --template-file "$template" --capabilities CAPABILITY_IAM --no-fail-on-empty-changeset \
  --parameter-overrides "VpcId=$vpc_id" "BookstoreHostSecurityGroupId=$host_security_group" \
    "DatabaseAvailabilityZoneA=$zone_a" "DatabaseAvailabilityZoneB=$zone_b" "EngineVersion=$engine_version" \
    "DatabaseSubnetCidrA=${AURORA_SUBNET_CIDR_A:-10.172.0.128/26}" \
    "DatabaseSubnetCidrB=${AURORA_SUBNET_CIDR_B:-10.172.0.192/26}" \
  --tags Project=bookstore-classic Environment=demo

"${aws_cli[@]}" cloudformation describe-stacks --stack-name "$aurora_stack" \
  --query 'Stacks[0].Outputs[].[OutputKey,OutputValue]' --output table
