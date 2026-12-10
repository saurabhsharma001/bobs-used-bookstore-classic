"""Embed the side-by-side installer in a standalone CloudFormation template."""
from hashlib import sha256
from pathlib import Path
from textwrap import indent

root = Path(__file__).resolve().parent
installer = (root / 'install.ps1').read_text()
revision = sha256((installer + Path(__file__).read_text()).encode()).hexdigest()[:12]
document = f'InstallDocument{revision}'

print(rf'''AWSTemplateFormatVersion: '2010-09-09'
Description: Deploy the .NET 10 bookstore alongside Classic on its existing private Windows host
Parameters:
  InstanceId:
    Type: AWS::EC2::Instance::Id
    Description: InstanceId output from the Classic bookstore stack in this account and Region
  ClassicHostRole:
    Type: String
    AllowedPattern: '[a-zA-Z0-9+=,.@_-]{{1,64}}'
    Description: IAM role name of the Classic host
  ArtifactBucket:
    Type: String
    AllowedPattern: '[a-z0-9][a-z0-9-]{{1,61}}[a-z0-9]'
    Description: Private S3 bucket in the same Region containing the published application
  ArtifactSha256:
    Type: String
    AllowedPattern: '[a-f0-9]{{64}}'
    Description: SHA-256 of the published application ZIP, stored as net10/SHA256.bundle
Resources:
  ArtifactReadPolicy:
    Type: AWS::IAM::Policy
    Properties:
      PolicyName: !Sub '${{AWS::StackName}}-net10-artifact'
      Roles: [!Ref ClassicHostRole]
      PolicyDocument:
        Version: '2012-10-17'
        Statement:
          - Effect: Allow
            Action: s3:GetObject
            Resource: !Sub 'arn:${{AWS::Partition}}:s3:::${{ArtifactBucket}}/net10/${{ArtifactSha256}}.bundle'
  {document}:
    Type: AWS::SSM::Document
    Properties:
      DocumentType: Command
      DocumentFormat: YAML
      Content:
        schemaVersion: '2.2'
        description: Install the .NET 10 bookstore on a separate loopback IIS site
        parameters:
          artifactSha256:
            type: String
            allowedPattern: '[a-f0-9]{{64}}'
            interpolationType: ENV_VAR
        mainSteps:
          - action: aws:downloadContent
            name: downloadArtifact
            inputs:
              sourceType: S3
              sourceInfo: !Sub '{{"path":"https://s3.${{AWS::Region}}.${{AWS::URLSuffix}}/${{ArtifactBucket}}/net10/${{ArtifactSha256}}.bundle"}}'
              destinationPath: !Sub 'C:\BookstoreNet10Setup\downloads\${{ArtifactSha256}}'
          - action: aws:runPowerShellScript
            name: installBookstoreNet10
            inputs:
              timeoutSeconds: '3600'
              runCommand:
                - |-''')
print(indent(installer.rstrip(), ' ' * 18))
print(f'''  InstallAssociation:
    Type: AWS::SSM::Association
    DependsOn: ArtifactReadPolicy
    Properties:
      Name: !Ref {document}
      Parameters:
        artifactSha256: [!Ref ArtifactSha256]
      Targets:
        - Key: InstanceIds
          Values: [!Ref InstanceId]
Outputs:
  AssociationId:
    Value: !GetAtt InstallAssociation.AssociationId
  InstanceId:
    Value: !Ref InstanceId
  ClassicPort:
    Value: '8080'
  Net10Port:
    Value: '8081'
  DatabaseName:
    Value: BookStoreClassic''')
