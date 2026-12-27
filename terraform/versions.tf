terraform {
  required_version = ">= 1.17"

  required_providers {
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = "~> 1.72"
    }
  }
}

# Reads the API token from the HCLOUD_TOKEN environment variable, never from a file in Git.
provider "hcloud" {}
