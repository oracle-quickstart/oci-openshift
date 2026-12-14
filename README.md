# OpenShift on OCI (OSO)

This repository provides the tools and configuration needed to deploy and manage Red Hat OpenShift Container Platform clusters on Oracle Cloud Infrastructure (OCI). It includes:

* [Terraform stacks](/terraform-stacks/README.md) for provisioning the required OCI infrastructure.
* OpenShift and Kubernetes [manifest files](/custom_manifests/README.md) for installing and configuring clusters.

## Version Compatibility

Select the OCI Cloud Controller Manager (CCM) and Container Storage Interface (CSI) driver version that matches the Kubernetes minor version used by your OpenShift release.

| OpenShift version | Kubernetes version | OCI CCM / CSI selection (`oci_driver_version`) | Stack information |
| --- | --- | --- | --- |
| 5.0 | 1.36 | `v1.36.0` | Planned stack target; OpenShift mapping requires confirmation against the final Red Hat release notes. |
| 4.22 | 1.35 | `v1.35.0` | Kubernetes version confirmed in the [Red Hat 4.22 release notes](https://docs.redhat.com/en/documentation/openshift_container_platform/4.22/html-single/release_notes/index). |
| 4.21 | 1.34 | `v1.34.0` | Kubernetes version confirmed in the [Red Hat 4.21 release notes](https://docs.redhat.com/en/documentation/openshift_container_platform/4.21/html/release_notes/ocp-4-21-release-notes). |

OpenShift 4.x releases use different Kubernetes versions; the Kubernetes 1.35 mapping applies specifically to OpenShift 4.22. The OpenShift 5.0 row records the planned stack mapping, not a verified release or tested deployment. Driver selection follows the minor-version alignment in the [upstream OCI CCM compatibility matrix](https://github.com/oracle/oci-cloud-controller-manager#compatibility-matrix).

In the `create-cluster` stack, set **OCI CCM and CSI Driver Version** in OCI Resource Manager, or set `oci_driver_version` in Terraform. The available selections are `v1.36.0` (default), `v1.35.0`, and `v1.34.0`. Select the matching version explicitly for Kubernetes 1.35 or 1.34 clusters; the stack does not detect the OpenShift version from the installation image. This setting controls both CCM and CSI in the `dynamic_custom_manifest` output.

## Provider versions

The Terraform stacks require Oracle Cloud Infrastructure provider versions `>= 6.12.0, < 10.0.0`. Each root stack commits a dependency lock file, currently pinning `oracle/oci` 9.16.0; version 9.15.0 is the most recently tested version. To update a stack's providers and checksums, run `terraform init -upgrade`, then:

```shell
terraform providers lock \
  -platform=linux_amd64 \
  -platform=linux_arm64 \
  -platform=darwin_amd64 \
  -platform=darwin_arm64
```

## Overview

Installing OpenShift clusters on OCI involves two main stages:

**1. Provisioning Infrastructure**

Before installing OpenShift clusters, you must set up the required OCI infrastructure including Virtual Cloud Networks (VCNs), public and private subnets, compute instances (control plane and worker nodes), load balancers, IAM policies, and object storage buckets. You can provision infrastructure in two ways:

* **Using Terraform:** Create OCI resources using the Terraform stack provided in this repo or available via the OCI Console. This method is recommended for connected environments.

* **Manual Provisioning:** Manually create the resources using OCI Console and CLI. Use this method for disconnected or air-gapped environments, or if you can't use the OCI-provided Terraform due to policy restrictions.

**2. Installing and Configuring Cluster**

Deploying an OpenShift cluster on OCI combines actions performed in the Red Hat Hybrid Cloud Console and the OCI Console. You can install and configure OpenShift clusters on OCI using either the Red Hat's **Assisted Installer** or **Agent-based Installer**.


### Pre-Installation

Before you begin, ensure you have:

- A Red Hat account and access to either the Assisted Installer or the Agent-based Installer.
- An OCI account with the required permissions to create and manage resources.
- An internet domain to serve the OpenShift Container Platform console that runs on cluster resources in OCI.
- An SSH key pair for cluster installation.
- A pull secret provided from the Red Hat Hybrid Cloud Console. See [Using image pull secrets](https://docs.redhat.com/en/documentation/openshift_container_platform/4.17/html/images/managing-images#using-image-pull-secrets) in the Red Hat documentation for details.
- *(Optional)* A dedicated compartment for the cluster resources. You can also use an existing compartment.
- *(Optional)* An Object Storage bucket to store the discovery ISO image. You can also use an existing bucket.
- Access to the required configuration files, including the [custom manifests](https://github.com/oracle-quickstart/oci-openshift/tree/main/custom_manifests) and [terraform stacks](https://github.com/oracle-quickstart/oci-openshift/tree/main/terraform-stacks).

⚠️ **Important**: Resource attribution tags are mandatory for OpenShift on OCI.

Before creating the cluster, ensure the required resource attribution tags already exist. If they do not exist yet, run the [create-attribution-tags](https://github.com/oracle-quickstart/oci-openshift/tree/main/terraform-stacks/create-resource-attribution-tags) stack first. You typically do this for the first cluster deployment in a tenancy or environment. After the tags exist, later cluster deployments can reuse them.

These tags are not optional. The tagging-controller ensures the required OpenShift resource attribution tags exist on the OCI resources used by the cluster, including the instances that run OpenShift on OCI. If the tag namespace or defined tag is missing, or if the cluster does not have permission to use that tag namespace, the OpenShift cluster will fail to bootstrap.

The required resource attribution tag structure is:

```json
{"openshift-tags": {"openshift-resource": "openshift-resource-infra"}}
```

Customers must also ensure that the OpenShift cluster can access the compartment that owns the resource attribution tags. When the cluster uses OCI instance principals, the control plane dynamic group must be allowed to use the tag namespace in the compartment where the resource attribution tags are defined.

Example:

1. The resource attribution tags exist in compartment `ocid.id.aaaa`.
2. The cluster runs with instance principals and uses the dynamic group `openshift_control_plane_nodes`.
3. Add a policy that allows that dynamic group to use tag namespaces in the compartment that owns the tags.

```text
Allow dynamic-group openshift_control_plane_nodes to use tag-namespaces in compartment id ocid.id.aaaa
```

Before creating the cluster, verify both of the following:

- The `openshift-tags` tag namespace and the `openshift-resource=openshift-resource-infra` defined tag already exist.
- The cluster's instance principal dynamic group has permission to use tag namespaces in the compartment that contains those tags.

### Install OpenShift Clusters on OCI

Follow the installation instructions for your preferred method:

- [**Assisted Installer**](https://docs.oracle.com/en-us/iaas/Content/openshift-on-oci/installing-assisted.htm): An automated installation method using the Red Hat Assisted Installer for connected environments.
- [**Agent-based Installer**](https://docs.oracle.com/en-us/iaas/Content/openshift-on-oci/agent-installer.htm): An advanced installation method that requires you to provision the infrastructure in one of the two ways:
  - [**Terraform Provisioning**](https://docs.oracle.com/en-us/iaas/Content/openshift-on-oci/agent-installer-using-stack.htm) - For connected environments.
  - [**Manual Provisioning**](https://docs.oracle.com/en-us/iaas/Content/openshift-on-oci/installing-agent.htm) - For disconnected or air-gapped environments.

### Post-Installation

 Verify that your cluster is installed and running smoothly. For instructions see the following Red Hat documentation:

 - [Verifying successful cluster installation for Assisted Installer](https://docs.redhat.com/en/documentation/openshift_container_platform/4.17/html/installing_on_oci/installing-oci-assisted-installer#verifying-cluster-install-ai-oci_installing-oci-assisted-installer)
 - [Verifying successful cluster installation for Agent-based Installer](https://docs.redhat.com/en/documentation/openshift_container_platform/4.17/html/installing_on_oci/installing-oci-assisted-installer#verifying-cluster-install-ai-oci_installing-oci-assisted-installer)


## Additional Documentation
**Oracle Documentation**
- [Overview of OpenShift Container Platform on OCI](https://docs.oracle.com/en-us/iaas/Content/openshift-on-oci/overview.htm)

**Red Hat Documentation**
- [Installing a cluster on Oracle Cloud Infrastructure (OCI) by using the Assisted Installer](https://docs.openshift.com/container-platform/latest/installing/installing_oci/installing-oci-assisted-installer.html)
- [Installing a cluster on Oracle Cloud Infrastructure (OCI) by using the Agent-based Installer](https://docs.openshift.com/container-platform/latest/installing/installing_oci/installing-oci-agent-based-installer.html)

## Contributing

This project welcomes contributions from the community. Before submitting a pull request, please [review our contribution guide](./CONTRIBUTING.md)

## Security

Please consult the [security guide](./SECURITY.md) for our responsible security vulnerability disclosure process

## License

Copyright (c) 2022 Oracle and/or its affiliates.

Released under the Universal Permissive License v1.0 as shown at
<https://oss.oracle.com/licenses/upl/>.
