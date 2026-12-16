# Development

This directory contains documentation for developers working on or with Psoxy.

## Contents

- [Releases](releases.md) - Release process and publishing
- [Maven Artifacts](maven-artifacts.md) - Using Psoxy Maven packages from GitHub Packages
- [Terraform Architecture](terraform-architecture.md) - Terraform module structure
- [Terraform Versions](terraform-versions.md) - Terraform version compatibility
- [IntelliJ Setup](intellij.md) - IDE configuration
- [Private Fork](private-fork.md) - Creating a private fork
- [Security Scanning](security-scanning.md) - Security scanning tools and processes
- [Quantum-ready authentication](quantum-ready-authentication.md) - which key sizes and signature algorithms are deprecated as not quantum-ready, and the migration path for each
- [Webhook Collectors](webhook-collectors.md) - Webhook collector development
- [Compression](compression.md) - Data compression handling
- [GCP Parameter Manager](gcp-parameter-manager.md) - Why GCP Parameter Manager is not used for configuration
- [GCP External Application Load Balancer (ALB) + Cloud Armor](gcp-external-alb.md) - Beta first-class `gcp-host` option for public ALB + optional IP allowlist (not PSC)

## Alpha Features

See [alpha-features/](alpha-features/) for documentation on experimental features.

## Removed Features

See [removed-features/](removed-features/) for documentation on deprecated functionality.
