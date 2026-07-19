## 1. SigV4 signing
- [x] 1.1 Add AWSSigV4 signer and AWSCredentials over CryptoKit
- [x] 1.2 Pin the signer with the AWS signing-key and get-vanilla known-answer vectors

## 2. Credential resolution
- [x] 2.1 Add AWSCredentialResolver (environment, static profile, credential_process)
- [x] 2.2 Parse ~/.aws/config and ~/.aws/credentials with a minimal INI reader
- [x] 2.3 Run credential_process off the main thread and parse its JSON output

## 3. Provider and wiring
- [x] 3.1 Add BedrockRuntimeProvider (native Anthropic body, InvokeModel path, SigV4 headers)
- [x] 3.2 Add the bedrockRuntimeSigV4 family and awsProfile key reference
- [x] 3.3 Wire the coordinator factory and the KeyResolver sentinel
- [x] 3.4 Make the SigV4 provider the default and add the load-time migration
- [x] 3.5 Surface the AWS profile and family name in Settings

## 4. Verification
- [x] 4.1 Node-parity not applicable; run Swift tests (build clean, all suites pass)
- [x] 4.2 Dash-lint changed files
