#!/usr/bin/env bash
set -euo pipefail
if [[ $# -lt 4 || $# -gt 7 ]]; then
  printf 'Usage: %s <profile> <account-id> <region> <artifact.tar.gz> [classic-stack] [aurora-stack] [app-stack]\n' "$0" >&2
  exit 2
fi
export AWS_PAGER=
aws_cli=(aws --profile "$1" --region "$3")
artifact=$4
classic=${5:-bookstore-classic}
aurora=${6:-bookstore-aurora}
stack=${7:-bookstore-net10-aurora-app}
artifact_stack="$stack-artifacts"
directory=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
actual=$("${aws_cli[@]}" sts get-caller-identity --query Account --output text)
[[ "$actual" == "$2" ]] || { printf 'Expected AWS account %s, got %s\n' "$2" "$actual" >&2; exit 1; }
classic_resource() {
  "${aws_cli[@]}" cloudformation describe-stack-resource --stack-name "$classic" \
    --logical-resource-id "$1" --query StackResourceDetail.PhysicalResourceId --output text
}
aurora_output() {
  "${aws_cli[@]}" cloudformation describe-stacks --stack-name "$aurora" \
    --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue | [0]" --output text
}
vpc=$(classic_resource Vpc)
subnet=$(classic_resource ApplicationSubnet)
endpoint=$(aurora_output WriterEndpoint)
database=$(aurora_output DatabaseName)
secret=$(aurora_output MasterSecretArn)
cluster_id=$(aurora_output ClusterIdentifier)
cluster_arn=$("${aws_cli[@]}" rds describe-db-clusters --db-cluster-identifier "$cluster_id" \
  --query 'DBClusters[0].DBClusterArn' --output text)
aurora_group=$("${aws_cli[@]}" cloudformation describe-stack-resource --stack-name "$aurora" \
  --logical-resource-id DatabaseSecurityGroup --query StackResourceDetail.PhysicalResourceId --output text)
[[ "$vpc" == vpc-* && "$subnet" == subnet-* && "$aurora_group" == sg-* && "$cluster_arn" == arn:* ]]
checksum=$(python3 -c 'import hashlib,sys; print(hashlib.file_digest(open(sys.argv[1], "rb"), "sha256").hexdigest())' "$artifact")
template=$(mktemp)
trap 'rm -f "$template"' EXIT
python3 "$directory/render-template.py" > "$template"
"${aws_cli[@]}" cloudformation deploy --stack-name "$artifact_stack" \
  --template-file "$directory/../artifact-bucket.yaml" --no-fail-on-empty-changeset \
  --tags Project=bookstore-classic Environment=demo
bucket=$("${aws_cli[@]}" cloudformation describe-stacks --stack-name "$artifact_stack" \
  --query "Stacks[0].Outputs[?OutputKey=='ArtifactBucket'].OutputValue | [0]" --output text)
"${aws_cli[@]}" s3 cp "$artifact" "s3://$bucket/net10-aurora/$checksum.tar.gz" --only-show-errors
"${aws_cli[@]}" cloudformation deploy --stack-name "$stack" \
  --template-file "$template" --capabilities CAPABILITY_IAM --no-fail-on-empty-changeset \
  --parameter-overrides "VpcId=$vpc" "SubnetId=$subnet" "AuroraSecurityGroupId=$aurora_group" \
    "AuroraClusterArn=$cluster_arn" "AuroraEndpoint=$endpoint" "AuroraMasterSecretArn=$secret" \
    "DatabaseName=$database" "ArtifactBucket=$bucket" "ArtifactSha256=$checksum" \
  --tags Project=bookstore-classic Environment=demo
"${aws_cli[@]}" cloudformation describe-stacks --stack-name "$stack" \
  --query 'Stacks[0].Outputs[].[OutputKey,OutputValue]' --output table
