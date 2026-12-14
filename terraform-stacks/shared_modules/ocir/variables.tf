variable "compartment_ocid" {
  type = string
}

variable "oca_repo_name" {
  type = string
}

variable "region" {
  type = string
}

variable "oca_marketplace_listing_id" {
  type = string
}

variable "region_identifier" {
  description = "Region identifier (for example us-gov-ashburn-1), used in the realm-qualified OCIR hostname."
  type        = string
}

variable "realm_domain" {
  description = "Realm domain component (for example oraclegovcloud.com). Empty when instance metadata is not available."
  type        = string
  default     = ""
}

variable "registry_host" {
  description = "OCIR hostname override. When empty, it is derived from the region and realm."
  type        = string
  default     = ""
}
