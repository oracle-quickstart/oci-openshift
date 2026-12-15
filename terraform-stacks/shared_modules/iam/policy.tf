resource "oci_identity_policy" "policy_openshift_control_plane_nodes" {
  compartment_id = var.compartment_ocid
  description    = "OpenShift control_plane nodes instance principal"
  name           = "${var.cluster_name}_control_plane_nodes"
  statements = [
    "Allow dynamic-group ${oci_identity_dynamic_group.openshift_control_plane_nodes.name} to manage volume-family in compartment id ${var.compartment_ocid}",
    "Allow dynamic-group ${oci_identity_dynamic_group.openshift_control_plane_nodes.name} to manage instance-family in compartment id ${var.compartment_ocid}",
    "Allow dynamic-group ${oci_identity_dynamic_group.openshift_control_plane_nodes.name} to manage security-lists in compartment id ${var.compartment_ocid}",
    "Allow dynamic-group ${oci_identity_dynamic_group.openshift_control_plane_nodes.name} to manage virtual-network-family in compartment id ${var.compartment_ocid}",
    "Allow dynamic-group ${oci_identity_dynamic_group.openshift_control_plane_nodes.name} to manage load-balancers in compartment id ${var.compartment_ocid}",
    "Allow dynamic-group ${oci_identity_dynamic_group.openshift_control_plane_nodes.name} to manage objects in compartment id ${var.compartment_ocid}",
  ]
  defined_tags = var.defined_tags

  lifecycle {
    ignore_changes = [
      # Tenancy tag defaults (for example Oracle-Tags.CreatedBy/CreatedOn) are
      # added by OCI at creation. Without this, every apply removes them again.
      defined_tags,
    ]
  }
}

resource "oci_identity_policy" "policy_openshift_control_plane_nodes_tags" {
  compartment_id = var.tenancy_ocid
  description    = "Give OpenShift control_plane nodes access to use tag-namespaces for cluster resources"
  name           = "${var.cluster_name}_control_plane_nodes_tags"
  statements = [
    "Allow dynamic-group ${oci_identity_dynamic_group.openshift_control_plane_nodes.name} to use tag-namespaces in tenancy",
  ]
  defined_tags = var.defined_tags

  lifecycle {
    ignore_changes = [
      # Tenancy tag defaults (for example Oracle-Tags.CreatedBy/CreatedOn) are
      # added by OCI at creation. Without this, every apply removes them again.
      defined_tags,
    ]
  }
}

resource "oci_identity_policy" "policy_openshift_control_plane_nodes_vcn_networking" {
  count          = local.need_vcn_policy ? 1 : 0
  compartment_id = var.vcn_compartment_ocid

  description = "OpenShift control_plane nodes network access (VCN compartment)"
  name        = "${var.cluster_name}_control_plane_nodes_vcn_networking_access_policy"

  statements = [
    "Allow dynamic-group ${oci_identity_dynamic_group.openshift_control_plane_nodes.name} to manage security-lists in compartment id ${var.vcn_compartment_ocid}",
    "Allow dynamic-group ${oci_identity_dynamic_group.openshift_control_plane_nodes.name} to manage virtual-network-family in compartment id ${var.vcn_compartment_ocid}",
  ]

  defined_tags = var.defined_tags

  lifecycle {
    ignore_changes = [
      # Tenancy tag defaults (for example Oracle-Tags.CreatedBy/CreatedOn) are
      # added by OCI at creation. Without this, every apply removes them again.
      defined_tags,
    ]
  }
}

resource "oci_identity_policy" "policy_openshift_control_plane_nodes_subnet_networking" {
  count          = local.need_subnet_policy ? 1 : 0
  compartment_id = var.subnet_compartment_ocid

  description = "OpenShift control_plane nodes network access (Subnet compartment)"
  name        = "${var.cluster_name}_control_plane_nodes_subnet_networking_access_policy"

  statements = [
    "Allow dynamic-group ${oci_identity_dynamic_group.openshift_control_plane_nodes.name} to manage virtual-network-family in compartment id ${var.subnet_compartment_ocid}",
  ]

  defined_tags = var.defined_tags

  lifecycle {
    ignore_changes = [
      # Tenancy tag defaults (for example Oracle-Tags.CreatedBy/CreatedOn) are
      # added by OCI at creation. Without this, every apply removes them again.
      defined_tags,
    ]
  }
}
