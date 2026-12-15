locals {
  default_oci_driver_image = "ghcr.io/oracle/cloud-provider-oci:v1.36.0"
  is_autoscaler_bm_shape   = can(regex("^BM\\..*$", var.autoscaler_node_shape))
  cert_manager_version     = "v1.16.3"

  oci_image_sources = {
    "v1.33.1"     = "ghcr.io/oracle/cloud-provider-oci:v1.33.1"
    "v1.32.2"     = "ghcr.io/oracle/cloud-provider-oci:v1.32.2"
    "v1.34.0"     = "ghcr.io/oracle/cloud-provider-oci:v1.34.0"
    "v1.35.0"     = "ghcr.io/oracle/cloud-provider-oci:v1.35.0"
    "v1.36.0"     = "ghcr.io/oracle/cloud-provider-oci:v1.36.0"
    "v1.32.0-UHP" = "ghcr.io/dfoster-oracle/cloud-provider-oci-amd64:v1.32.0-UHP-LA"
  }

  # Images referenced by tag rather than digest. imageDigestSources in
  # install-config.yaml only redirects digest pulls, so these need an
  # ImageTagMirrorSet CR to resolve against a disconnected mirror.
  oci_driver_repo = split(":", lookup(local.oci_image_sources, var.oci_driver_version, local.default_oci_driver_image))[0]

  # Anything mirrored by tag needs an entry here, or the pull is not
  # redirected and fails in an enclave despite the image being present in the
  # mirror. Keep in step with imageset-config.yaml.
  tag_mirrored_repos = concat([local.oci_driver_repo], [
    "ghcr.io/oracle-samples/openshift-oracle-capi-autoscaling",
    "quay.io/openshift/origin-cli",
    "registry.k8s.io/sig-storage/csi-provisioner",
    "registry.k8s.io/sig-storage/csi-attacher",
    "registry.k8s.io/sig-storage/csi-resizer",
    "registry.k8s.io/sig-storage/csi-node-driver-registrar",
    "registry.k8s.io/sig-storage/csi-snapshotter",
    "registry.k8s.io/sig-storage/snapshot-controller",

    # Pulled in by the autoscaler's provider-installer Job and by the
    # cluster-autoscaler Helm chart it installs.
    "quay.io/jetstack/cert-manager-controller",
    "quay.io/jetstack/cert-manager-cainjector",
    "quay.io/jetstack/cert-manager-webhook",
    "registry.k8s.io/cluster-api/cluster-api-controller",
    "ghcr.io/oracle/cluster-api-oci-controller",
    "registry.k8s.io/autoscaling/cluster-autoscaler",

  ])

  image_tag_mirror_entries = [
    for repo in local.tag_mirrored_repos :
    "  - source: ${repo}\n    mirrors:\n    - ${var.private_registry}/${join("/", slice(split("/", repo), 1, length(split("/", repo))))}${var.mirror_source_policy != "" ? "\n    mirrorSourcePolicy: ${var.mirror_source_policy}" : ""}"
  ]

  image_tag_mirror_set = var.private_registry == "" ? "" : <<EOT
apiVersion: config.openshift.io/v1
kind: ImageTagMirrorSet
metadata:
  name: image-tag-mirror
spec:
  imageTagMirrors:
${join("\n", local.image_tag_mirror_entries)}
  EOT

  oci_pod_security_enforce_versions = {
    "v1.33.1"     = "v1.33"
    "v1.32.2"     = "v1.32"
    "v1.34.0"     = "v1.34"
    "v1.35.0"     = "v1.34"
    "v1.36.0"     = "v1.34"
    "v1.32.0-UHP" = "v1.32"
  }
  autoscaling_operator_configmap = <<EOT
# 10-autoscaling-operator-configs.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: oci-capi-operator-config
  namespace: oci-openshift-autoscaling-operator
data:
  CAPI_VERSION: "${var.capi_version}"
  CAPOCI_VERSION: "${var.capoci_version}"
  CERT_MANAGER_VERSION: "${local.cert_manager_version}"
  CAPI_PROVIDER_NAMESPACE: "oci-openshift-autoscaling-operator"
  CAPOCI_PROVIDER_NAMESPACE: "oci-openshift-autoscaling-operator"
  MANAGED_RESOURCE_NAMESPACE: "oci-openshift-autoscaling-operator"
  AUTOSCALER_NAMESPACE: "oci-openshift-autoscaling-operator"
  AUTOSCALER_DISCOVERY_NAMESPACE: "oci-openshift-autoscaling-operator"
  CSR_MACHINE_NAMESPACE: "oci-openshift-autoscaling-operator"
  API_SERVER_LOAD_BALANCER_ID: "${var.op_lb_openshift_api_lb}"
  AUTOSCALER_CPUS: "${var.autoscaler_node_ocpus}"
  AUTOSCALER_MAX_NODES: "${var.autoscaler_node_maximum_count}"
  AUTOSCALER_MEMORY: "${var.autoscaler_node_memory}"
  AUTOSCALER_MIN_NODES: "${var.autoscaler_node_minimum_count}"
  AUTOSCALER_SHAPE: "${var.autoscaler_node_shape}"
  AUTOSCALER_DEFINED_TAGS_NAMESPACE: "${local.is_autoscaler_bm_shape ? var.autoscaler_defined_tags_namespace : ""}"
  BARE_METAL_SUBNET_ID: "${local.is_autoscaler_bm_shape ? var.bare_metal_subnet_id : ""}"
  BARE_METAL_SUBNET_NAME: "${local.is_autoscaler_bm_shape ? var.bare_metal_subnet_name : ""}"
  COMPARTMENT_ID: "${var.compartment_ocid}"
  CONTROL_PLANE_ENDPOINT: "${var.op_lb_openshift_api_lb_ip_addr}"
  IMAGE_ID: "${var.autoscaler_node_image_id != null ? var.autoscaler_node_image_id : ""}"
  NETWORK_SECURITY_GROUP_ID: "${var.op_network_security_group_cluster_lb_nsg}"
  CLUSTER_NETWORK_CIDR_BLOCK: "${var.cluster_network_cidr_block}"
  SERVICE_NETWORK_CIDR_BLOCK: "${var.service_network_cidr_block}"
  OCI_REGION: "${var.region}"
  OCI_TENANCY_ID: "${var.tenancy_ocid}"
  OCI_USER_ID: ""
  OCI_USE_INSTANCE_PRINCIPAL: "true"
  SUBNET_ID: "${var.op_subnet_private_ocp}"
  OCP_SUBNET_ID: "${var.op_subnet_private_ocp}"
  OCP_SUBNET_NAME: "${var.ocp_subnet_name}"
  COMPUTE_NSG_NAME: "ComputeNSG"
  VCN_ID: "${var.op_vcn_openshift_vcn}"
EOT

  autoscaling_operator_custom_resource = <<EOT
# 13-ociclusterautoscaler.yaml
apiVersion: capi.openshift.io/v1alpha1
kind: OCIClusterAutoscaler
metadata:
  name: ociclusterautoscaler
  namespace: oci-openshift-autoscaling-operator
spec:
  autoscaling:
    imageId: "${var.autoscaler_node_image_id != null ? var.autoscaler_node_image_id : ""}"
    maxNodes: ${var.autoscaler_node_maximum_count}
    minNodes: ${var.autoscaler_node_minimum_count}
%{if var.autoscaler_pool_identifier != ""}
    poolIdentifier: "${var.autoscaler_pool_identifier}"
%{endif}
    shape: "${var.autoscaler_node_shape}"
    shapeConfig:
      cpus: ${var.autoscaler_node_ocpus}
      memory: ${var.autoscaler_node_memory}
  clusterAutoscaler:
    repositoryURL: https://kubernetes.github.io/autoscaler
    name: oci-cluster-autoscaler
    serviceAccountName: oci-cluster-autoscaler
    cloudProvider: clusterapi
    createRBAC: true
    createServiceAccount: true
EOT

  autoscaling_operator_provider_installer = <<EOT
# 12-autoscaling-operator-provider-installer.yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: oci-capi-operator-provider-installer
  namespace: oci-openshift-autoscaling-operator
spec:
  backoffLimit: 4
  ttlSecondsAfterFinished: 86400
  template:
    spec:
      restartPolicy: OnFailure
      serviceAccountName: oci-capi-operator-controller-manager
      containers:
      - name: provider-installer
        image: quay.io/openshift/origin-cli:4.20
        envFrom:
        - configMapRef:
            name: oci-capi-operator-config
        command:
        - /bin/sh
        - -ec
        - |
          echo "Installing cert-manager $${CERT_MANAGER_VERSION}"
          oc apply -f "https://github.com/cert-manager/cert-manager/releases/download/$${CERT_MANAGER_VERSION}/cert-manager.yaml"
          oc wait --for=condition=Established crd/certificates.cert-manager.io --timeout=5m
          oc rollout status deployment/cert-manager -n cert-manager --timeout=5m
          oc rollout status deployment/cert-manager-cainjector -n cert-manager --timeout=5m
          oc rollout status deployment/cert-manager-webhook -n cert-manager --timeout=5m

          echo "Installing Cluster API $${CAPI_VERSION}"
          curl -LfsS "https://github.com/kubernetes-sigs/cluster-api/releases/download/$${CAPI_VERSION}/core-components.yaml" -o /tmp/capi-core-components.yaml
          sed \
            -e 's|$${CAPI_DIAGNOSTICS_ADDRESS:=:8443}|:8443|g' \
            -e 's|$${CAPI_INSECURE_DIAGNOSTICS:=false}|false|g' \
            -e 's|$${EXP_MACHINE_POOL:=true}|true|g' \
            -e 's|$${CLUSTER_TOPOLOGY:=false}|false|g' \
            -e 's|$${EXP_RUNTIME_SDK:=false}|false|g' \
            -e 's|$${EXP_MACHINE_SET_PREFLIGHT_CHECKS:=true}|true|g' \
            -e 's|$${EXP_MACHINE_WAITFORVOLUMEDETACH_CONSIDER_VOLUMEATTACHMENTS:=true}|true|g' \
            -e 's|$${EXP_PRIORITY_QUEUE:=true}|true|g' \
            -e 's|$${EXP_RECONCILER_RATE_LIMITING:=true}|true|g' \
            -e 's|$${EXP_IN_PLACE_UPDATES:=false}|false|g' \
            -e 's|$${EXP_MACHINE_TAINT_PROPAGATION:=false}|false|g' \
            -e 's|capi-system|oci-openshift-autoscaling-operator|g' \
            -e 's|name: capi-controller-manager|name: capi-manager|g' \
            /tmp/capi-core-components.yaml | oc apply -f -
          for crd in $(oc get crd -l cluster.x-k8s.io/provider=cluster-api -o name); do
            oc annotate "$crd" service.beta.openshift.io/inject-cabundle=true --overwrite
            oc patch "$crd" --type=merge \
              -p '{"spec":{"conversion":{"webhook":{"clientConfig":{"service":{"namespace":"oci-openshift-autoscaling-operator"}}}}}}'
          done
          oc patch clusterrole capi-manager-role --type=json -p='[
            {"op":"add","path":"/rules/-","value":{"apiGroups":[""],"resources":["pods"],"verbs":["get"]}},
            {"op":"add","path":"/rules/-","value":{"apiGroups":[""],"resources":["nodes"],"verbs":["get","list","watch","patch","update"]}}
          ]'
          oc rollout status deployment/capi-manager -n oci-openshift-autoscaling-operator --timeout=10m

          echo "Creating OCIClusterAutoscaler custom resource"
          oc wait --for=condition=Established crd/ociclusterautoscalers.capi.openshift.io --timeout=5m
          cat <<'EOF' | oc apply -f -
          ${replace(trimspace(local.autoscaling_operator_custom_resource), "\n", "\n          ")}
          EOF

          echo "Waiting for CAPOCI auth configuration"
          for i in $(seq 1 120); do
            if oc get secret capoci-auth-config -n oci-openshift-autoscaling-operator >/dev/null 2>&1; then
              break
            fi
            if [ "$i" = "120" ]; then
              echo "Timed out waiting for capoci-auth-config"
              exit 1
            fi
            sleep 5
          done

          echo "Installing Cluster API Provider OCI $${CAPOCI_VERSION}"
          curl -LfsS "https://github.com/oracle/cluster-api-provider-oci/releases/download/$${CAPOCI_VERSION}/infrastructure-components.yaml" -o /tmp/capoci-infrastructure-components.yaml
          sed \
            -e 's|$${K8S_CP_LABEL:=node-role.kubernetes.io/control-plane}|node-role.kubernetes.io/control-plane|g' \
            -e 's|$${EXP_MACHINE_POOL:=true}|true|g' \
            -e 's|$${LOG_FORMAT:=text}|text|g' \
            -e 's|$${INIT_OCI_CLIENTS_ON_STARTUP:=true}|false|g' \
            -e 's|$${ENABLE_INSTANCE_METADATA_SERVICE_LOOKUP:=false}|true|g' \
            -e 's|cluster-api-provider-oci-system|oci-openshift-autoscaling-operator|g' \
            /tmp/capoci-infrastructure-components.yaml |
            awk '
              BEGIN { doc = "" }
              /^---[[:space:]]*$/ {
                if (doc !~ /kind:[[:space:]]*Secret/ || doc !~ /name:[[:space:]]*capoci-auth-config/) {
                  printf "%s---\n", doc
                }
                doc = ""
                next
              }
              { doc = doc $0 "\n" }
              END {
                if (doc != "" && (doc !~ /kind:[[:space:]]*Secret/ || doc !~ /name:[[:space:]]*capoci-auth-config/)) {
                  printf "%s", doc
                }
              }
            ' | oc apply -f -
          oc patch deployment/capoci-controller-manager -n oci-openshift-autoscaling-operator --type=merge -p '{"spec":{"template":{"spec":{"hostNetwork":true,"dnsPolicy":"ClusterFirstWithHostNet"}}}}'
          oc rollout status deployment/capoci-controller-manager -n oci-openshift-autoscaling-operator --timeout=10m
EOT

  autoscaling_operator_runtime_bundle = join("\n---\n", [
    trimspace(trimsuffix(trimspace(file("${path.module}/manifests/09-autoscaling-operator-runtime.yml")), "---")),
    trimspace(local.autoscaling_operator_configmap),
    trimspace(local.autoscaling_operator_provider_installer),
  ])

  autoscaling_operator_runtime_manifest_configmap = <<EOT
# 08-autoscaling-operator-runtime-manifest-configmap.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: oci-capi-operator-runtime-manifest
  namespace: oci-openshift-autoscaling-operator
data:
  runtime.yaml: |
    ${replace(local.autoscaling_operator_runtime_bundle, "\n", "\n    ")}
EOT

  # The Oracle-image containers verify TLS to the OCI API using their own
  # image trust store. additionalTrustBundlePolicy: Always puts the CA on the
  # node, but CRI-O does not mount the host trust store into pods, so in a
  # realm fronted by a non-commercial CA the CCM fails x509, nodes keep the
  # uninitialized taint, CNI never starts and the cluster cannot converge.
  custom_ca_enabled = var.additional_trust_bundle != ""

  # Rendered from var.additional_trust_bundle rather than relying on the
  # Cluster Network Operator to populate a labelled ConfigMap: the CCM runs
  # hostNetwork precisely because it must come up before CNI, so it cannot
  # wait on an operator. Mounted additively, so the image's own public roots
  # are kept and only this CA is added.
  # Built by joining lines rather than with a heredoc: <<- strips the common
  # leading whitespace from every line, including the ones indent() just
  # added, which silently breaks the block scalar.
  # Each entry ends with its own --- so the block terminates like the other
  # manifest locals; the next document in the bundle does not open with one.
  oci_custom_ca_configmaps = var.additional_trust_bundle == "" ? "" : join("\n", [
    for ns in ["oci-cloud-controller-manager", "oci-csi"] : join("\n", [
      "apiVersion: v1",
      "kind: ConfigMap",
      "metadata:",
      "  name: oci-custom-ca",
      "  namespace: ${ns}",
      "data:",
      "  oci-custom-ca.crt: |",
      "    ${indent(4, trimspace(var.additional_trust_bundle))}",
      "---",
    ])
  ])

  oci_ccm = templatefile("${path.module}/manifest-templates/01-oci-ccm.yml.tpl", {
    region_metadata                 = var.region_metadata
    enable_realm_specific_endpoints = var.enable_realm_specific_endpoints
    oci_image_source                = lookup(local.oci_image_sources, var.oci_driver_version, local.default_oci_driver_image)
    pod_security_enforce_version    = lookup(local.oci_pod_security_enforce_versions, var.oci_driver_version, "v1.34")
    custom_ca_enabled               = local.custom_ca_enabled
  })

  oci_csi = templatefile("${path.module}/manifest-templates/01-oci-csi.yml.tpl", {
    region_metadata                 = var.region_metadata
    oci_driver_version              = var.oci_driver_version
    oci_image_source                = lookup(local.oci_image_sources, var.oci_driver_version, local.default_oci_driver_image)
    pod_security_enforce_version    = lookup(local.oci_pod_security_enforce_versions, var.oci_driver_version, "v1.34")
    enable_realm_specific_endpoints = var.enable_realm_specific_endpoints
    custom_ca_enabled               = local.custom_ca_enabled
  })

  common_config = <<-COMMONCONFIG
    useInstancePrincipals: true
    compartment: ${var.compartment_ocid}
    vcn: ${var.op_vcn_openshift_vcn}
    loadBalancer:
      subnet1: ${var.op_apps_subnet}
      securityListManagementMode: Frontend
      securityLists: ${var.op_apps_security_list}
    rateLimiter:
      rateLimitQPSRead: 20.0
      rateLimitBucketRead: 5
      rateLimitQPSWrite: 20.0
      rateLimitBucketWrite: 5
    COMMONCONFIG

  oci_ccm_config_secret = <<EOT
# oci-ccm-04-cloud-controller-manager-config.yaml
apiVersion: v1
kind: Secret
metadata:
  creationTimestamp: null
  name: oci-cloud-controller-manager
  namespace: oci-cloud-controller-manager
stringData:
  cloud-provider.yaml: |
    useInstancePrincipals: true
    compartment: ${var.compartment_ocid}
    vcn: ${var.op_vcn_openshift_vcn}
    loadBalancer:
      subnet1: ${var.op_apps_subnet}
      securityListManagementMode: Frontend
      securityLists:
        ${var.op_apps_security_list}
    rateLimiter:
      rateLimitQPSRead: 20.0
      rateLimitBucketRead: 5
      rateLimitQPSWrite: 20.0
      rateLimitBucketWrite: 5
    tags:
      loadBalancer:
        defined:
          openshift-tags:
            openshift-resource: openshift-resource-infra
      blockVolume:
        defined:
          openshift-tags:
            openshift-resource: openshift-resource-infra
---
  EOT

  oci_csi_config_secret = <<EOT
# oci-csi-01-config.yaml
apiVersion: v1
kind: Secret
metadata:
  creationTimestamp: null
  name: oci-volume-provisioner
  namespace: oci-csi
stringData:
  config.yaml: |
    useInstancePrincipals: true
    compartment: ${var.compartment_ocid}
    vcn: ${var.op_vcn_openshift_vcn}
    loadBalancer:
      subnet1: ${var.op_apps_subnet}
      securityListManagementMode: Frontend
      securityLists:
        ${var.op_apps_security_list}
    rateLimiter:
      rateLimitQPSRead: 20.0
      rateLimitBucketRead: 5
      rateLimitQPSWrite: 20.0
      rateLimitBucketWrite: 5
    tags:
      loadBalancer:
        defined:
          openshift-tags:
            openshift-resource: openshift-resource-infra
      blockVolume:
        defined:
          openshift-tags:
            openshift-resource: openshift-resource-infra
---
  EOT

  agent_config = <<EOT
apiVersion: v1alpha1
metadata:
  name: ${var.cluster_name}
  namespace: ${var.cluster_name}
rendezvousIP: ${var.rendezvous_ip}
${var.is_disconnected_installation ? "bootArtifactsBaseURL: http://${var.webserver_private_ip}" : ""}
  EOT

  install_config = <<EOT
apiVersion: v1
metadata:
  name: ${var.cluster_name}
baseDomain: ${var.zone_dns}
networking:
  clusterNetwork:
    - cidr: ${var.cluster_network_cidr_block}
      hostPrefix: 23
  networkType: OVNKubernetes
  machineNetwork:
    - cidr: ${var.vcn_cidr}
  serviceNetwork:
    - ${var.service_network_cidr_block}
compute:
  - architecture: amd64
    hyperthreading: Enabled
    name: worker
    replicas: ${var.compute_count}
controlPlane:
  architecture: amd64
  hyperthreading: Enabled
  name: master
  replicas: ${var.control_plane_count}
platform:
  external:
    platformName: oci
    cloudControllerManager: External${trimspace(var.set_proxy ? <<-PROXY
proxy:
  httpProxy: ${var.http_proxy}
  httpsProxy: ${var.https_proxy}
  noProxy: ${var.no_proxy},${var.vcn_cidr}
PROXY
  : "")}
${var.additional_trust_bundle != "" ? "additionalTrustBundlePolicy: Always" : ""}
${var.additional_trust_bundle != "" ? "additionalTrustBundle: |\n  ${indent(2, trimspace(var.additional_trust_bundle))}" : ""}
${var.private_registry != "" ? trimspace(<<-MIRRORS
imageDigestSources:
- mirrors:
  - ${var.private_registry}/openshift/release
  source: quay.io/openshift-release-dev/ocp-v4.0-art-dev
%{if var.mirror_source_policy != ""~}
  sourcePolicy: ${var.mirror_source_policy}
%{endif~}
- mirrors:
  - ${var.private_registry}/openshift/release-images
  source: quay.io/openshift-release-dev/ocp-release
%{if var.mirror_source_policy != ""~}
  sourcePolicy: ${var.mirror_source_policy}
%{endif~}
MIRRORS
) : ""}
sshKey: '${var.public_ssh_key}'
pullSecret: '${var.redhat_pull_secret}'
  EOT

oca_yaml = <<EOT
# oci-oca-00-namespace.yaml
apiVersion: v1
kind: Namespace
metadata:
  name: oci-agent
  labels:
    "pod-security.kubernetes.io/enforce": "privileged"
    "pod-security.kubernetes.io/audit": "privileged"
    "pod-security.kubernetes.io/warn": "privileged"
    "openshift.io/run-level": "0"
---
# oci-oca-01-service-account.yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: oci-agent
  namespace: oci-agent
---
# oci-oca-02-daemon-set.yaml
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: oci-agent-ds
  namespace: oci-agent
spec:
  selector:
    matchLabels:
      name: oci-agent
  template:
    metadata:
      labels:
        name: oci-agent
    spec:
      hostNetwork: true
      serviceAccountName: oci-agent
      tolerations:
        - key: "node-role.kubernetes.io/control-plane"
          operator: "Exists"
          effect: "NoSchedule"
        - key: "node-role.kubernetes.io/master"
          operator: "Exists"
          effect: "NoSchedule"
        - key: "node.kubernetes.io/not-ready"
          operator: "Exists"
          effect: "NoSchedule"
      containers:
      - image: ${var.oca_image_pull_link}
        name: oci-agent-pod-01
        securityContext:
          privileged: true
---
  EOT
}
