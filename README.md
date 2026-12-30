# HCL Universal Orchestrator

## Introduction
HCL Universal Orchestrator is a cloud-native process orchestrator and requires to be deployed on a Kubernetes platform, either on a public or a private cloud infrastructure. A cloud deployment ensures access anytime anywhere and is a fast and efficient way to get up and running quickly. It also simplifies maintenance, lowers costs, provides rapid upscale and downscale, minimizes IT requirements and physical on-premises data storage.

As more and more organizations move their critical applications to the cloud, there is an increasing demand for solutions and services that help them easily migrate and manage their cloud environment.

To respond to the growing request to make automation opportunities more accessible, HCL Universal Orchestrator containers can be deployed into the following supported third-party cloud provider infrastructures:

- ![Amazon EKS](images/tagawseks.png "Amazon EKS") Amazon Web Services (AWS) Elastic Kubernetes Service (EKS)
- ![Microsoft Azure](images/tagmsa.png "Microsoft Azure") Microsoft&reg; Azure Kubernetes Service (AKS)
- ![Google GKE](images/taggke.png "Google GKE") Google Kubernetes Engine (GKE)
- ![OpenShift](images/tagOpenShift.png "OpenShift") OpenShift (OCP)

HCL Universal Orchestrator is a complete, modern solution to orchestrate calendar-based and event-driven tasks, business and IT processes. It enables organizations to gain complete visibility and control over attended or unattended workflows. From a single point of control, it supports multiple platforms and provides advanced integration with enterprise applications including ERP, Business Analytics, File Transfer, Big Data, and Cloud applications.

For more information about HCL Universal Orchestrator, see the product documentation library in [HCL Universal Orchestrator documentation](https://help.hcl-software.com/UnO/ContinuousDelivery/index.html).

## Details

All microservices and the UnO Console are installed.

To achieve high availability in an HCL Universal Orchestrator environment, the minimum base configuration is composed of 2 replicas of all microservices.

HCL Universal Orchestrator can be deployed across a single cluster, but you can add multiple instances of the product microservices by using a different namespace in the cluster. The product microservices can run in multiple failure zones in a single cluster.

 
## Supported Platforms

- ![Amazon EKS](images/tagawseks.png "Amazon EKS") Amazon Elastic Kubernetes Service (EKS) on amd64: 64-bit Intel/AMD x86
- ![Microsoft Azure](images/tagmsa.png "Microsoft Azure") Azure Kubernetes Service (AKS) on amd64: 64-bit Intel/AMD x86
- ![Google GKE](images/taggke.png "Google GKE") Google Kubernetes Engine (GKE) on amd64: 64-bit Intel/AMD x86
- ![OpenShift](images/tagOpenShift.png "OpenShift") OpenShift (OCP)
- Any Kubernetes platform from V1.29 and above

HCL Universal Orchestrator supports all the platforms supported by the runtime provider of your choice.

### OpenShift support

You can deploy HCL Universal Orchestrator on OpenShift by following the instructions in this documentation and using Helm charts.

For a successful deployment on OCP, you must configure specific parameters in the `values.yaml` file using the URL assigned to the route exposing the API gateway.

**1. Configure authentication:**
By default, the value for the `apiHostname` parameter is set to `gateway`. Update it to ensure smooth operation within the OCP environment.

**2. Optional - Configure endpoint for external AI agents:**
To ensure the console correctly generates connection links for external agents (such as the MCP AI agent), you must explicitly define the gateway endpoint.

Update your `values.yaml` as follows:


    authentication:
      # apiHostname specifies the api gateway hostname and is used only when ingress.enabled is set to false.
      apiHostname: "Gateway_URL"

    uno:
      config:
        endpoint:
          # gateway specifies the OpenShift Route assigned to the API gateway.
          # This is required for generating correct links for external AI agents.
          gateway: "https://Gateway_URL"

Where Gateway_URL stands for the fully qualified URL assigned to the route exposing the API gateway (e.g., my-uno-gateway.apps.cluster.domain.com).
This ensures smooth operation within the OCP environment and facilitates communication with the gateway via its externally accessible address.

## Accessing the container images

You can access the HCL Universal Orchestrator chart and container images from the Entitled Registry. See [Create the secret](#creating-the-secret) for more information about accessing the registry. The images are as follows:

Core:

 - hcl-uno-automation-plugins
 - hcl-uno-agent
 - hcl-uno-agentmanager
 - hcl-uno-audit
 - hcl-uno-chart
 - hcl-uno-console
 - hcl-uno-eventmanager
 - hcl-uno-executor
 - hcl-uno-external-pod
 - hcl-uno-gateway
 - hcl-uno-genai
 - hcl-uno-iaa
 - hcl-uno-notification
 - hcl-uno-orchestrator
 - hcl-uno-scheduler
 - hcl-uno-storage
 - hcl-uno-tenantmanager
 - hcl-uno-timer
 - hcl-uno-toolbox


HCL Universal Orchestrator Agentic AI Builder:

 - hcl-agentic-ams
 - hcl-agentic-runner
 - hcl-agentic-cm

HCL Universal Orchestrator Agentic Fabric:

- hcl-fabric-ai-gateway
- hcl-fabric-eval-service
- hcl-fabric-frontend-bff
- hcl-fabric-guardrail
- hcl-fabric-memory
- hcl-fabric-policy-manager

## Prerequisites
Before you begin the deployment process, ensure your environment meets the following prerequisites:

**Mandatory**
 - Kubectl v 1.34 or later
 - Kubernetes cluster v 1.32 or later
 - Helm v 3.19 or later
 - Messaging system: Apache Kafka v 3.9 or later OR Redpanda v 25.3 or later 
 - Database: MongoDB v 8 OR Azure DocumentDB (formerly known as Azure Cosmos DB for MongoDB vCore) OR AWS DocumentDB v 5 (Note: Support for the DocumentDB platform is strictly limited to Instance-based clusters only)
 - Enablement of an OIDC provider.

**For Agentic AI Builder**
 - Valkey (Redis-compatible): Used as the in-memory data store. Acts as a drop-in replacement for Redis.
 - Percona pgvector: Serves as the primary relational database for storing application data. This prerequisite is optional. The `global.postgres.usePercona` parameter enables the automatic installation of the database. By default, the `global.postgres.usePercona` parameter is set to true. For more information, see [Installing Required Dependencies (Valkey and PostgreSQL)](https://help.hcl-software.com/UnO/ContinuousDelivery/UnO%20Agentic%20AI%20Builder/agenticai__installation213.html).

**For Agentic Fabric**

 - Additional cluster capacity: Ensure sufficient spare CPU, memory, and storage are available in addition to base HCL Universal Orchestrator requirements (6–8 GB RAM, 4 CPU cores, and 20 GB storage without Langfuse; or 12 GB RAM, 6 CPU cores, and 60–120 GB storage with Langfuse enabled). 
 - No MongoDB or migration dependency: Agentic Fabric is a stand-alone component that does not use MongoDB and does not require database migrations.

   For complete prerequisite and installation details, see the [HCL UnO Agentic Fabric Installation Guide](https://help.hcl-software.com/UnO/ContinuousDelivery/AgenticFabric/installation.html).

**Strongly recommended**
 - Jetstack cert-manager

  We strongly recommend the use of a cert-manager as it automatically generates and updates the required certificates. You can choose not to use it, in which case you need to:
         
   - Create your own custom certificates
   - Insert the certificates inside the correct Kubernetes secrets
   - Make sure that the names of the Kubernetes secrets match the names specified in the `values.yaml`deployment file

 - Using a private image registry
  Hosting HCL Universal Orchestrator images in an internal registry ensures complete control over image management, without depending on external network connectivity.
  To use your own registry, complete the following steps before you deploy Universal Orchestrator:
  1. **Pull the images**: Download all HCL Universal Orchestrator microservice images from the registry.
  2. **Push to your own registry**: Upload the downloaded images to your internal image registry.
  3. **Update the configuration**: Modify the **values.yaml** file to update the repository paths. Ensure that the image pointers refer to your private registry instead of the HCL Universal Orchestrator registry.

**Optional**
-   Grafana and Prometheus for monitoring dashboard

The following are prerequisites specific to each supported cloud provider:

![Amazon EKS](images/tagawseks.png "Amazon EKS") 
- Amazon Kubernetes Service (EKS) installed and running
- AWS CLI (AWS command line)

![Microsoft Azure](images/tagmsa.png "Microsoft Azure") 
- Azure Kubernetes Service (AKS) installed and running
- azcli (Azure command line)

![Google GKE](images/taggke.png "Google GKE") 
- Google Kubernetes Engine (GKE) installed and running
- gcloud SDK (Google command line)


### Resources required
  
 The following resources correspond to the default values required to manage a production environment. These numbers might vary depending on the environment.
 
| Component | Container resource limit | Container resource request |
|--|--|--|
|**uno-orchestrator microservice**  | CPU: 2, Memory: 1 GB  |CPU: 0.3, Memory: 0.5 GB|
|**Each remaining microservice**  | CPU: 2, Memory: 1 GB  |CPU: 0.3, Memory: 0.5 GB  |
|**AIPilot-core** | CPU : 1, Memory: 2.5GB | CPU 0.5, Memory: 2GB
|**AIPilot-action**| CPU: 0.3, Memory: 0.3GB | CPU: 0.1, Memory: 0.2GB
|**AIPilot-nlg**| CPU: 0.3, Memory: 0.5GB | CPU: 0.1, Memory: 0.3GB
|**AIPilot-rag**| CPU: 0.8, Memory: 1Gi | CPU: 0.2 , Memory: 0.2Gi
|**agentic-ams** | CPU : 1, Memory: 250 Mi | CPU 300m, Memory: 500Mi
|**agentic-runner** | CPU : 1, Memory: 250 Mi | CPU 300m, Memory: 500Mi
|**agentic-cm** | CPU : 1, Memory: 250 Mi | CPU 300m, Memory: 500Mi
|**Agentic Fabric (without Langfuse / Core)** | CPU : 4, Memory: 8 GB | CPU 1.6, Memory: 3.5 GB
|**Agentic Fabric (with Langfuse enabled)** | CPU : 6, Memory: 12 GB | CPU 1.9, Memory: 6.1 GB

**Notes:** 
- At idle, `agntcy-apiserver` alone uses approximately 1–1.5 CPU cores (total idle footprint is ~3.5 GB RAM / 1.2–1.6 cores without Langfuse, and ~6.1 GB RAM / 1.6–1.9 cores with Langfuse).
- No disk space is required for the microservices, however, at least 100 GB are recommended for Kafka and 100 GB for MongoDB. Requirements vary depending on your workload.

### Upgrade & Rollback

1. **Pre-upgrade check:** Verify available cluster CPU, memory, and storage against the [Resources required](#resources-required) table.
   Confirm the current release with `helm list -A` command, and back up your `values.yaml` file.
3. **Upgrade:**
   ```
   helm upgrade <release> ./hcl-uno-chart -f values.yaml -n <namespace>
## Deploying

Deploying and configuring HCL Universal Orchestrator involves the following high-level steps:

1. [Creating the Namespace](#creating-the-namespace)
2. [Creating a Kubernetes Secret](#creating-the-secret) by accessing the entitled registry to store an entitlement key for the HCL Universal Orchestrator offering on your cluster. 
3. [Deploying the product components](#deploying-the-product-components)
4. [Configuring optional product components](#configuring-optional-product-components)
5. [Verifying the deployment](#verifying-the-deployment)


### Creating the Namespace

To create the namespace, run the following command:

        kubectl create namespace <uno_namespace>
	

### Creating the Secret 

If you already have a license, then you can proceed to obtain your entitlement key. To learn more about acquiring an HCL Universal Orchestrator license, contact HWAinfo@hcl.com. 

Obtain your entitlement key and store it on your cluster by creating a [Kubernetes Secret](https://kubernetes.io/docs/concepts/configuration/secret/). Using a Kubernetes secret allows you to securely store the key on your cluster and access the registry to download the chart and product images. 

1. Access the entitled registry.  Contact your HCL sales representative for the login details required to access the HCL Entitled Registry.
2. To create a pull secret for your entitlement key that enables access to the entitled registry, run the following command:

         kubectl create secret docker-registry -n <uno_namespace> sa-<uno_namespace> --docker-server=<registry_server> --docker-username=<user_name> --docker-password=<password>
	   
	where,
	* <uno_namespace> represents the namespace where the product components are installed
	* <registry_server> is `hclcr.io`
	* <user_name> is the user name provided by your HCL representative
	* \<password> is the entitled key copied from the entitled registry `<api_key>`


### Deploying the product components		

Before starting to deploy the product components, make sure that all the [prerequisites](#prerequisites) are met. The username to log in the HCL Entitled Registry is the same username used to login into https://hclcr.io/harbor/projects, and the password is the HCL Entitled Registry CLI secret that can be found in the User Profile.

To deploy HCL Universal Orchestrator, perform the following steps:

1. Log into the registry:
 
        helm registry login hclcr.io  
   
2. Pull the Helm chart:

        helm pull oci://hclcr.io/uno/hcl-uno-chart
	
**Note:** If you want to download a specific version of the chart use the `--version` option in the `helm pull` command.
	
3. Customize the deployment.

   Configure each product component by adjusting the values in the **values.yaml** file. The **values.yaml** file contains a detailed explanation for each parameter.

- Accepting the license agreement

The license parameter determines whether the license agreement is accepted or not. Supported values are `accept` and `not accepted`. To accept the license agreement, set the value as:

    global.license: accept


If you plan to use GenAI features, you must also configure your MHS (My HCL Software) license details in the `values.yaml` file:

	license:
      # Url of MHS license server
      licenseServerUrl: https://api.hcltechsw.com
      # Key of Deployment on MHS license server
      licenseServerKey: <your_mhs_license_server_key>


- Configuring the database section in the values.yaml file

The values of the following parameters are placeholders used as an example. When assigning values to these parameters in your values.yaml file, make sure that they reflect the values used in your specific database deployment configuration.

For a standard MongoDB deployment:

    uno.database.url: mongodb://hcl-uno-db-mongodb.db.svc.cluster.local:27017
    uno.database.type: mongodb
    uno.database.databaseName: uno
    uno.database.username: mongouser
    uno.database.password: mongopassword
    uno.database.tls: false
    uno.database.tlsInsecure: false

For an AWS DocumentDB (Instance-based cluster) deployment: If you are deploying on AWS and using DocumentDB, you must use the specific connection URL format provided on the DocumentDB connectivity page.

    uno.database.url: mongodb://<insert_your_user>:<insertYourPassword>@docdb-uno.cluster.docdb.amazonaws.com:<your_port>/?tls=true&tlsCAFile=global-bundle.pem&replicaSet=rs0&readPreference=secondaryPreferred&retryWrites=false
    uno.database.type: mongodb
    uno.database.databaseName: uno

   Important: Because the DocumentDB connection URL requires TLS (tls=true) and references a certificate file (tlsCAFile=global-bundle.pem), you must download the global-bundle.pem file from the DocumentDB connectivity page and create a Kubernetes secret in your namespace containing this certificate before deploying the chart.

- Configuring the kafka section in the values.yaml file

The values of the following parameters are placeholders used as an example. When assigning values to these parameters in your values.yaml file, make sure that they reflect the values used in the kafka deployment configuration.

    uno.kafka.url: hcl-uno-kafka-0.kafka-headless.kafka.svc.cluster.local:9092
    uno.kafka.username: kafkauser
    uno.kafka.password: kafkapassword
    uno.kafka.tls: false
    uno.kafka.saslMechanism: PLAIN
    uno.kafka.jaasConfig: org.apache.kafka.common.security.plain.PlainLoginModule required username="my-username" password="my-password";
    uno.kafka.securityProtocol: SASL_PLAINTEXT
    uno.kafka.tlsInsecure: false
    uno.kafka.kerberosServiceName: kerberosservicenameexample
    uno.kafka.topicReplicas: 1

- Configuring the authentication.oidc section in the **values.yaml** file

You can enable an OIDC user registry by configuring the **values.yaml** deployment file as follows:

    uno.authentication.oidc.enabled: true

The values of the following parameters are placeholders used as an example. When assigning values to these parameters in your values.yaml file, make sure that they reflect the values used in the OIDC deployment configuration.

    uno.authentication.oidc.server: https://unokeycloak.k8s.uat.uno/realms/uno
    uno.authentication.oidc.clientId: uno-service
    uno.authentication.oidc.credentialSecret: put_oidc_secret_here
    uno.authentication.oidc.tlsVerification: required

**Note**: Some OIDC providers prohibit wildcards in redirect URIs, which causes authentication to route through a fixed path (`/oidc-callback` by default) to safely support direct deep links. To use a custom path, configure the **uno.authentication.oidc.redirectPath** attribute in the **values.yaml** file.

- Configuring the networking in the **values.yaml** file

  The HCL Universal Orchestrator server and console can use two different ways to route external traffic into the Kubernetes Service cluster:

* **Ingress** and OpenShift **routes** services that manage external access to the services in the cluster.

  To configure an ingress control for the microservices, set the following parameters in the **values.yaml** file:

      uno.ingress.ingressClassName: nginx
      uno.ingress.baseDomainName: .k8s.uat.uno

  If you are using OpenShift routes, set the following parameter in the **values.yaml** file to false:

      uno.ingress.enabled: false


  To customize the Ingress, add annotations by editing the following parameter in the **values.yaml** file:

      uno.ingress.annotations.xxxxxxxxx: yyyyyyyyy

  For example: 

      uno.ingress.annotations.nginx.ingress.kubernetes.io/client-header-buffer-size: 8k

  
  To make sure HCL Universal Orchestrator trusts the external components used for the environment deployment, you must assign the certificate values of the external components as secrets for the following parameters:

    uno.config.certificates.additionalCASecrets: certificatesecret

4. Deploy the instance by running the following command: 

        helm install -f values.yaml <uno_release_name> <repo_name>/hcl-uno-chart -n <uno_namespace>

 where 
   <uno_release_name> is the deployment name of the instance.
   
**TIP:** Use a short name or acronym when specifying this value to ensure it is readable.

**Note:** If the system restarts or behaves unexpectedly, check the logs to identify the cause. Follow the recovery steps for that specific event to restore the system.

The following are some useful Helm commands:

* To list all of the Repo releases: 

        helm list -A
	
* To update the Helm release:

        helm upgrade <uno_release_name> <repo_name>/hcl-uno-chart -f values.yaml -n <uno_namespace>
	
* To delete the Helm release: 

        helm uninstall <uno_release_name> -n <uno_namespace>


### Configuring optional product components

**Multitenancy**

Multitenancy is a new architecture that enables a single HCL Universal Orchestrator instance to serve multiple, independent tenants. Each tenant operates with its own data, configuration, and user permissions, ensuring strict separation and security.

Multitenancy must be configured by editing the **values.yaml** file. The multitenant configuration enables the deployment of the `hcl-uno-tenantmanager` microservice.

Follow the steps below to enable and set up a multitenant environment on HCL Universal Orchestrator:

 1. Open the **values.yaml** file and go to the `uno.config.multitenant` section.

 2. Enable multitenancy by setting the `uno.config.multitenant.enabled` parameter to `true`.

 3. Define the tenant administrators by editing the `uno.config.multitenant.admins`. You have three options to specify tenant administrators:
  
   - **userIds**: Authorize as administrators specific user IDs.
   - **groupIDs**: Authorize as administrators an entire group of IDs.
   - **userIdFilters**: Authorize as administrators every user that has a specific email domain.

 4. Edit all the optional parameters of the `uno.config.multitenant` section according to your needs.

    **Note**: Customize `multitenant.commonTenantDatabaseName` and `multitenant.tenantDbPrefix` to align with your organization's naming standards before 		deploying.

 5. Optionally, in the `uno.config.multitenant.tenantManagerIngressCertIssuer` parameter, enter the secret name of the issuer of the certificate that you want to use.

 6. After the deployment, you can create a tenant by accessing the URL exposed by the `hcl-uno-tenantmanager` microservice.

Your multitenant environment is ready.

**Email notifications**

To enable e-mail notifications, edit the **values.yaml** file to set the `uno.mail.enabled` parameter to `true`, and then specify the required Simple Mail Transfer Protocol (SMTP) configuration parameters and credentials. 

Email notifications are sent from a default sender, which is configured using the `config.mail.from` parameter of the **values.yaml** file. The parameter contains an email address, and it can optionally contain a display name in the following format:

      config.mail.from = DisplayName <email@address.com>
      
For example:

      config.mail.from = John <noreply@uno.com>

In this case, the recipient receives emails originating from John with the sending address noreply@uno.com.

On multitenant environments, you can edit the display name used for email notifications by editing the `uno.config.multitenant.eMailSender` parameter. 

**AI Agents**

You can create an AI agent using three different agent types: External MCP, Basic, and Agentic AI Builder. For more information, see [Managing agent types in the AI agent
](https://help.hcl-software.com/UnO/ContinuousDelivery/Orchestrating/to_manage_agent_types.html).

**Generative workflows and knowledge base**

You can enable the generative features by setting the following parameter in the **values.yaml** file of the Helm chart to true:

    uno.config.genai.enabled: true

⚠️ **Prerequisite Note:** To use the GenAI model, you **must** specify your MHS (My HCL Software) license parameters in the `values.yaml` file. If these parameters are omitted, the GenAI model does not function.

Add your MHS details to your `values.yaml` configuration:

	license:
  	  # Url of MHS license server
      licenseServerUrl: [https://api.hcltechsw.com](https://api.hcltechsw.com)                            
	  # Key of Deployment on MHS license server
      licenseServerKey: "<your_mhs_license_server_key>"
 


**Webhook payload limits**

To prevent oversized payloads from disrupting API gateway availability, a maximum request body limit is enforced at the gateway entry point. 

By default, the maximum webhook payload size is capped at **700 KB** (716,800 bytes). If an incoming request exceeds this limit, the gateway rejects it immediately with an **HTTP 413 Payload Too Large** status code and a clean, sanitized JSON error.

Although this parameter is not explicitly defined in the default `values.yaml` file, you can customize this limit by appending the following configuration to your custom override deployment file:

	uno:
     config:
       webhook:
         # Specifies the maximum size of a webhook request body in bytes.
         # Default: 716800 (700 KB)
         max-size.bytes: 716800

⚠️**Important**: This limit is strictly dependent on your Kafka configuration. The maximum request body size for webhooks is capped at 95% of the maximum byte size permitted for Kafka messages. Ensure that the value of webhook.max-size.bytes does not exceed the maximum message size (max.request.size) permitted by your Kafka broker.


  
**Agentic AI Builder**

You can enable AgenticBuilder by configuring the **values.yaml** file as follows: 
		
		global.enableAgenticAIBuilder: true
  
**Agentic Fabric**

You can enable Agentic Fabric by configuring the **values.yaml** file as follows:

		global.enableAgenticFabric: true

**Session timeout**

After a period of inactivity on the UI, users are automatically logged out. You can change the session timeout value, which is set by default to 30 minutes, by modifying the following parameter in the **values.yaml** file of the Helm chart:

    uno.config.console.sessionTimeoutMinutes: 30

**Log out option**

To enable the log out option, set the following parameter in the **values.yaml** file of the Helm chart to true:

     uno.config.console.enableLogout: true

**Justifications**

The administrator can enable justifications so that users are prompted to provide information when saving or performing changes to items in the environment. To enable justifications, set the following parameter in the **values.yaml** file of the Helm chart to true:

    uno.config.engine.justificationEnabled: true

You can configure different justification levels by setting the related parameters in the values.yaml file of the Helm chart as follows:

     uno.config.engine.justificationCategoryRequired: true
     uno.config.engine.justificationTicketNumberRequire: true
     uno.config.engine.justificationDescriptionRequired: true

For more information about justifications, see [Keeping track of changes in your environment](https://help.hcl-software.com/UnO/ContinuousDelivery/Deployment/justifications.html).

**Encryption**

You can configure the password or key to encrypt data, such as passwords, agent database, and kafka messages by configuring the **values.yaml** file as follows: 
		
    uno.config.encryption.key: yourpassword

**Administrative user customization**

You can change the name of the default administrative user modifying the parameter in the **values.yaml** file of the Helm chart:

     uno.authentication.adminName: wauser


Check the **values.yaml** file for more customization options.


### Verifying container images with Cosign

Use Cosign to verify the image signature. The supported versions are 3.x (3.0.0 or later) and 1.x (1.13.0 or later).  
To verify the signature, run the following command:  

`cosign verify --key HCL_Universal_Orchestrator_key.pub image-name:release-version` 

  
Where:  

-   `--key HCL_Universal_Orchestrator_key.pub` is the public key provided.  
    
-   `image-name` is the name of the image.  
    
-   `release-version` is the release version target.  
    

  
This is an output example:  
  
```
cosign verify --key HCL_Universal_Orchestrator_key.pub hclcr.io/uno/hcl-uno-audit:2.1.5.0  
  
Verification for hclcr.io/uno/hcl-uno-audit:2.1.5.0 --  
The following checks were performed on each of these signatures:  
- The cosign claims were validated  
- The signatures were verified against the specified public key  
  
[{"critical":{"identity":{"docker-reference":"hclcr.io/uno/hcl-uno-audit"},"image":{"docker-manifest-digest":"sha256:310ef58ca404429fecb5ebd4b21dc16635de14d84127070a496d7f3313945b9d"},"type":"cosign container image signature"},"optional":null}]
```


### Security and verification for OCLI and UnO agent binaries 

To ensure the integrity and authenticity of the downloaded files, we use GPG (GNU Privacy Guard) and RPM  encryptions. You must have either the GPG tool or RPM tool installed in your system to decrypt and verify the files.

The Orchestration CLI and HCL UnO agent packages are signed with our private key. A corresponding .asc signature file accompanies the downloadable file. You can extract the file and use the public key to decrypt and verify the files.

Method 1: Using GPG (Generic File Verification) for .gpg files
 1.  Import the HCL Universal Orchestrator public key using the following command:

    ```bash
    gpg --import path-to-gpg-public-key
    ```

    A successful import generates an output similar to the following:

    ```
    gpg: /root/.gnupg/trustdb.gpg: trustdb created
    gpg: key 1E4A814A2159AC84: public key "HCL America Inc." imported
    gpg: Total number processed: 1
    gpg:                 imported: 1
    ```

 2.  Verify the OCLI file's signature using the following command:

    ```bash
    gpg --verify path-to-OCLI-file
    ```

    A successful verification produces an output similar to the following:

    ```
    gpg: Signature made Tue Jan 14 16:24:39 2025 CET
    gpg:                using RSA key 1E4A814A2159AC84
    gpg: Good signature from "HCL America Inc." [unknown]
    gpg: WARNING: This key is not certified with a trusted signature!
    gpg:         There is no indication that the signature belongs to the owner.
    Primary key fingerprint: A2E5 F8D8 6EB5 1D05 BD14 EFA2 1E4A 814A 2159 AC84
    ```

    The warning about the uncertified signature can be safely ignored if the fingerprint matches the expected value.

For more information on verifying a file with gpg keys, see [GnuPG documentation](https://www.gnupg.org/gph/en/manual.html). 

Method 2: Using RPM (System Package Verification) for .rpm files
 1. Import the HCL Universal Orchestrator public key
 
    ```bash
    sudo rpm --import <path-to-gpg-public-key>
    ```
 2. Verify the OCLI file's signature using the following command:
 
    ```bash
    rpm -K <path-to-OCLI-file>
    ```
When you decrypt the files with the public key and if the signature is valid, you can see a message indicating the file is correctly signed and the key ID matches with the public key. If the signature is invalid, you can see an error message, means the file is corrupted. 

By verifying the file, you can ensure that it is not tampered during the download and can confirm the file is genuinely valid. You can download the public key from [here](https://github.com/HCL-TECH-SOFTWARE/hcl-universal-orchestrator-chart/blob/main/HCL_Universal_Orchestrator_public_key.gpg).


### Verifying the deployment 

After the deployment procedure is complete, you can validate the deployment to ensure that everything is working. 

To manually verify that the deployment has successfully completed, perform the following check:
 
Run the following command to verify the pods installed in the <uno_namespace>:
   
           kubectl get pods -n <uno_namespace>


 **Verifying the microservices network ingresses**

To obtain the URLs related to the ingresses of the different microservices, use the following command:

    kubectl get ingress <uno_release_name>-uno-ingress -n <uno_namespace> -o json | jq -r '.spec.rules[] | .host + .http.paths[].path'

To obtain the OpenShift routes of the different microservices, use the following command:

    kubectl get route -n <uno_namespace>


**Logging into the UnO console:**

Logging in the UnO console is only possible if an OIDC provider has been previously configured.

1. Log in to the UnO console by using the URLs obtained in the previous step, and inserting the previously defined administrative user credentials and the password associated to that user in the OIDC provider.
	
2. Verify that the UnO console is successfully connected to the engine by accessing either the Graphical Designer or the Orchestration Monitor.

## Upgrading the product components

To upgrade HCL Universal Orchestrator, perform the following steps:

1. Configure each product component by adjusting the values in the **values.yaml** file. The **values.yaml** file contains a detailed explanation for each parameter.

2. Upgrade the instance by running the following command:

         helm upgrade <uno_release_name> <repo_name>/hcl-uno-chart -f values.yaml -n <uno_namespace>
		 
 where 
   <uno_release_name> is the deployment name of the instance. 
   
**TIP:** Use a short name or acronym when specifying this value to ensure it is readable.
	   
## Uninstalling the Chart

 To uninstall the deployed components associated with the chart and clean up the orphaned Persistent Volumes, run:
 
         helm uninstall release_name -n <uno_namespace> 
  
	
 The command removes all of the Kubernetes components associated with the chart and uninstalls the <uno_release_name> release.
 	
## Configuring

Configuration parameters are available in the **values.yaml** files, together with explanatory comments.

The following procedures are ways in which you can configure the default deployment of the product components. They include the following configuration topics:

* [Scaling the product](#scaling-the-product)
* [Managing your custom certificates](#managing-your-custom-certificates)

	
### Scaling the product 

HCL Universal Orchestrator is installed by default with autoscaling enabled. To enable high availability, set the following parameter in the `values.yaml` file to 2:

    uno.deployment.global.minTargetReplicas: 2

**Note**: HCL Universal Orchestrator Helm chart does not support scaling to zero nor proportional scaling.
		  
### Managing your custom certificates
    
To use custom certificates: 

1. Generate your custom certificates
2. Set `uno.config.certificates.useCustomizedCert: true`
3. Assign the certificate values as secrets in the certificates section of the **values.yaml** file:

    uno.config.certificates.caPairSecretName: ca-key-pair
    uno.config.certificates.certSecretName: uno-certificate
    uno.config.certificates.certExtAgtSecretName: uno-certificate-ext-agt

        
If you define custom certificates, you are in charge of keeping them up to date, therefore, ensure you check their duration and plan to rotate them as necessary. To rotate custom certificates, delete the previous secret and upload a new secret, containing new certificates. The pod restarts automatically and the new certificates are applied.

**Note:** Deploying HCL Universal Orchestrator with custom certificates might cause errors if you do not set the DNS aliases correctly. To avoid this, ensure you set the **disableHostnameVerification** attribute in the **values.yaml** to `true`.

When using custom certificates make sure to update the following fields:
		
			uno.hclaipilot.certificates.useCustomizedCert: true
			uno.hclaipilot.certificates.caPairSecretName: <the secret name of the CA you want to use to sign the certificate created by default>
			uno.hclaipilot.certificates.certSecretName: <the name of the custom certificate you want to use>
		
			uno.hclaipilot.rag.certificates.useCustomizedCert: true
			uno.hclaipilot.rag.certificates.caPairSecretName: <the secret name of the CA you want to use to sign the certificate created by default>
			uno.hclaipilot.rag.certificates.certSecretName: <the name of the custom certificate you want to use>
            
			uno.agenticAIBuilder.certificates.useCustomizedCert: true
            uno.agenticAIBuilder.certificates.caPairSecretName: <the secret name of the CA you want to use to sign the certificate created by default>
            uno.agenticAIBuilder.certificates.certSecretName: <the name of the custom certificate you want to use>

## Metrics monitoring 

HCL Universal Orchestrator uses Grafana to display performance data related to the product. This data includes metrics related to the server and console application server (Open Liberty), your workload, your workstations, message queues, the database connection status, and more. Grafana is an open source tool for visualizing application metrics. Metrics provide insight into the state, health, and performance of your deployments and infrastructure. HCL Universal Orchestrator cloud metric monitoring uses an opensource Cloud Native Computing Foundation (CNCF) project called Prometheus. It is particularly useful for collecting time series data that can be easily queried. Prometheus integrates with Grafana to visualize the metrics collected.



The following metrics are collected and available to be visualized in the preconfigured Grafana dashboard. The dashboard is named **<uno_namespace> <uno_release_name>**:

For a list of metrics exposed by HCL Universal Orchestrator, see [Exposing metrics to monitor your workload](https://help.hcl-software.com/UnO/ContinuousDelivery/Monitoring/awsrgmonprom.html).
  
  ### Setting the Grafana service
Before you set the Grafana service, ensure that you have already installed Grafana and Prometheus on your cluster. For information about deploying Grafana see [Install Grafana](https://github.com/helm/charts/blob/master/stable/grafana/README.md). For information about deploying the open-source Prometheus project see [Download Prometheus](https://github.com/helm/charts/tree/master/stable/prometheus).
  
1. Log in to your cluster. To identify where Grafana is deployed, retrieve the value for the \<grafana-namespace> by running:
  
          helm list -A
		  
2. Download the grafana_values.yaml file by running:

        helm get values grafana -o yaml -n <grafana-namespace> grafana_values.yaml

3. Modify the grafana_values.yaml file by setting the following parameter values:	

	    dashboards:
		     SCProvider: true
		     enabled: true
		     folder: /tmp/dashboards
		     label: grafana_dashboard
		     provider:
			 allowUiUpdates: false
			 disableDelete: false
			 folder: ""
			 name: sidecarProvider
			 orgid: 1
			 type: file
		     searchNamespace: ALL

4. Update the grafana_values.yaml file in the Grafana pod by running the following command:

    ` helm upgrade grafana stable/grafana -f grafana_values.yaml -n <grafana-namespace>`
					 
5. To access the Grafana console:

     a. Obtain the EXTERNAL-IP address value of the Grafana service by running:
	 
        kubectl get services -n <grafana-namespace>
		
     b. Browse to the EXTERNAL-IP address and log in to the Grafana console.		
 
### Viewing the preconfigured dashboard in Grafana

To get an overview of the cluster health, you can view a selection of metrics on the predefined dashboard:

1. In the left navigation toolbar, click **Dashboards**.

2. On the **Manage** page, select the predefined dashboard named **<uno_namespace> <uno_release_name>**.

For more information about using Grafana dashboards see [Dashboards overview](https://grafana.com/docs/grafana/latest/features/dashboard/dashboards/).


## Limitations

*  Limited to amd64 platforms.
*  Anonymous connections are not permitted.

## Documentation

To access the complete product documentation library for HCL Universal Orchestrator, see [HCL Universal Orchestrator documentation](https://help.hcl-software.com/UnO/ContinuousDelivery/index.html).











