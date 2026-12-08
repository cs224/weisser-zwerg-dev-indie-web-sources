---
layout: "layouts/post-with-toc.njk"
title: "Flux from First Principles: Decentralized Cloud Hosting, Containers, and Incentives"
description: "Exploring FluxCloud for hosting a static website with containers, separate storage, and IPFS"
seodescription: "A practical introduction to Flux: decentralized cloud hosting, container deployment, storage updates, and IPFS pinning for independent web publishing."
creationdate: 2026-11-30
keywords: Flux, FluxCloud, independent publishing, decentralized hosting, Docker, nginx, persistent storage, IPFS, pinning, AR.IO, ArNS, FLUX
date: 2026-11-30
tags: ['post']
---

## Rationale

In [Arweave and AR.IO from First Principles](../publishing-arweave-ario-basics/) and [Ethereum Swarm from First Principles](../publishing-ethereum-swarm-basics/), we explored decentralized storage for published files.
[Flux](<https://runonflux.com/>) is a **distributed Web3 cloud for running many kinds of applications and services**.
Independent infrastructure providers supply the computing resources, and its FluxCloud platform lets developers deploy containerized applications on that network.
Here, we will focus on using it to run the server that delivers our website.

A useful starting analogy is **FluxCloud ≈ [Railway](<https://railway.com/>) + independent infrastructure providers + token-based incentives**.
It describes the broad idea while leaving the practical differences to explore.

Our first experiment will use a simple `nginx` container serving generated website files from storage that we can update independently.
Republishing would then mean replacing the website files while the container keeps running.
We will work through how Flux provides the storage and container runtime.

A second approach runs IPFS nodes on Flux to pin each published website revision and serve it through IPFS gateways.
We will also try the [AR.IO gateways](../publishing-arweave-ario-basics/#retrieve-the-files-with-wayfinder) and [ArNS naming system](../publishing-arweave-ario-basics/#give-the-website-an-arns-undername) introduced in the Arweave article.
The [current AR.IO record tooling can save IPFS targets](<https://docs.ar.io/sdks/turbo-sdk/the-twelve-sponsored-actions#point-the-name-at-your-content-while-you-buy-it>), but the tested gateways did not serve our IPFS publication.
The [naming appendix](#naming) records that limitation and the working ENS and Unstoppable Domains alternatives.

As in the earlier articles, we will learn the system by foot: understand its moving parts, deploy something small, and follow what happens when we publish an update.

## Before we start ...

... we have to separate a few concepts that the word "cloud" tends to hide.
With Flux, we rent computing resources, arrange how our files reach the machines running our application, and pay for those resources over time.
The blockchain and its coin support that arrangement, while the website itself runs as an ordinary application.

To make these concepts concrete, suppose our entire website consists of `index.html` and `style.css`, as in the Swarm experiment.
We will follow those files through the nginx and IPFS approaches and see what changes when we correct a sentence in `index.html`, including which steps need a signature or a payment.

I want to work through the following aspects.

* Deploying containers
* Storage and publication updates
* Paying for hosting
* Blockchains and tokens involved
* Login, ownership, and payment identities
* Acquiring the funds we need
* Website over time

### Deploying Containers

If you have used Docker Compose or Kubernetes, you already know the broad process.
We choose container images, describe how they should run, and give that configuration to a system that creates and manages the deployment.
The model is **configuration → desired state → runtime makes it happen**.
Flux adds distributed placement across independent providers, signed ownership of the application configuration, and a prepaid hosting term.

Flux defines its **own application specification and orchestration layer**, while building on Docker's container ecosystem.
The configuration describes familiar things such as images, commands, environment variables, ports, volumes, and resource requirements.
An existing Compose or Kubernetes configuration needs adaptation to Flux's schema and its placement and storage rules.

For our website, the specification describes the server and its storage arrangement.
Supplying `index.html` and `style.css` is another operation.
We want to update those files while nginx keeps running, so it helps to understand both parts from the beginning.

#### The Application and Its Providers

A **FluxNode** is a server operated by an infrastructure provider.
Its operator supplies hardware, maintains FLUX collateral, and meets the network's performance requirements.
As publishers, we rent capacity on those servers through FluxCloud.
We can deploy our application without operating a FluxNode ourselves.
The [FluxNode introduction](<https://docs.runonflux.com/fluxnodes/what-are-fluxnodes/>) describes the provider's side of this arrangement.

A **component** describes a container we want to run, such as nginx.
An **application instance** is a deployment of the whole component arrangement on a particular FluxNode.
With one component and three instances, we would have three nginx containers, each reading files from its own machine.
If we added a helper component, three instances would normally give us three copies of that pair.

FluxCloud supports **single-instance deployments**, introduced with [FluxCloud v2.5.0](<https://runonflux.com/fluxcloud-update-v2-5-0/>).
For v8 application specifications, the Flux v8.25.0 **general instance-count check** permits **1-100 instances** after the activation at mainnet block `2,176,519`.

> See the docs for details:
>
> * [Instance validation](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appRequirements/appValidator.js#L798-L807>) 
> * [Configured limits](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/config/default.js#L406-L409>) 
> * [Mainnet activation](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/config/networks/mainnet.js#L44>)

The browser console adds a **storage-dependent minimum** for v8 applications:

| Storage configuration | Minimum instances in the form |
| --- | --- |
| Data synchronization disabled | **1** |
| Syncthing enabled by any component's `r:`, `s:`, or `g:` data path | **2** |

The [frontend's instance-count rules](<https://github.com/RunOnFlux/fluxos-frontend/blob/68937d67781498a473cfbc078436de448f969227/src/@core/components/SubscriptionManager.vue#L4479-L4510>) enforce this distinction.
The node validator's general lower bound and the console's synchronized-storage lower bound describe different checks.
The [Docker registration guide](<https://docs.runonflux.com/fluxcloud/register-new-app/deploy-with-docker/general/#instances>) still lists a minimum of three; the current v8 console offers the choices above.

Our nginx example uses **three instances** so that we can explore file replication and consistency across providers.
Its `r:` storage puts it in the console's **two-instance minimum** category; the third copy is our choice for this experiment.
A single-instance experiment would use a volume path with data synchronization disabled.

#### Choose the Container Images

Each component uses an image from a registry, such as `nginx:stable` from Docker Hub.
We can use an existing image or build and publish our own.
The image must be available from a registry that the FluxNodes can reach.
The [Docker deployment settings](<https://docs.runonflux.com/fluxcloud/register-new-app/deploy-with-docker/components/>) support Docker Hub and other registries, including authentication for private images through the Enterprise option.

Along with the registry reference, we specify the component's commands, environment variables, ports, storage paths, and resource requirements.
These are familiar from a Compose service definition.
A version tag tells us which release we requested.
Registry publishers can move tags, so recording the resolved image digest also tells us which image actually ran.

> See [Docker's explanation of tags and digests](<https://docs.docker.com/build/building/best-practices/#pin-base-image-versions>) for details.

#### Describe the Desired State

Flux's configuration format is **JSON**.
An application has overall settings, such as its name, owner, and requested instance count. Its `compose` array contains the component definitions.
The following extract shows the core of our nginx example. Registration requires additional fields.

```json
{
  "version": 8,
  "name": "exampleblog",
  "instances": 3,
  "compose": [
    {
      "name": "web",
      "repotag": "nginx:stable",
      "ports": [31080],
      "containerPorts": [80],
      "containerData": "r:/usr/share/nginx/html",
      "cpu": 0.5,
      "ram": 500,
      "hdd": 5
    }
  ]
}
```

Here, **specification v8** identifies Flux's JSON schema, including its fields and validation rules.
**Flux v8.25.0** identifies the software release whose implementation was examined for this article.
Those are separate version numbers.
Flux maintains the schema and its validator in its own code.

> See [Flux v8.25.0 specification validator](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appRequirements/appValidator.js>) for details.

The other settings request three application instances, each with an nginx container, a mapping from exposed port `31080` to container port `80`, half a CPU core, 500 MB RAM, and 5 GB disk.
The `containerData` field mounts the document root at `/usr/share/nginx/html`.
Its `r:` prefix selects a replicated storage mode, which we will explore in the storage section.

FluxCloud's registration forms provide a graphical way to construct this specification.
An actual multi-component JSON example is available in [Flux's explorer repository](<https://github.com/RunOnFlux/flux-indexer-explorer/blob/master/flux-spec.json>).

#### Authorize and Register the Application

In the normal FluxCloud workflow, we validate the configuration, review the hosting quote and term, and sign an application message using the owner's identity.
Flux distributes the registration, tests whether the image can be pulled and launched, and presents the payment step.
Confirmed payment enables the paid deployment.
The [registration guide](<https://docs.runonflux.com/fluxcloud/register-new-app/deploy-with-docker/review/>) walks through that sequence.

The signature gives the network a way to verify who authorized the configuration.
For native FLUX payment, the blockchain transaction also carries the application-message hash that associates payment with the registration.
Nodes exchange the full application message through the Flux network.
We will return to this relationship in the blockchain section.

> See [Flux v8.25.0 payment processing](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/explorerService.js>) for details.

#### Let Flux Place the Instances

Each provider runs Flux node software.
Its application-spawning process looks for registered applications that have fewer instances than requested.
A candidate node checks whether it can host the application.
That includes available resources, image compatibility, port availability, placement restrictions, and the copies already running or being installed elsewhere.
Nodes announce installation claims and check the count again to coordinate their attempts.

This is the distributed scheduling part of "makes it happen".
The requested instance count remains the target as machines join or disappear, providing the desired-state behavior familiar from Kubernetes controllers.

> See [Flux v8.25.0 application spawning](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appLifecycle/appSpawner.js>) for details.

#### Start the Containers on Each Host

Each hosting node translates the specification into local Docker operations.
The installer creates the application's Docker network, pulls the component images, prepares the storage, configures ports and resource limits, and creates the containers.
Flux's startup logic then brings them into service, including any storage-readiness conditions.

> See [Flux v8.25.0 application installer](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appLifecycle/appInstaller.js>) for details.

For this deployment path, the execution chain is

```text
Flux application specification
             |
      Flux node software
             |
       Docker Engine API
             |
         Containers
```

Flux constructs the Docker configuration and calls Docker directly to create networks and containers.

> See [Flux v8.25.0 Docker integration](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/dockerService.js>) for details.

For our nginx example, the resulting deployment would look like this.

```text
One registered application specification
                  |
       three application instances
                  |
       +----------+----------+
       |          |          |
    Provider A Provider B Provider C
       |          |          |
     Docker     Docker     Docker
       |          |          |
      nginx      nginx      nginx
       |          |          |
    local data local data local data
       +----------+----------+
         configured file sync
```

A Flux instance is reasonably comparable to one deployed copy of a Compose stack.
Flux supplies the placement and lifecycle management around those copies.
Our generated website files go into the document root, and the configured synchronization distributes them among its copies.
A later article correction changes those files.
Changing the nginx image, allocated RAM, or instance count changes the application specification.

#### Keep the Deployment Running

Local monitoring and reconciliation handle container state and recoverable faults.
The network's spawning process can arrange replacement instances when the deployment falls below its requested count.

> See [Flux v8.25.0 application reconciliation](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appMonitoring/appReconciler.js>) for details.

FluxCloud exposes both the **global specification** and each node's **local specification**.
We can compare the intended configuration with what a particular machine has installed.
The [Specifications panel](<https://docs.runonflux.com/fluxcloud/applications/management/manage-app/specifications/>) provides a backend selector for that inspection.

#### How Does a Reader Reach nginx?

The **container port** is where nginx listens inside the container, conventionally port `80`.
The **exposed port** on each hosting node forwards traffic to that listener.
In our example, node port `31080` forwards to port `80` inside nginx.
FluxCloud also gives the application a public hostname, its **Flux Domain Name (FDN)**, through which readers can reach it over HTTPS.

> See [Flux port bindings](<https://docs.runonflux.com/fluxcloud/register-new-app/deploy-with-docker/components/#port-bindings>) for the two port settings.

##### Who Chooses the Flux Domain Name?

In the Docker deployment workflow, **we choose the application name** in the specification.
Flux then **automatically derives the hostname from that registered name**, converted to lowercase.
Here, "automatically generated" means that the platform constructs and manages the DNS name from the application name we supplied.

For the documented `app.runonflux.io` service, our application named `exampleblog` has names of this form.

```text
exampleblog.app.runonflux.io          general application name
exampleblog_31080.app.runonflux.io    name for exposed port 31080
```

The general application name is an alias for the first exposed port in the specification.
The port-specific names let an application expose several services through separate hostnames.
The domain suffix is configurable in the routing service, so we should copy the actual automatic domain from **App Details** or **Specifications** when deploying.

Name conflicts are handled when registering the application.
Flux checks application names across the network, ignoring letter case. If another active application already has our chosen name, registration requires a different one.
Choosing `ExampleBlog` instead of `exampleblog` would encounter the same conflict.

> See
>
> * [Automatic domain-name construction](<https://github.com/RunOnFlux/flux-domain-manager/blob/fe69271d660cb1f77bda24d2631ac5c584d1fb16/src/services/domain/index.js#L9-L32>)
> * [Application-name conflict checks](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appDatabase/registryManager.js#L1496-L1566>)
> * [Finding the assigned domain in App Details](<https://docs.runonflux.com/fluxcloud/register-new-app/custom-domain-setup/>)

##### The Gateway between the Browser and Our Containers

The [Arweave and AR.IO](../publishing-arweave-ario-basics/#retrieve-the-files-with-wayfinder) and [Swarm](../publishing-ethereum-swarm-basics/#access-the-publication-through-a-public-gateway) experiments introduced gateways for retrieving files.
Flux also provides a public entry point for browser traffic.
Its **Flux Domain Manager (FDM)** manages domain records, TLS certificates, and the configuration of **HAProxy**, the reverse proxy and load balancer that forwards requests to application instances.
The Flux team operates this service for the `runonflux.io` domain.

DNS resolves our FDN to the managed entry point.
That frontend accepts the reader's HTTPS connection and routes the request to a hosting node's exposed port.
Docker's port mapping then delivers it to nginx.
For our example, one request follows this path.

```text
Browser requests
https://exampleblog.app.runonflux.io/index.html
                    |
          DNS locates the entry point
                    |
       Flux-managed HTTPS frontend
       configured by FDM / HAProxy
                    |
       selected hosting node :31080
                    |
         Docker port mapping
                    |
            nginx port 80
                    |
     /usr/share/nginx/html/index.html
```

For this plain-HTTP nginx configuration, the HTTPS connection terminates at the managed frontend, which forwards the request to the application's HTTP listener.
FDM follows application locations and health information and updates the routing configuration as the set of serving nodes changes.
It applies the relevant load-balancing or primary/standby rules.
Readers can keep the same URL while the backend machines change.

In the earlier storage experiments, a gateway retrieved the publication using a network content reference.
Here, nginx reads the requested path from its document root.
FDM supplies the route to that running HTTP service.
For our IPFS experiment, we would similarly expose an IPFS **HTTP gateway** through Flux's routing layer so that a browser can request `/ipfs/<CID>/index.html` from the pinned publication.

> See
>
> * [Flux Domain Manager overview](<https://github.com/RunOnFlux/flux-domain-manager/blob/fe69271d660cb1f77bda24d2631ac5c584d1fb16/README.md>)
> * [Mapping domains to application ports and backends](<https://github.com/RunOnFlux/flux-domain-manager/blob/fe69271d660cb1f77bda24d2631ac5c584d1fb16/src/services/domainService.js#L1171-L1241>)
> * [HAProxy HTTPS frontend and backend configuration](<https://github.com/RunOnFlux/flux-domain-manager/blob/fe69271d660cb1f77bda24d2631ac5c584d1fb16/src/services/haproxyTemplate.js>)

##### What Do We Need to Pay for or Configure?

FluxCloud lists **automatic domain management, SSL certificates, and integrated load balancing as included services**.
For our first website, we pay for application hosting and use its assigned FDN and managed frontend.
The initial configuration work is to expose nginx's HTTP port and populate its document root.
The platform supplies the public hostname and its HTTPS entry point.

The standard FDN uses DNS records under the Flux-operated domain.
Our ability to reach the site through that address depends on those records and the managed frontend, as well as on the application instances.
FDM is open-source software, and its documentation also describes operating an independent FDM under our own domain with our own DNS credentials, certificates, and proxy infrastructure.
That option brings the work and costs of operating that entry point ourselves.

> See
>
> * [FluxCloud's included domain service and load balancer](<https://cloud.runonflux.com/apps/register/>)
> * [Operating an independent FDM](<https://github.com/RunOnFlux/flux-domain-manager/blob/fe69271d660cb1f77bda24d2631ac5c584d1fb16/README.md>)

##### Attach a Domain We Own

To publish at `blog.example.org`, we acquire and renew `example.org` through a domain registrar and configure its DNS.
Those conventional domain costs are separate from the Flux hosting payment.
We then connect the name to the deployment.

1. Add `blog.example.org` to the custom-domain setting for nginx's exposed port in the application specification.
2. Create a DNS **CNAME** for `blog.example.org` pointing at the application's assigned FDN, such as `exampleblog.app.runonflux.io`.
3. Allow DNS and routing changes and certificate provisioning to complete, then retrieve both `index.html` and `style.css` through `https://blog.example.org/` and compare them with our build.

The domain setting tells the frontend which application should receive requests for that hostname. The CNAME lets readers find the frontend.
The managed service handles the HTTPS certificate for a correctly configured custom domain.
The [custom-domain guide](<https://docs.runonflux.com/fluxcloud/register-new-app/custom-domain-setup/>) uses Cloudflare for DNS and enables its proxy. With that option enabled, requests take an additional hop through Cloudflare before reaching Flux's frontend.

As in our storage experiments, we should check the complete retrieval path after changing a name.
The public hostname shows what a reader receives on one request.
For a check across providers, the **Instances** panel lists the hosting nodes, provides direct app links where available, and identifies the primary for a primary/standby app.

> See [FluxCloud Instances](<https://docs.runonflux.com/fluxcloud/applications/management/manage-app/instances/>) for the per-node access links.

#### Deploying from Git

FluxCloud also offers **Deploy with Git**, which packages and starts an application from a repository.
Its [deployment guidelines](<https://docs.runonflux.com/fluxcloud/register-new-app/deploy-with-git/getting-started/deployment-guidelines/>) expect persistent data to live outside that deployment's disposable local filesystem.

For this article, we will start with the Docker route.
It lets us examine the web-server image, the website files, and their storage separately.
Our static-site generator can continue building the website locally. Flux only needs the resulting files and a way to serve them.

### Storage and Publication Updates

My first expectation was a **distributed file system** that every application instance could attach to, giving all nginx containers access to the same website files.
Another familiar approach would be an S3-style object store, with each instance reading the publication from a shared bucket.
S3 exposes objects through an API, while a network filesystem exposes shared files through a filesystem protocol.

> See [Amazon S3 overview](<https://docs.aws.amazon.com/AmazonS3/latest/userguide/Welcome.html>) for details.

Flux's `containerData` mechanism uses **local storage on each hosting node**.
Each nginx container reads its own mounted directory, and Flux uses **[Syncthing](https://github.com/syncthing/syncthing)** to copy changes asynchronously between the instances when we select a replicated storage mode such as `r:`.
Updating the publication therefore means changing one local copy and allowing the other copies to synchronize.

This storage choice also affects instance counts: the browser console requires **at least two instances** when synchronization is enabled for our v8 application.
For a single-instance version of the nginx example, we would disable synchronization in the volume path settings, using `/usr/share/nginx/html` without the `r:` prefix.
The directory would still be mounted from the node's local volume, with one publication copy and no synchronization to peers.

#### Where Do the Website Files Live?

We could build an image containing nginx, `index.html`, and `style.css`.
Each new instance would start with the same files. Correcting one sentence would then mean publishing a new image and rolling it out.
For this article we want the server image and the publication to have independent lifetimes.

Consider our component named `web` in the application `exampleblog`.
Its storage setting is

```json
{
  "containerData": "r:/usr/share/nginx/html"
}
```

This combines two instructions.

* `/usr/share/nginx/html` specifies where the directory appears **inside the container**.
* `r:` selects Flux's replicated-storage behavior.

Flux creates the corresponding storage on each provider machine.
Using the documented `/apps` base directory, the mapping for our example looks like this.

```text
On the hosting machine
/apps/fluxweb_exampleblog/appdata/index.html
                      |
                 Docker mount
                      |
                      v
Inside the nginx container
/usr/share/nginx/html/index.html
```

Both paths refer to the same local file. Writing through either view changes the bytes nginx reads.
The image supplies the server, the mount supplies its document root, and our publishing step populates it with the generated website.

Underneath, Flux v8.25.0 allocates a disk-image file according to the component's `hdd` setting, formats an ext4 filesystem within it, and mounts that on the host.
Docker then receives the configured directories from that filesystem.

> See
>
> * [Flux's host-to-container mount mapping](<https://github.com/RunOnFlux/flux/blob/v8.25.0/docs/multiple-mounts-guide.md#understanding-the-file-system-structure>)
> * [Volume allocation and filesystem creation](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appLifecycle/advancedWorkflows.js#L698-L822>)

#### Three Instances, Three Copies

Each machine has its own volume and its own nginx container.

```text
     Syncthing synchronizes changes between copies
               |                |                |
          local volume A   local volume B   local volume C
               |                |                |
          Docker mount     Docker mount     Docker mount
               |                |                |
             nginx A          nginx B          nginx C
```

nginx A reads volume A. nginx B reads volume B.
A file change travels between the machines through **Syncthing** while each server continues reading its local files.
Flux manages the Syncthing configuration as part of running the application.

That also explains capacity.
If each instance receives a 5 GB allocation, each website copy has that allocation.
A 1 GB publication occupies approximately 1 GB on every instance, plus filesystem overhead.
The **disk allocation** tells us how much fits, and the **data path** tells Flux which directory to mount and how to handle copies on different nodes.

> See
>
> * [Docker Path Builder](<https://docs.runonflux.com/fluxcloud/register-new-app/deploy-with-docker/components/#docker-path-builder>)
> * [Flux v8.25.0 volume synchronization](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appMonitoring/syncthingMonitor.js>)

#### Replication and Startup Modes

The prefixes control replication and startup behavior.
In the Flux v8.25.0 implementation, the main choices are

| Primary data path | Behavior |
| --- | --- |
| `/usr/share/nginx/html` | Local mounted storage on each instance, with independently maintained contents. |
| `s:/usr/share/nginx/html` | Flux starts the container during installation. Syncthing populates and synchronizes the local files while the application can already run. |
| `r:/usr/share/nginx/html` | A joining copy initially receives existing data. Flux normally waits for synchronization before starting its container, then enables send-and-receive behavior. |
| `g:/usr/share/nginx/html` | One primary runs the application while standbys receive replicated data and prepare for takeover. |

<br>

The difference between `s:` and `r:` is **when a newly installed container starts**.
Suppose instances A and B already hold our website, and Flux adds instance C with an empty local volume.

* With **`s:`**, Flux starts nginx on C during installation. Syncthing fills C's document root in the background, so nginx can run while its website files are still arriving.
* With **`r:`**, Flux initially keeps nginx on C stopped and its Syncthing folder in receive-only mode. Once C has received the existing data and passed the readiness checks, Flux enables send-and-receive mode and starts nginx.

```text
s:  start nginx C --> receive existing website files while nginx runs

r:  receive existing website files --> pass readiness checks --> start nginx C
```

Once the copies are ready, **both modes exchange changes in both directions**.
In either mode, a later edit still takes time to reach the other instances.
The additional synchronization check in `r:` applies to startup, giving our new nginx instance a populated document root before it begins running.

A completely fresh `r:` deployment also needs a starting point.
Flux has a seed-selection procedure so the first copy can initialize the application and supply data to the others.
For nginx, our publishing step supplies the generated website files.

> See
>
> * [The installer starts containers directly for `s:` and delegates startup for `r:` and `g:`](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appLifecycle/appInstaller.js#L793-L808>)
> * [Flux v8.25.0 synchronization and readiness checks before starting a joining `r:` copy](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appMonitoring/syncthingFolderStateMachine.js#L1915-L1969>)

#### The Volume Browser and the Container View

In FluxCloud's **Volume Browser**, we select the hosting node through the **backend selector**, then select the component.
The browser provides file operations such as uploading, downloading, editing, renaming, and deleting.
The documentation currently describes uploading individual files and using archives to transfer folders.

The guide describes a view starting at the container's `/`.
In the v8.25.0 backend, browsing starts at the **component volume's root**, which contains `appdata` and any additional mounted directories or files.
For our example, the corresponding views are

```text
Volume Browser          appdata/index.html

nginx container         /usr/share/nginx/html/index.html
```

The backend explicitly opens the selected component volume and lists its contents.
The terminal provides the container-side filesystem view.
An upload into `appdata` on one node changes that node's mounted document root, and the configured synchronization can then distribute the change.

> See
>
> * [Volume Browser and backend selector](<https://docs.runonflux.com/fluxcloud/applications/management/manage-app/secure-shell/#volume-browser>)
> * [The component-volume root used by the v8.25.0 backend](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appQuery/fileQueryService.js#L16-L59>)

#### Which Copy Defines the Target State?

With `r:`, the ready instances use a **multi-writer model**. Each can publish changes.
Flux initially coordinates synchronization and startup, then places ready copies into Syncthing's **send-and-receive** mode.
The initial seed role gets the deployment started. Once ready, each copy can introduce updates.

Syncthing tracks **version information for each file**, including which devices have changed it.
Its protocol uses a version vector to record updates by the devices in the cluster.
The resulting synchronization target is computed per file and is called its **global version**.
The ordering follows the file's version history, independently of how many machines still hold older bytes.

Consequently, changes can originate on different machines for different files.
If A changes `index.html` and B changes `style.css`, synchronization can distribute both changes across the cluster.

> See
>
> * [Flux's transition to send-and-receive mode for ready `r:` copies](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appMonitoring/syncthingFolderStateMachine.js#L1960-L1969>)
> * [Syncthing's global synchronization model](<https://docs.syncthing.net/specs/bep-v1.html#introduction-and-definitions>)
> * [Per-file version vectors](<https://docs.syncthing.net/specs/bep-v1.html#fields-fileinfo-message>)

The expectation of a designated master corresponds more closely to **`g:` primary/standby mode**.
Flux elects a primary, runs the application there, and configures the standbys to receive its changes.
Publication through the Volume Browser should target that **current primary**.
Standby edits can be reverted as Flux brings them back into agreement with the primary.

> See [Flux v8.25.0 primary and standby roles](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appLifecycle/primaryRole.js#L24-L37>) for the folder modes and container states associated with each role.

#### Updating a Running Publication

Suppose all three copies contain version 1, and we select a **ready instance B** in the Volume Browser to upload a corrected `index.html`.
The upload changes B's local file. Syncthing detects that change and announces its new version.
A and C recognize that their versions are older and fetch the updated content.

```text
Initially
    A has index.html v1
    B has index.html v1
    C has index.html v1

We upload the corrected index.html on B
    A has index.html v1
    B has index.html v2  ---- announces the change ---+
    C has index.html v1                               |
                                                      |
After synchronization                                 |
    A has index.html v2 <-----------------------------+
    B has index.html v2                               |
    C has index.html v2 <-----------------------------+
```

nginx B can serve the new file as soon as it is available locally.
Other instances acquire it asynchronously as Syncthing exchanges file information and transfers the required blocks.
During propagation, different instances can hold different revisions.
We can retrieve the file from each serving instance and through the public hostname, then compare the bytes with our local build.

Now suppose the new HTML also refers to a *changed* stylesheet.
HTML and CSS are separate HTTP requests and may reach different instances.
For this release we could give the new stylesheet a distinct filename, such as `style-v2.css`, copy it first, and verify its bytes on every serving instance.
Then we could replace `index.html`, keeping `style.css` available for readers who still have the old HTML.
This gives us a concrete test for the walkthrough while replication and browser caches catch up.

If A and B independently edit the **same file** before exchanging their updates, Syncthing detects concurrent changes.
For conflicting file modifications, it uses modification times and a device-ID tie-breaker to select which content retains the original filename, and can save the other content as a conflict copy.
We then choose the intended content and publish the resolved file.
Deletions propagate too, so retained local builds or backups provide recovery from publishing mistakes.

For our static-site workflow using `r:`, we can choose **one ready instance as the upload destination for each publishing run**, then verify synchronization across the others.
Our saved local build defines the intended publication. Syncthing distributes the file changes we introduce into that selected copy.

> See
>
> * [How Syncthing detects and distributes changes](<https://docs.syncthing.net/users/syncing.html>)
> * [Conflicting changes](<https://docs.syncthing.net/users/syncing.html#conflicting-changes>)
> * [Synchronization and backups](<https://docs.syncthing.net/users/faq.html#is-syncthing-my-ideal-backup-application>)

#### The Volume's Lifecycle

A container restart can reuse the mounted files.
Flux also has a **soft-install** path that recreates containers over their existing volumes, which allows the server image and website files to have independent lifetimes.

Moving to another machine requires that machine to obtain the publication from a surviving replica or a saved build or backup.
The durability of our publication therefore depends on the available copies and our recovery material.
Keeping the local build for each published version lets us restore its files even if all three copies have received a mistaken deletion.
Flux also supports downloading a backup of the component's data.

> See
>
> * [Flux v8.25.0 soft installation over existing volumes](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appLifecycle/appInstaller.js#L819-L875>)
> * [Backup and restore](<https://docs.runonflux.com/fluxcloud/applications/management/manage-app/backup-and-restore/>)

#### IPFS and FluxDrive

With IPFS we would import the generated website as a **directory**.
Its root content identifier (**CID**) gives the HTML and its relative stylesheet a common starting point.
An IPFS gateway can retrieve `/ipfs/<root-CID>/index.html` and `/ipfs/<root-CID>/style.css`.
Changing the HTML produces a new root CID. With the same import settings, the unchanged stylesheet can be reused.

> See [IPFS content addressing](<https://docs.ipfs.tech/concepts/content-addressing/>) for details.

[FluxDrive](<https://docs.runonflux.com/fluxcloud/fluxdrive/>) initially looks like a convenient way to handle this for us.
It is managed IPFS storage under a separate subscription, with a browser interface and an API, so we can upload files without operating an IPFS node ourselves.
The browser also supports uploading an entire folder.

For our website, the ideal workflow would be **upload the generated directory, receive one root CID, and let FluxDrive keep the publication available**.
The gateway would serve the HTML, stylesheet, and images under their original relative paths.
Publishing an update would mean uploading the next build and using its new root CID.
That would remove the need to deploy and maintain our own IPFS service.

However, the documented folder operations leave a gap in that workflow.
The [API reference](<https://docs.runonflux.com/fluxcloud/fluxdrive/api-reference/>) shows `/putfolder` returning a CID for each uploaded file.
Folder entries returned by `/ls` have a **UUID**, with no IPFS hash.
These folders organize files within our FluxDrive account, while the documented sharing links identify individual files.
The [public frontend's folder-upload implementation](<https://github.com/RunOnFlux/fluxos-frontend/blob/68937d67781498a473cfbc078436de448f969227/src/composables/useFluxDrive.js#L1678-L1831>) likewise uploads the files into account folders individually.
This does not look like there is a supported way to obtain and retain one IPFS directory-root CID for the complete website through those interfaces.

I have opened [feature request #1938: publish website directories with a single IPFS root CID](<https://github.com/RunOnFlux/flux/issues/1938>).
It asks for directory uploads through the browser and API, preserved relative paths, a root CID, and retention of all referenced content under the subscription.
It also asks the maintainers to clarify whether an existing workflow already provides this.

**For this experiment, we will therefore operate our own IPFS node on FluxCloud.**
We will import the generated directory and **recursively pin its root**, keeping its files and their underlying blocks on disk across garbage collection.
Another node can pin that CID once it can fetch the blocks from a reachable provider.
Each revision we want readers to retrieve later needs someone to keep its blocks available.

> See
>
> * [IPFS pinning](<https://docs.ipfs.tech/how-to/pin-files/>)
> * [The lifecycle of IPFS data](<https://docs.ipfs.tech/concepts/lifecycle/>)

Each active IPFS node needs its own repository on disk for its blocks, pins, configuration, and [peer identity](<https://docs.ipfs.tech/concepts/glossary/#peer-id>).
Each peer gets its own persistent local volume.
For the two-peer walkthrough below, we pin the same root CID on both peers and check that each has its blocks.
IPFS would fetch the publication's blocks between peers.
A replacement peer can fetch the directory while another provider still has it.
If the last provider disappears, we can reimport our saved build with the original import settings and check that it produces the same root.

The hosted node also needs connectivity to other IPFS peers.
Its administrative interface controls pins and node configuration, so we would keep it private and use an HTTP gateway for readers.
Before attaching a name, we would retrieve both website files through the gateway by directory CID and compare them with our saved build.

> See [Kubo RPC interface](<https://docs.ipfs.tech/reference/kubo/rpc/>) for the node's administrative API.

### Paying for Hosting

FluxCloud sells a **prepaid period of application hosting**.
The standard Docker form offers terms from one week to one year.
Even if nobody visits the website, CPU capacity, memory, and disk space are reserved for the deployment.
We can correct a hundred articles during that period within the same allocation.

> See [Registration periods](<https://docs.runonflux.com/fluxcloud/register-new-app/deploy-with-docker/general/#period>) for details.

#### How Much Would a Small Website Cost?

Flux's calculator documentation gives a worked example close to our nginx deployment.
One component requests **0.5 CPU core, 500 MB of RAM, and 5 GB of SSD per instance**, with **three instances for one month**.
Flux applies a **minimum base hosting price of US$0.99 per application per month**.
The small-app discount brings this example's resource charge below that minimum, so the one-month price is **US$0.99 for all three instances**.
Each has 5 GB for its local copy of the publication.

Our tiny `index.html` and `style.css` publication would require far less storage, and we could request smaller resource allocations.
For this one-month example, those reductions would still leave us at the same price floor.
We therefore keep the extra capacity, since it costs us the same as a smaller allocation.

> See [Worked pricing example](<https://docs.runonflux.com/fluxcloud/cost-calculator/#current-spec-pricing>) for details.

For our own deployment we can enter the component size, instance count, storage mode, and term in the calculator.
The registration screen gives the final quote in dollars and FLUX.
The number of coins we need can change with the exchange rate even if the dollar price stays the same. 

> See
>
> * [FluxCloud calculator](<https://cloud.runonflux.com/cost-calculator/>)
> * [Registration quote](<https://docs.runonflux.com/fluxcloud/register-new-app/deploy-with-docker/review/>)

The [documented checkout options](<https://docs.runonflux.com/fluxcloud/register-new-app/deploy-with-docker/review/#payment-options>) are credit/debit card through Stripe, PayPal, and FLUX, with a **5% discount for FLUX payment**.
For this article, we will pay with **native FLUX** so that we can follow the wallet, blockchain transaction, and network fees ourselves.

The management screen shows when the paid term ends.
A renewal extends it.
When editing the app specification, the renewal toggle determines whether the update also buys more time.
Cancellation removes the application and its data, so a downloaded backup or a reproducible build matters even for a three-instance deployment.

> See [Subscription controls](<https://docs.runonflux.com/fluxcloud/applications/management/manage-app/subscription/>) for details.

### Blockchains and Tokens Involved

#### The Flux Blockchain and Native FLUX

In the Swarm article, Gnosis Chain provided the economic management layer.
Flux has its **own blockchain**, whose native coin is **FLUX**.
We can see what the chain contributes by following a native FLUX registration payment.
The application owner signs a message containing the specification.
Flux nodes exchange that message.
The payment transaction on the Flux chain carries its hash in an `OP_RETURN` output, the memo that matches the payment to the registration.
A node can retrieve the message from peers, verify it, and associate it with the confirmed payment.
The registry supplies the image, and the hosting nodes supply the website bytes.

> See
>
> * [Flux v8.25.0 payment processing](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/explorerService.js>) 
> * [Application message synchronization](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appMessaging/appHashSyncService.js>)

Flux [changed its consensus model in October 2025](<https://runonflux.com/monthly-progress-report-october/>), moving from GPU mining to **Proof of Useful Work v2 (PoUW v2)**.
Eligible FluxNodes now produce blocks and validate transactions as well as supplying the infrastructure used by applications.
Older explanations centered on GPU miners describe the preceding model.

The [FLUX asset overview](<https://runonflux.com/wallets/>) connects the coin to several roles:

| Role | Purpose of FLUX |
| --- | --- |
| Application payment | Purchase hosting resources |
| Blockchain transaction fees | Pay for transactions on the native Flux chain |
| Provider collateral | Qualify an operator's FluxNode for participation |
| Block rewards | Reward eligible infrastructure operators and support the ecosystem |

<br>

For us as publishers, the immediate concern is the hosting payment and the transaction fee needed to send it.
The provider's collateral is a separate responsibility.
Block rewards also mean that the network's incentives extend beyond the rent paid by individual applications.

#### Parallel Assets on Other Chains

FLUX also exists on other blockchains as **parallel assets**.
These let holders trade or transfer FLUX on those networks, and providers can claim additional rewards through the parallel-asset program.
For a publisher buying coins, the ticker alone leaves out two details that matter at checkout.
Which chain holds the balance, and which coin pays the fee to move it?

> See [Flux's parallel-asset guide](<https://docs.runonflux.com/fluxnodes/claim-parallel-assets/>) for details.

| Network | Asset relevant here | Transaction-fee currency |
| --- | --- | --- |
| Flux mainnet | Native FLUX | FLUX |
| Ethereum | FLUX-ETH, an ERC-20 token | ETH |
| BNB Smart Chain | FLUX-BSC, a BEP-20 token | BNB |

<br>

Parallel assets are intended to be convertible to native FLUX at a **1:1 asset ratio**, with fees handled separately.
For our hosting payment, the destination remains a spendable balance on **Flux mainnet**.
The conversion mechanism and the offer selected in the wallet determine how we get there.

The supported networks are changing.
Flux's [September 2026 consolidation announcement](<https://runonflux.com/ten-chains-become-two/>) describes a move toward Ethereum and BNB Chain, with staged retirement of other parallel assets through 2027.
We should check the current supported route before acquiring an asset on another chain.

#### What Does Fusion Do?

Fusion provides the conversion step between native FLUX and its parallel assets.
Its role resembles the [conversion between ERC-20 NYM and native NYM](../publishing-arweave-ario-basics/#wrapped-assets-move-the-question-to-issuance-and-redemption) discussed in the Arweave article: we hold a representation on one blockchain and need the asset used by another.
The source transaction and the destination payout happen on different chains, with separate fees and confirmation times.

We also encounter **Fusion as the name of Zelcore's swap interface**, which aggregates offers from several providers.
The current [Fusion guide](<https://docs.zelcore.io/docs/guides/flux-fusion-bridge-guide/>) describes provider-routed conversions, and the [swap guide](<https://docs.zelcore.io/docs/guides/swaps-fees-and-limits/>) lists Fusion itself alongside other providers.
We therefore need to inspect the **selected provider, source and destination networks, quoted output, minimum amount, and completion or refund rules**.
The parallel assets' intended 1:1 convertibility does not guarantee that every exchange offer delivers one native FLUX per token after costs.

Flux's [consolidation announcement](<https://runonflux.com/ten-chains-become-two/>) describes its reserve-backed bridge and a planned mint-and-burn replacement.
Those bridge arrangements and a third-party exchange's deposit-and-payout service have their own custody and signing assumptions.
The wallet keeps our private keys, while a provider can temporarily control the funds we send for a conversion.
This is the distinction explored under [Similar Swap Interfaces Can Hide Different Trust Models](../publishing-arweave-ario-basics/#similar-swap-interfaces-can-hide-different-trust-models).

As in our [CoW Swap funding route for Swarm](../publishing-ethereum-swarm-basics/#acquire-xdai-and-xbzz-with-cow-swap), obtaining the right token and moving it to the right chain can be separate operations.
An Ethereum trade can settle atomically on Ethereum, while arrival on Flux mainnet still depends on the separate conversion completing.
We will confirm the native FLUX arrival before creating the hosting payment request.

#### Which Parts of AR.IO Would We Need?

In our IPFS experiment the name would point to the directory CID for the current revision.
ArNS ownership and records live on **Solana**.
Buying a name directly costs **ARIO**, and **SOL** covers the Solana transaction fees and any required account creation.
Updating a name we already control changes its record only.
Turbo can handle the underlying payments.
Pinning on our own node uses the disk and runtime already paid for on Flux.

> See
>
> * [Arweave article on ArNS](../publishing-arweave-ario-basics/#from-arweave-to-ar.io-and-ao)
> * [Turbo](../publishing-arweave-ario-basics/#turbo)

There is a practical limit to this idea.
The ArNS specification defines protocol `1` for an IPFS target, and Turbo documents setting a CID on the opening record.
However, the **on-demand resolver in AR.IO gateway release r88** validates the resulting identifier against the 43-character format of an Arweave transaction ID.
An ordinary IPFS directory CID fails that check.
A correctly set record can therefore coexist with a gateway that cannot resolve it through this path.
I reported this in [ar-io-node bug report #1157](<https://github.com/ar-io/ar-io-node/issues/1157>), with a reproduction from this experiment.


> See
>
> * [ArNS specification](<https://github.com/ar-io/specs/blob/main/arns/arns-overview.md>)
> * [Turbo IPFS target](<https://docs.ar.io/sdks/turbo-sdk/the-twelve-sponsored-actions#point-the-name-at-your-content-while-you-buy-it>) 
> * [r88 resolver](<https://github.com/ar-io/ar-io-node/blob/r88/src/resolution/on-demand-arns-resolver.ts#L118-L125>) 
> * [r88 identifier validation](<https://github.com/ar-io/ar-io-node/blob/r88/src/lib/validation.ts#L23-L27>)

We can test the parts independently.
First fetch both files by directory CID through an IPFS gateway and compare them with the build.
Then read the ArNS record and check its target protocol and CID.
Finally request both files through the named gateway and compare the bytes again.
Until that last check succeeds on a specific gateway, the verified access path would be the one using the CID.
The Arweave article used the same distinction between resolving a name and retrieving its website.

> See [Verify Name Resolution and Website Retrieval](../publishing-arweave-ario-basics/#verify-name-resolution-and-website-retrieval) for details.

### Login, Ownership, and Payment Identities

We will sign in with a Flux-compatible wallet and pay with native FLUX.
Even when one wallet application handles both operations, **application ownership and payment are separate roles**.

| Actor | What it controls in this example |
| --- | --- |
| Application owner | The identity used to sign the app message can authorize changes and renewals. FluxCloud lists Zelcore, MetaMask, SSP, and Flux SSO/email as signing options. |
| Payer | Our Flux-mainnet wallet signs the hosting payment transaction. Zelcore and SSP both support native FLUX. The payment must carry the required memo. |
| FluxNode operator | The provider manages its machine and collateral. Several operators can host copies of our application. |
| ArNS owner or authorized controller, if we add a name | The Solana identity with the appropriate authority can change which revision readers reach through the name. |

We would return with the **application owner's login** to manage the deployment.
A payment receipt helps us find the transaction.
The owner's credentials let us authorize the next change.
For the IPFS option there is one further identity on each active node, its IPFS peer ID, which other peers use to identify it when exchanging blocks.

> See
>
> * [FluxCloud signing options](<https://docs.runonflux.com/fluxcloud/applications/management/manage-app/subscription/#renewal>)
> * [Native FLUX wallets](<https://runonflux.com/wallets/>)
> * [IPFS peer IDs](<https://docs.ipfs.tech/concepts/glossary/#peer-id>)

#### Choosing Between Zelcore and SSP Wallet

Flux lists [Zelcore and SSP as its main compatible wallets](<https://runonflux.com/wallets/>).
Both let us hold native FLUX and participate in FluxCloud's wallet workflow.
The useful choice concerns how we want to manage keys and approve payments.

| Aspect | Zelcore | SSP Wallet - Secure, Simple, Powerful |
| --- | --- | --- |
| Everyday interface | Desktop apps for Linux, macOS, and Windows, mobile apps, and a browser extension. | A browser extension paired with the SSP Key app on Android or iOS. |
| Signing model | A normal software-wallet account signs with locally held keys. Optional d2FA adds a PIN check for protected actions. | Native FLUX uses **2-of-2 multisignature**: the extension and phone hold separate keys, and both sign an outgoing transaction. |
| Flux tools | A broad multi-asset interface with FluxNode management, Fusion, and swap-provider integration. | Native FLUX, FluxNode tools, parallel-asset claims, and aggregated swaps are also available. |
| Hardware devices | Ledger pairing on desktop; Trezor pairing is experimental. Supported coins and actions vary. | The paired phone supplies the second signing key and approval step. |
| Recovery | Back up the mnemonic for a newly created seed-phrase wallet. | Back up **both devices' seed phrases separately**; restoring only one signing key is insufficient. |
| Practical trade-off | Convenient when we want the wider set of Flux and multi-asset tools in one application. | Convenient when we want each outgoing payment to require approval on a separate device. |

<br>

> See
>
> * [Zelcore features](<https://docs.zelcore.io/docs/features/overview/>) and [seed-phrase accounts](<https://docs.zelcore.io/docs/intro/>)
> * [SSP's two-key signing model and native FLUX support](<https://docs.sspwallet.io/>)
> * [SSP's FluxNode and parallel-asset integration](<https://sspwallet.io/en/newsroom/claim-flux-parallel-assets-from-ssp-wallet>) and [in-wallet swaps](<https://sspwallet.io/en>)

Zelcore's hardware-wallet support needs an asset-specific check.
Its [hardware guide, written for Zelcore 8.39](<https://docs.zelcore.io/docs/guides/hardware-wallets/>), does **not list native FLUX** among the supported coins.
The [8.40 release notes](<https://runonflux.com/zelcore-8-40-safer-swaps-and-sends/>) describe further hardware improvements, including Ledger sends on EVM chains, but do not establish native-FLUX hardware signing.
We should therefore treat the native-FLUX account used here as a software wallet.

**For this walkthrough, we will use the [Zelcore browser extension](<https://zelcore.io/browser-extension>) and a dedicated seed-phrase wallet for the hosting funds.**
The [extension guide](<https://docs.zelcore.io/docs/guides/browser-extension/>) documents the same assets, sending and receiving, Flux ID, Fusion, and WalletConnect in the browser.
It supports **Chrome, Brave, and Edge**; Firefox is not currently listed.
Hardware-wallet pairing remains a desktop-only feature.
The [practical funding walkthrough](#zelcore-wallet-and-funds) below verifies an ETH send, a CoW connection, and receipt of native FLUX in the Chrome extension.

SSP remains a suitable alternative when we prefer the separate phone-approval step and are prepared to maintain two recovery backups.
Its two-key signing model differs from Zelcore's optional PIN-based d2FA.

> FluxNode management is an optional wallet feature for us: renting application hosting does not require operating a provider node or posting its collateral.

#### Flux ID and Application Ownership

**Flux ID is our public signing identity for Flux services.**
It lets FluxCloud recognize us and verify that we authorized an action, such as registering or updating an application.
My test wallet illustrates these three roles:

| Identifier from my test wallet | Purpose in the walkthrough |
| --- | --- |
| Flux ID: `1M6KG…Fsujz` | Sign in and identify the application owner. |
| Native FLUX address: `t1NUV…FYMq` | Hold FLUX and pay for hosting. |
| Ethereum address: `0x6ddb…de17` | Hold ETH and acquire the hosting funds. |

For modern seed-phrase accounts, Zelcore [creates Flux ID automatically and manages it through the account's recovery phrase](<https://docs.zelcore.io/docs/getting-started/understanding-zelcore-accounts/#fluxid-modern>).
My Flux ID uses **Bitcoin-style address encoding** and has a valid checksum.
Using that format for identity does not require buying Bitcoin or making a Bitcoin transaction.

A typical login works like this:

1. FluxCloud supplies a fresh challenge message.
2. Zelcore signs it with the key associated with our Flux ID.
3. FluxCloud verifies the signature and recognizes that identity.

Signing this login message does not itself broadcast a blockchain transaction or incur gas fees.
The [Flux API authentication flow](<https://docs.runonflux.io/fluxapi.md>) describes the challenge, signature, and verification steps.

For application ownership, consistency matters.
If we register our application under this Flux ID, we should return with that same identity to manage it.
Paying its hosting bill from a wallet is a separate operation.
The [walkthrough below](#find-the-flux-id) shows where to find the identifier in Zelcore.

### Acquiring the Funds We Need

#### Our Native FLUX Funding Path

Our target is **native FLUX in our own wallet before opening checkout**.
We will use the Zelcore account chosen above for the hosting payment.
Our [practical walkthrough](#zelcore-wallet-and-funds) funds its Ethereum account and compares a direct swap into native FLUX with the CoW route below.
Another route buys native FLUX through a service that supports Flux-mainnet withdrawals:

1. Obtain the wallet's **Flux-mainnet receiving address**.
2. Choose a purchase service or exchange that supports withdrawal on **Flux mainnet**.
3. Withdraw native FLUX to that address and wait for it to arrive.
4. Keep enough for the hosting quote and the native-FLUX transaction fee.

Flux's [wallet and purchasing page](<https://runonflux.com/wallets/>) provides starting points for finding services.
The withdrawal network matters as much as the asset name.
For example, [Kraken lists FLUX on Ethereum as an ERC-20 token](<https://support.kraken.com/articles/360000678446-cryptocurrencies-available-on-kraken>), which requires another conversion for our native-FLUX payment.

#### Can We Reuse CoW Swap?

**Yes, for the Ethereum trading step.**
I used [CoW Swap to acquire xDAI and xBZZ for Swarm](../publishing-ethereum-swarm-basics/#acquire-xdai-and-xbzz-with-cow-swap).
Here, an Ethereum trade can acquire **FLUX-ETH**, followed by a separate conversion to native FLUX:

```text
ETH on Ethereum
          |
          | CoW Swap: Ethereum trade
          v
FLUX-ETH on Ethereum
          |
          | Fusion / selected conversion provider
          v
Native FLUX in our Flux-mainnet wallet
          |
          | Hosting payment with the required memo
          v
FluxCloud application subscription
```

I connected the **Zelcore Chrome extension directly to CoW Swap** and obtained an **ETH → FLUX-ETH** quote in its interface.
The token was `0x720cd16b011b987da3518fbf38c3071d4f0d1495`, listed in [Flux's official parallel-asset table](<https://docs.runonflux.com/fluxnodes/claim-parallel-assets/>).
The [funding walkthrough](#compare-the-direct-swap-with-cow) records the comparison with Zelcore's direct conversion offer.

We can start with **ordinary ETH**.
CoW's [EthFlow mechanism](<https://docs.cow.fi/cow-protocol/tutorials/cow-swap/native>) wraps ETH into its ERC-20 form, WETH, and places the order through one on-chain transaction.
Wrapping is a 1:1 conversion on Ethereum, with an upfront gas fee; it does not move funds to another blockchain.
We do not need to acquire WETH separately first.

Using the same Zelcore Ethereum account lets it hold the ETH, receive FLUX-ETH, and fund the later conversion's Ethereum sending fee.
The native-FLUX receiving address belongs to the payout on Flux mainnet.

> Before trading, check the token contract against Flux's current [table](<https://docs.runonflux.com/fluxnodes/claim-parallel-assets/>), particularly during the announced contract migration.

For **FLUX-BSC**, the same distinction applies on BNB Smart Chain, with **BNB** paying its network fees.

The [conversion instructions](<https://docs.runonflux.com/fluxnodes/arcaneos-fluxnode/step-by-step-guide/configure-your-fluxnode/send-the-required-amount-of-flux-to-your-wallet/>) explain how to choose the source asset and native FLUX as the destination.
The Fusion offer must cover that exact route and amount.

The wallet's swap interface may also quote a direct conversion from an asset we already hold to native FLUX, removing the intermediate purchase of a parallel asset.

> Compare offers for the **same source amount**, including the **native FLUX received after all conversion steps**, the provider's minimum amount, and its completion rules.
> Budget the wallet's sending fees separately. Acquisition costs can exceed a month's small hosting bill, so the cheapest hosting allocation does not automatically make a multi-step funding route economical.

> **Have the native FLUX ready before opening the payment request.**
> Flux's [checkout guidance](<https://docs.runonflux.com/fluxcloud/marketplace/simplex/>) requires payment on Flux mainnet, including the supplied memo, within the payment window.
> It advises paying from our own wallet because exchange withdrawals can omit the memo or take longer than the **30-minute** window.

### Website over Time

Suppose we return a month later. The hostname still looks familiar, but what do we need to publish version 2, roll it back, or move to another provider?

| Operation | nginx with a replicated document root | IPFS with an ArNS name and a compatible gateway |
| --- | --- | --- |
| Publish the correction | Write the changed files through one instance. Check the bytes on all active instances and at the public hostname. | Import the new directory, pin its root CID, and verify external retrieval. Update the name and check the named URL. |
| Roll back | Restore the previous build to the document root and check replication again. | Point the name back to the previous CID. Its blocks must still be available from a provider. |
| Recover after losing the deployment | Redeploy from the saved app specification and image, restore the build, and check the domain. | Restore or reimport the publication on a reachable IPFS node. If it serves the same CID, the existing record can keep pointing there. |

For nginx I would keep the app specification, image digest, exact published builds, owner access, DNS settings, and subscription expiry.

For IPFS I would also record the root CID of each retained release, where it is pinned, and who can update the ArNS record.

Those records let us answer the following questions after a failure: Which revision should a reader receive, and where can we still retrieve its bytes?

## Other Flux Services and Virtual Machines

Currently, FluxCloud's documented application platform uses **Docker containers**.
I found no documented customer workflow for renting **Incus/LXC system containers** or **general-purpose virtual machines**.
The [published roadmap](<https://runonflux.com/timeline/>) does list a **VPS tier with real VMs and public IPs for H1 2027**; that is a development plan, rather than a service verified in this article.

Flux also offers several ways to deploy applications or consume services:

| Offering | What it provides |
| --- | --- |
| [Deploy with Git / Orbit](<https://docs.runonflux.com/fluxcloud/register-new-app/deploy-with-git/>) | Builds and runs applications from a Git repository, handling the runtime and dependencies for us. |
| [Marketplace](<https://docs.runonflux.com/fluxcloud/marketplace/>) and [WordPress hosting](<https://docs.runonflux.com/fluxcloud/wordpress/>) | Application templates and dedicated interfaces for websites, game servers, automation tools, and other workloads. |
| [FluxDrive](<https://docs.runonflux.com/fluxcloud/fluxdrive/>) | Managed IPFS file storage through a browser and API, with the directory-publication limitation discussed earlier. |
| [Shared Database](<https://docs.runonflux.com/fluxcloud/shared-database/>) | Replicated database hosting; MySQL is the currently documented supported engine. |

The [ArcaneOS VM installation guide](<https://docs.runonflux.com/fluxnodes/arcaneos-fluxnode/step-by-step-guide/create-a-virtual-machine/>) describes running a **provider's FluxNode inside a VM** on a hypervisor such as Proxmox.
Similarly, the [legacy LXC guide](<https://docs.runonflux.com/fluxnodes/legacy-fluxnode/advanced-topics/fluxnode-lxc-permission-fix/>) concerns a provider hosting a FluxNode in LXC.
These describe supplying infrastructure to Flux; our Docker application deployments consume that infrastructure.

Older ecosystem descriptions also mention **FluxEdge**, the CPU/GPU rental marketplace, and **FluxCore**, its provider agent.
The [current shutdown notice](<https://docs.runonflux.com/fluxedge-fluxcore-shutdown/>) says both services were shut down following a **4 November 2026** security incident.
It explicitly states that **FluxCloud, FluxOS, FluxNodes, and the Flux blockchain were unaffected**.


## Zelcore Wallet and Funds

We begin by funding the wallet that will pay for hosting.
I used the **Zelcore Chrome extension** and converted ETH directly into native FLUX through [ChangeHero](https://changehero.io/).
I also connected that wallet to [CoW Swap](https://swap.cow.fi/) and compared its quote without executing the CoW trade.
Prices, provider availability, minimum amounts, and fees below describe my run; check the current offers when following along.

### Install the Zelcore Browser Extension

Open [Zelcore's browser-extension download page](<https://zelcore.io/browser-extension>) and follow its Chrome Web Store link.
Chrome, Brave, and Edge use the [same official listing](<https://chromewebstore.google.com/detail/zelcore/khpdakhaigcopakcondjleibgpdjpmck>).
Create a dedicated wallet for the experiment and back up its recovery phrase before adding funds.

In the portfolio, enable **Ethereum (ETH)** and **Flux (FLUX)** through **Manage Assets** if they are missing.
For the CoW comparison, also find **FLUX-ETH**, Flux's ERC-20 token on Ethereum.

The [asset-support table](<https://zelcore.io/ecosystem/assets>) caused some confusion: when checked, its Extension column marked even FLUX, Bitcoin, and Ethereum as unsupported.
The installed extension nevertheless let me send ETH, connect to CoW, and receive native FLUX.
The completed transactions below establish those capabilities for this experiment.

### Find the Flux ID

Open **Apps → Flux ID** to reach the **Security Area**.
Record the public Flux ID for the account we intend to use as the application owner.
My test wallet showed:

```text
1M6KGX5x9CNqVFKGv9Tq3HwauVmhWFsujz
```

This is the [public signing identity described above](#flux-id-and-application-ownership).
The **Sign message** button lets Zelcore produce a signature with its associated key.
A service can verify that signature against the Flux ID without receiving the private key.

At the time of my test, the status panel showed:

* **Flux ID d2FA: Inactive** - optional additional PIN protection was off; the Flux ID itself already existed.
* **Easy Login: Active** - Zelcore's convenience login feature was enabled.

These are separate settings.
The **Flux ID d2FA** button configures additional PIN checks for selected actions, such as logging into Zelcore, sending funds, or signing messages.
Enabling d2FA involves a small native-FLUX transaction that records encrypted settings on the Flux blockchain.
The PIN checks operate inside Zelcore and do not change the underlying wallet keys.
See [Zelcore's d2FA guide](<https://docs.zelcore.io/docs/security/d2fa/>) for the setup and recovery implications.

### Identify the Receiving Addresses

Zelcore represents native FLUX and its parallel assets as **separate portfolio entries**.
We select the asset and press **Receive**, rather than relying on a global network selector like MetaMask's.
I used Zelcore's **Payments** wallet for both assets; select the corresponding Ethereum account when connecting your wallet to CoW.

| Asset entry | Network for the transfer | Receiving address in my test wallet |
| --- | --- | --- |
| Ethereum / ETH | Ethereum mainnet | `0x6ddb10adebd51190465a314767155f757a88de17` |
| FLUX-ETH | Ethereum mainnet | The same Ethereum address for this account |
| Flux / FLUX | Flux mainnet | `t1NUVvzePU566AHQspTPvjuKTk28yrEFYMq` |

These public addresses and the Flux ID above belong to my **test wallet** and are shared to make the example traceable; **use your own wallet's addresses when following along**.
The native-FLUX address starts with `t1`, as described in [Zelcore's FLUX guide](<https://docs.zelcore.io/docs/guides/flux-wallet-guide/#receiving-flux>).
Ethereum addresses start with `0x` followed by 40 hexadecimal characters.
Other EVM chains share that address format, so `0x` alone does not establish the network: our ETH funding transfer must use **Ethereum mainnet**.

### Fund the Ethereum Account

I first considered transferring about US$10 in ETH.
However, the direct conversion's quoted minimum was **0.006023 ETH**, itself about US$10 at the time.
Funding exactly that amount would leave little room for the sending fee or a change in the minimum.

I therefore transferred **0.01 ETH**, approximately **US$16.60**, into the Zelcore Ethereum address.
The sending wallet's transfer fee was additional.
I planned to exchange **0.0075 ETH** and leave **0.0025 ETH before fees** available in Zelcore.
That reserve was a buffer, not a prediction of the gas bill.

To repeat this step, open **Ethereum → Receive**, copy your `0x` address, and send ETH to it on **Ethereum mainnet**.
Wait until the balance appears before continuing.

> The `t1…` address belongs to the later native-FLUX payout, so it is not the address for this ETH transfer.

### Compare the Direct Swap with CoW

We can inspect both routes without committing to either swap.
In Zelcore, open **Swap**, select ETH as the selling asset and **native FLUX** as the receiving asset, and enter **0.0075 ETH**.
Select **Next step** to inspect the available providers and their quoted outputs.
The [swap guide](<https://docs.zelcore.io/docs/guides/swaps-fees-and-limits/>) explains **Show Pair Limits**, the provider list, and the transaction summary.

For the alternative, open [CoW Swap](<https://swap.cow.fi/>), connect Zelcore, and verify that the connected account matches the wallet's Ethereum receiving address.
Select **Ethereum** for the trade, **ETH** as the source, and the FLUX token with contract address:

```text
0x720cd16b011b987da3518fbf38c3071d4f0d1495
```

Check that contract against [Flux's official parallel-asset table](<https://docs.runonflux.com/fluxnodes/claim-parallel-assets/>).
CoW may label it simply FLUX; it is **FLUX-ETH on Ethereum**, which would still require conversion into native FLUX.
Enter the same **0.0075 ETH** and inspect the quote without approving an order or transaction.

My quote comparison produced:

| Route | Quoted output for 0.0075 ETH | Further conversion needed? |
| --- | --- | --- |
| CoW Swap | **222.71 FLUX-ETH** | Yes, FLUX-ETH → native FLUX through Fusion or another provider |
| ChangeHero through Zelcore | **238.695 native FLUX** | No |

The direct offer already returned more FLUX before counting the CoW route's additional conversion costs.
During my comparison, a separate Fusion quote deducted **10 FLUX** for converting FLUX-ETH into native FLUX; that charge was another quote, not a transaction I executed.
I therefore chose ChangeHero's direct offer.

We can start the CoW route with ordinary ETH.
Its [EthFlow mechanism](<https://docs.cow.fi/cow-protocol/tutorials/cow-swap/native>) handles wrapping ETH and placing the order through one on-chain transaction, with an upfront ETH gas fee.
There is no need to acquire WETH separately first.
The later FLUX-ETH transfer would also require ETH for gas, which is another reason to retain some ETH in the account.

### Execute the Direct Conversion

In Zelcore's **Swap** interface:

1. Select the funded **ETH** account, enter **0.0075 ETH**, and choose **native FLUX** as the destination asset.
2. Select **Next step** and choose the **ChangeHero** offer we want to use.
3. Open its transaction summary and check the ETH amount, expected FLUX output, rate type, and sending fee.
   The receiving address must be our native-FLUX `t1…` address.
4. Confirm that the remaining ETH covers the displayed sending fee, then select **Swap Now** and approve any requested wallet confirmation.
5. Keep the order ID and the transaction details so we can follow the exchange and verify its result.

My order showed **0.0075 ETH → 238.695 FLUX**, initially with status **NEW**.

An order appearing in the history is not yet proof that the destination funds have arrived.
My order details initially showed **NEW**, **Fee: Not available**, and `???` for both transaction IDs.

### Track Completion and Verify the Payout

Press **Track Exchange** in those details.
For my order, it opened [ChangeHero's status page](<https://changehero.io/exchange-transaction/processing?id=reei9nhw7dfv8fcgnj>), which reported that the transaction was completed.
Also check the outgoing ETH transaction and the incoming native-FLUX transaction independently.
If an order remains pending, the provider's tracker helps distinguish waiting for a deposit, confirmations, exchange processing, and payout; Zelcore's [troubleshooting guide](<https://docs.zelcore.io/docs/guides/troubleshooting-fusion-swap-issues/>) describes those stages.

My order was created at **17:36:35 CET on 2026-11-29**.
The native-FLUX payout was included in a block timestamped **17:40:04 CET**, approximately **3 minutes 29 seconds** later.

My final transaction records were:

| Item | Confirmed amount |
| --- | --- |
| ETH sent to the exchange | **0.0075 ETH** |
| Ethereum transaction fee | **0.000042 ETH** |
| Native FLUX received | **238.756 FLUX** |
| ETH remaining from the initial 0.01 ETH | **0.002458 ETH** |

> Transaction receipts:
>
> * [Ethereum deposit transaction](<https://etherscan.io/tx/0x2698f0bd71d8130006cb10237164facf0e58131fc91c5d156d68c43e3d0c5b36>)
> * [Native-FLUX payout transaction](<https://explorer.runonflux.io/tx/9080f6e0a9205d70b4204dabb16b3f77d12e7214f6107aea9dc77341887e768e>)

The actual payout was slightly higher than the initial estimate of 238.695 FLUX.
My portfolio after completion showed both the **238.756 native FLUX** and the remaining **0.002458 ETH**.

### What Did Acquiring the FLUX Cost?

At order creation, Zelcore valued the **0.0075 ETH at about US$12.46** and the expected FLUX output at **US$12.01**.
The difference was approximately **US$0.45**, or **3.6%** of the displayed input value.
We can use that as an estimate of exchange costs relative to the wallet's price feed, but it does not provide an exact fee breakdown.
Zelcore's [fee explanation](<https://docs.zelcore.io/docs/guides/swaps-fees-and-limits/#what-a-swap-costs>) says that the quoted rate includes provider and partner fees, while the source-chain sending fee is paid separately from the wallet.

The Ethereum transaction fee I paid was **0.000042 ETH**, approximately **US$0.07** at the ETH price used for that comparison.
Together, these give an approximate acquisition cost of **US$0.52**, excluding the earlier transfer into Zelcore.

I now have native FLUX in my wallet for the hosting payment, without having needed the intermediate FLUX-ETH purchase and Fusion conversion.

## Choosing the Tools

The wallet and funding steps above are shared preparation for both publishing routes.
Now we need tools for deploying the application, supplying its files, and checking the result.
As in the [Swarm walkthrough](../publishing-ethereum-swarm-basics/#choosing-the-tools), the goal is **a CLI that prepares an operation and asks our wallet to authorize it**.
The private signing keys should stay in the wallet.

### The CLI and the Flux API

For the initial experiments, we will use the [Flux HTTP API](<https://docs.runonflux.io/fluxapi.md>) with small local helpers:

| Tool | Role |
| --- | --- |
| `curl` | Send API requests to validate and price an application specification, submit authorized operations, and inspect deployment state. |
| `jq` | Inspect JSON responses and extract identifiers and quoted amounts. |
| Node.js | Prepare exact message bytes, encode wallet requests, and handle signing callbacks where an adapter is needed. |
| Zelcore | Hold the Flux ID and payment keys, present authorization requests, and sign approved operations. |

<br>

The application's JSON specification remains an editable local file.
The API supplies the deployment operations; the helper coordinates them with the wallet.
We can inspect the requests and responses as we work through the nginx and IPFS examples.

The `flux-cli` shipped with the [Flux blockchain daemon](<https://github.com/RunOnFlux/fluxd>) is a blockchain RPC client, rather than the equivalent of Swarm CLI for publishing a website.
We do not need to operate that daemon merely to rent hosting.
The [Flux Cloud MCP server](<https://github.com/RunOnFlux/flux-cloud-mcp>) also offers deployment and management tools, but its current signing path takes private keys, which made it unsuitable for my experiment.

### Ask the Wallet to Sign

We need two kinds of authorization:

* **Flux ID message signatures** for login and application registration or updates.
* **Native-FLUX payments** carrying the required application-message hash for hosting.

The [browser-web3-signer](<https://github.com/nikicat/browser-web3-signer/tree/v0.13.0>) setup from the Swarm article is a useful model.
Its EVM requests use an Ethereum account; that does not automatically select the Bitcoin-style Flux ID I recorded in Zelcore.
The tool also has Bitcoin-wallet support, but Bitcoin address encoding alone does not establish compatibility with Zelcore's Flux ID interface or native-FLUX transactions.

Zelcore provides another candidate transport: the [documented `zel:` protocol](<https://github.com/ZelCore-io/Zelcore/blob/38ab36de642a3d45c9b2f09ee69ae471fd033884/ZelProtocolSpecifications.md>).
Its `sign` action asks Zelcore to sign a supplied message with the Flux ID and can return the address, message, and signature to an HTTP callback.
Its `pay` action opens a payment request with the asset, recipient, amount, and message filled in for review.
For native FLUX, the documented asset identifier is `zelcash`, its former name.

The intended flow is:

```text
Local CLI helper prepares a request
                |
                v
Zelcore displays the operation
                |
         we approve or reject
                |
                v
Signature returned / payment broadcast
                |
                v
CLI verifies the result and continues
```

The protocol specification documents desktop and mobile support.
The experiment below verifies **Zelcore Desktop as a bridge between the CLI and our wallet**, alongside the browser extension.
The [FluxCloud frontend](<https://github.com/RunOnFlux/fluxos-frontend/blob/68937d67781498a473cfbc078436de448f969227/src/utils/walletService.js#L945-L1008>) checks for two browser interfaces: `window.zelcore.sign(message)` and `window.zelcore.protocol(zelUrl)`.
The latter passes a `zel:` request through the extension, so using that protocol does not itself require Zelcore Desktop.
In my first attempt, the probe expected `sign()`, but Chrome's Console showed that my extension exposed `protocol()` instead.
Unlocking the wallet could not add the missing method; the probe needed to use the interface actually available.
My successful CoW connection verified the extension's Ethereum interface, not this Flux ID signing path.

Before relying on an adapter, we need to test a harmless message-signing request, verify the returned signature against our recorded Flux ID, and check rejection and cancellation handling.
For a payment request, the full application-message hash must survive as the transaction's memo.
The signing probe below verifies the browser-extension and Desktop message-signing paths.
The nginx walkthrough then uses those transports for actual login and application registration, and verifies the native-FLUX hosting payment on chain.

#### Signing Experiment: Extension First, Desktop Second

Before deploying nginx, we can test the signing handoff with a message that **does not log in, register an application, or send funds**.
The [local signing probe on GitHub Gist](<https://gist.github.com/cs224/d8a1b7ec1f58e073c386e30ec204f5e7>) starts a receiver on `127.0.0.1`, generates a fresh test message, and opens neither the wallet nor a browser automatically.
We open the printed URL ourselves and choose when to ask Zelcore to sign.
Only a signature that verifies against the **exact message and expected Flux ID** produces a successful receipt.

Use **Node.js 20 or newer** and prepare a directory for this experiment:

```bash
flux_signing_dir="$HOME/tmp/publishing-flux-basics/signing"
install -d "$flux_signing_dir/records"
cd "$flux_signing_dir"
npm install --save-exact --ignore-scripts bitcoinjs-message@2.2.0
```

Download the [probe script from the gist](<https://gist.github.com/cs224/d8a1b7ec1f58e073c386e30ec204f5e7#file-flux-signing-probe-mjs>) into that directory.
This command selects a fixed gist revision so we use the same script as this experiment:

```bash
curl --fail --location --output flux-signing-probe.mjs \
  'https://gist.githubusercontent.com/cs224/d8a1b7ec1f58e073c386e30ec204f5e7/raw/6655401a7db51b3203e0612024d6f32f9495c8eb/flux-signing-probe.mjs'
```

The verifier uses [`bitcoinjs-message` 2.2.0](<https://github.com/bitcoinjs/bitcoinjs-message/tree/v2.2.0>), whose default Bitcoin-message format matches [Flux v8.25.0's verification implementation](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/utils/bitcoinMessage.js>).
The commands below use **my public test-wallet Flux ID**; substitute your own Flux ID when following along.

Start with the browser extension's protocol interface:

```bash
node flux-signing-probe.mjs \
  --flux-id 1M6KGX5x9CNqVFKGv9Tq3HwauVmhWFsujz \
  --mode extension-protocol \
  --out records/extension-protocol-signature.json
```

Open the printed local URL in the **Chrome profile containing Zelcore**.
Unlock the intended wallet account, click **Sign with Zelcore extension**, and review the displayed message in the wallet before approving it.
The page calls `window.zelcore.protocol(zelUrl)` with an explicit `action=sign`, the test message, and a local HTTP callback.
After approval, the wallet should POST the signed result to that callback.
On success, the terminal prints a receipt with `"status": "verified"`, the expected Flux ID, the exact message, and its signature, and saves the same JSON to `records/extension-protocol-signature.json`.
The process exits successfully only after verification.
The protocol method's promise can remain pending while the HTTP callback delivers the result, so the page may continue to show a waiting message: check the terminal for the verified receipt.

If the page reports that `window.zelcore.protocol` is unavailable, check the browser profile and the extension's access to that page, then reload.
Chrome's Console lets us check `typeof window.zelcore?.protocol` and `typeof window.zelcore?.sign` separately.
My test page returned `"function"` for `protocol` and `"undefined"` for `sign`.
If another installation exposes the direct `sign()` method, the probe's separate `--mode extension` tests that method and returns its result through the page.
An available method establishes an entry point; only a verified signature establishes that the complete signing handoff works.

Repeat the test with a fresh `--out` filename and **reject** the request in Zelcore.
A rejection reported through the extension interface must end without a successful receipt.
If dismissing the wallet's internal signing dialog leaves the request pending, cancel it explicitly with **Cancel experiment** on the local page or **Ctrl+C** in the terminal.
The default five-minute timeout also ends without a receipt.
Close any remaining wallet prompt before starting another attempt; every new run generates a different message.
Existing output files are never overwritten.

To compare the desktop transport, use the [official Zelcore Desktop download](<https://zelcore.io/wallet>), open the same test account there, and check that **Apps → Flux ID** shows the expected identifier.
I installed the Debian package, which registered `zelcore.desktop` as the system's `zel:` handler.
On Linux, we can inspect that registration with:

```bash
xdg-mime query default x-scheme-handler/zel
# zelcore.desktop
```

> **Three interfaces in Zelcore Desktop**
>
> Zelcore supports several blockchain ecosystems, each with its own wallet requests.
> The following distinctions apply to Desktop **8.43.0**, which I used for this experiment:
>
> | Interface | What the application asks the wallet to do |
> | --- | --- |
> | **Zelcore Server**, port `9467` | Share Kadena account information or approve and sign a Kadena transaction through an HTTP API. |
> | **Wallet Adapter** | Connect a Solana application to the wallet through Zelcore's Solana adapter integration. |
> | **`zel:?action=sign`** | Display a message for approval, sign it with the Flux ID, and optionally return the result to an HTTP callback. This is our Desktop route. |
>
> <br>
>
> **Kadena and its wallet requests.**
> [Kadena](<https://docs.zelcore.io/docs/guides/kadena-kda-guide/>) is a separate blockchain ecosystem whose Chainweb network supports smart contracts written in [Pact](<https://github.com/kadena-io/pact>).
> Its native coin, **KDA**, pays transaction fees.
> A Kadena application might ask which Kadena accounts we want to use, or ask us to approve a transaction transferring KDA or calling a smart contract.
>
> For the latter, the application sends a JSON request to the wallet's `POST /v1/sign` endpoint on port `9467`.
> That request describes the Pact code to execute, its input data, the chain, the permissions the signature should grant, and transaction settings such as the gas limit.
> The wallet presents the operation for approval and returns a signed transaction that the application can submit to the Kadena network.
> This is the [Kadena Wallet Signing API](<https://kadena-io.github.io/signing-api/>): its `/v1/sign` name refers to Kadena transaction signing, rather than our Flux ID message-signing operation.
>
> **Kadena's status (October 2026).**
> [Zelcore's status note](<https://docs.zelcore.io/docs/guides/kadena-kda-guide/>) reports that **Kadena LLC ended operations on 21 October 2025**, while the blockchain continued through the independent, community-run [Kadena Community Edition](<https://kda-chain.org/>).
> Existing addresses, keys, and balances remained valid without a wallet migration.
> Several exchanges delisted KDA, so check an exchange's current KDA support before depositing there.
>
> **The Solana Wallet Adapter.**
> The panel describes the Solana integration through `link.zelcore.io`.
> A [Solana wallet adapter](<https://github.com/anza-xyz/wallet-adapter>) gives a Solana application a standard way to connect a wallet and request supported signatures, such as approving a Solana transaction.
> The wallet uses its Solana account for those requests.
>
> **Our Flux ID handoff.**
> The registered URL scheme is **`zel:`**, much as `mailto:` selects a mail application.
> Our link has the form `zel:?action=sign&message=...&callback=...`, with the message and callback URL encoded as query parameters.
> When we open it, the operating system passes the URL to the registered Zelcore application.
> Zelcore interprets `action=sign` and displays the supplied message for our approval.
> After approval, it signs with the Flux ID key and POSTs the **address, message, and signature** to our local receiver, following the [Zel protocol specification](<https://github.com/ZelCore-io/Zelcore/blob/38ab36de642a3d45c9b2f09ee69ae471fd033884/ZelProtocolSpecifications.md>).
> The CLI verifies those fields before continuing; the private key stays in the wallet.
>
> The **Zelcore Server** switch controls the Kadena HTTP service independently of this URL handler.
> We can use our Flux ID signing flow with that switch off, without acquiring KDA or connecting a Solana application.

Start a separate attempt:

```bash
node flux-signing-probe.mjs \
  --flux-id 1M6KGX5x9CNqVFKGv9Tq3HwauVmhWFsujz \
  --mode desktop \
  --out records/desktop-signature.json
```

Open the new local URL and click **Open Zelcore Desktop**.
This invokes a `zel:?action=sign` link with the test message and a local HTTP callback.
The operating system passes the link to Desktop; this mode does not call the browser extension's signing interface.
Allow the browser to open Zelcore if prompted.
Check which application actually handles the link, approve the message in that wallet, and look for the verified receipt in the terminal.
The receiver accepts the `address`, `message`, and `signature` fields defined by the protocol's form-encoded callback.
If the wallet displays a signature but no callback arrives, the automated return path is still unverified.

In my tests, **both the browser-extension and Desktop round trips succeeded.**
I first used the extension's `protocol()` interface, then approved a separate fresh message in **Zelcore Desktop 8.43.0**, installed from its Debian package.
Both returned HTTP callbacks whose Bitcoin-message signatures verified against my Flux ID, `1M6KGX5x9CNqVFKGv9Tq3HwauVmhWFsujz`, and their exact test messages.
Each run saved a verified receipt and exited successfully.
This confirms two working ways for the CLI to obtain a Flux ID signature while the signing key stays in Zelcore.

## Learning Flux Nginx by Foot

We will publish the same two-file website as in the Swarm experiment, then change its HTML while nginx keeps running.
The server image and resource allocation stay fixed; publishing changes the files in the replicated document root.
The commands below use one Bash session with Node.js 20 or newer, Python 3, `curl`, and `jq`.

I used the application name **`cs224fluxnginx`** and the public test-wallet Flux ID recorded above.
Choose your own available application name and Flux ID when following along.
Keep the experiment outside Git: a signed login challenge and its signature together can authorize API requests.
If resuming an existing experiment, retain its `state/` and `records/` rather than starting another registration or payment.

### Prepare the Mini Website

Create a working directory and install the signature verifier:

```bash
flux_nginx_dir="$HOME/tmp/publishing-flux-basics/nginx"
umask 077
install -d "$flux_nginx_dir"/{site,tools,records,state,builds/v1}
cd "$flux_nginx_dir"

flux_app=cs224fluxnginx
flux_id=1M6KGX5x9CNqVFKGv9Tq3HwauVmhWFsujz
flux_api=https://23-88-0-56-16127.node.api.runonflux.io

npm install --prefix tools --save-exact --ignore-scripts bitcoinjs-message@2.2.0
curl --fail --location --output tools/flux-wallet-sign.mjs \
  'https://gist.githubusercontent.com/cs224/d8a1b7ec1f58e073c386e30ec204f5e7/raw/78d6ffea4f0313713180c0975e75ff34b74c1141/flux-wallet-sign.mjs'
curl --fail --location --output tools/flux-wallet-pay.mjs \
  'https://gist.githubusercontent.com/cs224/d8a1b7ec1f58e073c386e30ec204f5e7/raw/78d6ffea4f0313713180c0975e75ff34b74c1141/flux-wallet-pay.mjs'
```

These helpers live in the [companion gist](<https://gist.github.com/cs224/d8a1b7ec1f58e073c386e30ec204f5e7>).
The earlier probe generates a harmless test message; `flux-wallet-sign.mjs` instead signs the exact bytes of a supplied file and displays the operation's purpose.
It verifies and saves the signature; API submission remains a separate step.
The payment helper opens Zelcore's payment form for review and leaves authorization and broadcasting to the wallet.

The `flux_api` above is the particular HTTPS FluxNode endpoint I used, running **Flux 8.25.0**.
The shared `https://api.runonflux.io` endpoint is useful for discovery; for the following login and registration steps, keep using the same selected node.
If that node is unavailable, select another healthy node and obtain a fresh login challenge there.

Create the website. The stylesheet is identical to the Swarm example:

```bash
cat > site/index.html <<'HTML'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Publishing on Flux by Foot</title>
  <link rel="stylesheet" href="style.css">
</head>
<body>
  <main>
    <p class="kicker">Distributed hosting experiment</p>
    <h1>Hello from Flux</h1>
    <p>This is version 1 of a tiny website served by nginx on Flux.</p>
  </main>
</body>
</html>
HTML

cat > site/style.css <<'CSS'
:root {
  font-family: system-ui, sans-serif;
  color: #202124;
  background: #edf1f5;
}

body {
  min-height: 100vh;
  margin: 0;
  display: grid;
  place-items: center;
}

main {
  width: min(36rem, calc(100% - 4rem));
  padding: 2rem;
  border: 0.2rem solid #5b3cc4;
  border-radius: 1rem;
  background: white;
}

.kicker {
  color: #5b3cc4;
  font-weight: 700;
  letter-spacing: 0.08em;
  text-transform: uppercase;
}
CSS

cp site/index.html site/style.css builds/v1/
sha256sum builds/v1/index.html builds/v1/style.css
```

My two files totalled **853 bytes**.
I also checked the pinned nginx image locally: replacing version 1 with version 2 changed the served HTML without changing the container's process ID or start time.
The following deployment checks whether that workflow also works across Flux's replicas.

### Describe the nginx Application

The [official nginx image](<https://github.com/docker-library/docs/blob/master/nginx/README.md>) serves its document root at `/usr/share/nginx/html`.
I pinned the multi-platform image digest behind `nginx:stable`; the downloaded image reported **nginx 1.30.8**.
That keeps our server image fixed while we update the website files.

Write the complete v8 specification, substituting the application name and owner from our shell variables:

```bash
jq --arg name "$flux_app" --arg owner "$flux_id" \
  '.name = $name | .owner = $owner' > app-spec.input.json <<'JSON'
{
  "version": 8,
  "name": "cs224fluxnginx",
  "description": "Static website publishing experiment with nginx and replicated storage",
  "owner": "1M6KGX5x9CNqVFKGv9Tq3HwauVmhWFsujz",
  "compose": [
    {
      "name": "web",
      "description": "nginx serving website files from a replicated document root",
      "repotag": "nginx:stable@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9",
      "ports": [31080],
      "containerPorts": [80],
      "domains": [""],
      "environmentParameters": [],
      "commands": [],
      "containerData": "r:/usr/share/nginx/html",
      "cpu": 0.5,
      "ram": 500,
      "hdd": 5,
      "repoauth": ""
    }
  ],
  "instances": 3,
  "contacts": [],
  "geolocation": [],
  "expire": 88000,
  "nodes": [],
  "staticip": false,
  "enterprise": false
}
JSON
```

The additional fields complete the illustrative specification from the concepts section.
The empty `domains` entry leaves the automatic Flux hostname available; `repoauth` is empty because this is a public image.
`commands` and `environmentParameters` need no overrides.
`staticip: false`, empty placement lists, and `enterprise: false` describe an ordinary application without a dedicated static IP or a provider restriction.

`expire: 88000` requests **one subscription month in blocks** under the current network rules.
After Flux's block-time change, the pricing implementation multiplies the earlier 22,000-block month by four.
Use the current network rules when reproducing this; expiry is ultimately a block-height condition.

> See [Flux v8.25.0's subscription-length calculation](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/utils/appSpecHelpers.js#L379-L387>).

Validate the specification before signing it:

```bash
curl --fail --silent --show-error \
  --header 'Content-Type: text/plain' \
  --data-binary @app-spec.input.json \
  "$flux_api/apps/verifyappregistrationspecifications" \
  > records/validation-response.json

jq -e 'if .status == "success" then .data else error(.data.message) end' \
  records/validation-response.json > app-spec.json

curl --fail --silent --show-error \
  --header 'Content-Type: text/plain' \
  --data-binary @app-spec.json \
  "$flux_api/apps/calculatefiatandfluxprice" > records/quote-response.json

jq -e 'if .status == "success" then .data else error(.data.message) end' \
  records/quote-response.json
```

Stop if a check fails.
The Flux API can return HTTP 200 with `status: "error"`, so `curl --fail` alone does not establish success.
Keep the **formatted specification returned by validation**: its serialization determines the message the owner signs.
I initially received a quote of **US$0.99 / 19.44 FLUX** for all three instances; refreshing the quote before payment changed the coin amount to **19.39 FLUX**.

### Register and Pay for Hosting

#### Log In to the Selected FluxNode

When refreshing an expired session, first move the previous `state/login-*` files and `state/auth-header.txt` into a private, dated backup directory.
The signing helper and header writer refuse to overwrite existing outputs; preserve the registration and payment records while refreshing the login.

Fetch the node's login challenge and preserve its exact string, without adding a newline:

```bash
curl --fail --silent --show-error "$flux_api/id/loginphrase" \
  > state/login-challenge.json
jq -ejr 'if .status == "success" then .data else error(.data.message) end' \
  state/login-challenge.json > state/login-message.txt

node tools/flux-wallet-sign.mjs \
  --flux-id "$flux_id" \
  --message-file state/login-message.txt \
  --purpose "Log in to the selected Flux node at $flux_api for $flux_app; no registration or hosting payment" \
  --mode extension-protocol \
  --out state/login-signature.json
```

Open the printed local URL and approve the message in Zelcore.
Unlike the earlier test message, this signature authorizes a real login.
Use `--mode desktop` if choosing the Desktop handoff instead.
After verification, submit the login and prepare the encoded authentication header:

```bash
jq '{zelid: .fluxId, loginPhrase: .message, signature: .signature}' \
  state/login-signature.json > state/login-request.json

curl --fail --silent --show-error \
  --header 'Content-Type: text/plain' \
  --data-binary @state/login-request.json \
  "$flux_api/id/verifylogin" > state/login-response.json
jq -e '.status == "success"' state/login-response.json

node --input-type=module <<'JS'
import { readFileSync, writeFileSync } from 'node:fs';
const login = JSON.parse(readFileSync('state/login-request.json', 'utf8'));
writeFileSync('state/auth-header.txt',
  'zelidauth: ' + new URLSearchParams(login).toString() + '\n',
  { flag: 'wx', mode: 0o600 });
JS
```

Pass that header as a file to `curl`, keeping its contents out of the command line.
The signature contains characters such as `+`, `/`, and `=`; URL encoding is necessary for the `zelidauth` header.

#### Sign and Submit the Application Specification

There are two version numbers again: **message version 1** wraps our **specification version 8**.
The signed message is `fluxappregister` + `1` + the compact JSON specification + the timestamp, in that order.
Prepare those bytes once:

```bash
node --input-type=module <<'JS'
import { readFileSync, writeFileSync } from 'node:fs';
const spec = JSON.parse(readFileSync('app-spec.json', 'utf8'));
const request = {
  type: 'fluxappregister', version: 1,
  appSpecification: spec, timestamp: Date.now(),
};
const message = request.type + request.version
  + JSON.stringify(spec) + request.timestamp;
writeFileSync('state/registration-unsigned.json', JSON.stringify(request), { flag: 'wx' });
writeFileSync('state/registration-message.txt', message, { flag: 'wx' });
JS

node tools/flux-wallet-sign.mjs \
  --flux-id "$flux_id" \
  --message-file state/registration-message.txt \
  --purpose "Authorize registering $flux_app with its reviewed configuration on Flux; hosting payment follows separately" \
  --mode extension-protocol \
  --out state/registration-signature.json
```

Review the specification before approving it in Zelcore.
The timestamp and exact message must remain unchanged when attaching the signature and submitting the request:

```bash
node --input-type=module <<'JS'
import { readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
const request = JSON.parse(readFileSync('state/registration-unsigned.json', 'utf8'));
const signed = JSON.parse(readFileSync('state/registration-signature.json', 'utf8'));
const message = request.type + request.version
  + JSON.stringify(request.appSpecification) + request.timestamp;
if (signed.status !== 'verified' || signed.message !== message
    || signed.fluxId !== request.appSpecification.owner) {
  throw new Error('Signature receipt does not match the registration');
}
request.signature = signed.signature;
writeFileSync('state/registration-request.json', JSON.stringify(request), { flag: 'wx' });
writeFileSync('records/expected-app-message-hash.txt',
  createHash('sha256').update(message + signed.signature).digest('hex') + '\n',
  { flag: 'wx' });
JS

curl --fail --silent --show-error \
  --header @state/auth-header.txt \
  --header 'Content-Type: text/plain' \
  --data-binary @state/registration-request.json \
  "$flux_api/apps/appregister" > records/registration-response.json

jq -er 'if .status == "success" then .data else error(.data.message) end' \
  records/registration-response.json > records/app-message-hash.txt
test "$(cat records/app-message-hash.txt)" = "$(cat records/expected-app-message-hash.txt)"
```

The returned **application-message hash** is the value the payment must carry as its memo.
The network initially holds the signed registration as a temporary message; a confirmed hosting payment makes it a paid application.
I received this hash:

```text
ce8dc5e256ad1695f27765ac505faa27df85953fe0a77a7373cc355ff39607df
```

#### Test the Image before Paying

Flux can test the pending registration by its message hash:

```bash
flux_message_hash=$(cat records/app-message-hash.txt)
curl --fail --silent --show-error --no-buffer \
  --header @state/auth-header.txt \
  "$flux_api/apps/testappinstall/$flux_message_hash" \
  > records/test-install-stream.json
```

This response contains consecutive JSON progress objects, including Docker's image-pull progress, rather than one JSON document.
Check its final result:

```bash
python3 - <<'PY'
from pathlib import Path
import json
remaining = Path('records/test-install-stream.json').read_text()
decoder = json.JSONDecoder()
last = None
while remaining.strip():
    remaining = remaining.lstrip()
    last, end = decoder.raw_decode(remaining)
    remaining = remaining[end:]
print(json.dumps(last, indent=2))
assert last and last.get('status') == 'success', 'Installation test did not succeed'
PY
```

My test pulled the pinned image and ended with `Flux App cs224fluxnginx successfully installed and launched`.

#### Pay with Native FLUX

Refresh the quote and obtain the network's current deployment recipient:

```bash
curl --fail --silent --show-error \
  --header 'Content-Type: text/plain' --data-binary @app-spec.json \
  "$flux_api/apps/calculatefiatandfluxprice" > records/payment-quote.json
curl --fail --silent --show-error "$flux_api/apps/deploymentinformation" \
  > records/deployment-information.json

node --input-type=module <<'JS'
import { readFileSync, writeFileSync } from 'node:fs';
const read = path => JSON.parse(readFileSync(path, 'utf8'));
const quote = read('records/payment-quote.json');
const deployment = read('records/deployment-information.json');
const spec = read('app-spec.json');
if (quote.status !== 'success' || deployment.status !== 'success') {
  throw new Error('Missing successful payment quote or deployment information');
}
writeFileSync('records/payment-request.json', JSON.stringify({
  appName: spec.name, quoteUSD: quote.data.usd,
  amount: quote.data.flux, address: deployment.data.address,
  message: readFileSync('records/app-message-hash.txt', 'utf8').trim(),
}, null, 2) + '\n', { flag: 'wx' });
JS

node tools/flux-wallet-pay.mjs --request-file records/payment-request.json
```

Open the local review page, choose the extension or Desktop, and check the **native-FLUX amount, recipient, network fee, and full 64-character memo** in Zelcore before sending.
The helper uses `coin=zelcash`, the native-FLUX identifier in the `zel:` protocol.
It cannot establish payment success from opening the wallet; we must check the transaction and Flux's paid application record.

I paid **19.39 FLUX** to `t3NryfAQLGeFs9jEoeqsxmBN2QLRaRKFLUX`.
The [confirmed payment transaction](<https://explorer.flux.zelcore.io/tx/e159121c29ab8ce4f5e4d0ce0a1a7d907ea9e0ae39bb04b7d55698a6836f6807>) contains the complete application-message hash in its `OP_RETURN` output.
The network fee was **0.00001495 FLUX**.
Flux then returned the application as a paid specification at block **3,171,203**.

### Publish and Verify the Files

Find the nodes hosting our application:

```bash
curl --fail --silent --show-error "$flux_api/apps/location/$flux_app" \
  > records/locations.json
jq -e '.status == "success" and (.data | length) == 3' records/locations.json
jq '.data[] | {ip, runningSince}' records/locations.json
```

The location list is a discovery result, rather than proof that each container has passed its storage-readiness checks.
In my first per-node inspection, two containers were still `created`, while the seed copy was already `running`.
That was the `r:` startup coordination from the concepts section in action.

I selected the ready seed on **`151.237.94.189:16157`** for the upload.
Choose a ready instance from your own location list; the following URL is its HTTPS API endpoint:

```bash
flux_upload_api=https://151-237-94-189-16157.node.api.runonflux.io

curl --fail --silent --show-error "$flux_upload_api/apps/promotedfolders" \
  > records/upload-node-storage.json
jq -e --arg folder "fluxweb_$flux_app" \
  '.status == "success" and .data.ready and (.data.folders | index($folder) != null)' \
  records/upload-node-storage.json

curl --fail --silent --show-error --header @state/auth-header.txt \
  --get --data-urlencode "appname=web_$flux_app" \
  "$flux_upload_api/apps/appinspect" > records/upload-node-before.json
jq -e '.status == "success" and .data.State.Running' records/upload-node-before.json
```

The promoted-folder check identifies a writable, send-and-receive replica.
My recent login signature was accepted by the hosting node's owner checks as well as the registration node.
If an authenticated request is refused, obtain a fresh login for the target node, using fresh state filenames.

Upload the two files into **`appdata`**, the component-volume directory mounted as nginx's document root:

```bash
curl --fail --silent --show-error --no-buffer \
  --header @state/auth-header.txt \
  --form 'style.css=@builds/v1/style.css;type=text/css' \
  --form 'index.html=@builds/v1/index.html;type=text/html' \
  "$flux_upload_api/ioutils/fileupload?appname=$flux_app&component=web&folder=appdata" \
  > records/upload-v1-response.txt
cat records/upload-v1-response.txt
```

The multipart **field names** become the destination filenames here: `style.css` and `index.html`.
Using a generic field named `file` would not express those two destination names.
The response is upload progress and completed filenames, not one JSON envelope.
An upload acknowledgement establishes the local write; it does not establish that every peer already has the bytes.

The [file-upload API](<https://docs.runonflux.io/fluxapi/ioutils/fileupload/>) is the CLI counterpart of uploading through the Volume Browser.
Its `folder=appdata` is relative to the component volume; we do not pass the container-side `/usr/share/nginx/html` path to this endpoint.

Check both files directly on every hosting machine and save each container's state.
This loop uses the IPv4 locations from our experiment:

```bash
while IFS= read -r flux_location; do
  flux_node_ip=${flux_location%:*}
  flux_node_port=${flux_location##*:}
  flux_node_api="https://${flux_node_ip//./-}-$flux_node_port.node.api.runonflux.io"

  curl --fail --silent --show-error \
    "http://$flux_node_ip:31080/index.html" > "records/$flux_node_ip-v1.html"
  curl --fail --silent --show-error \
    "http://$flux_node_ip:31080/style.css" > "records/$flux_node_ip-v1.css"
  cmp builds/v1/index.html "records/$flux_node_ip-v1.html"
  cmp builds/v1/style.css "records/$flux_node_ip-v1.css"

  curl --fail --silent --show-error --header @state/auth-header.txt \
    --get --data-urlencode "appname=web_$flux_app" \
    "$flux_node_api/apps/appinspect" > "records/$flux_node_ip-before-update.json"
  jq -e '.status == "success" and .data.State.Running' \
    "records/$flux_node_ip-before-update.json"
done < <(jq -r '.data[].ip' records/locations.json)
```

Allow synchronization to finish and repeat the read checks if a replica still has an earlier file or is not running yet.
I verified both files on **`80.208.17.21`**, **`151.237.94.189`**, and **`92.240.66.185`**.
Each matched the saved version 1 build byte for byte.

The automatic Flux hostname adds HTTPS and the managed frontend:

```bash
flux_site_url="https://$flux_app.app.runonflux.io"
curl --fail --silent --show-error "$flux_site_url/index.html" > records/public-v1.html
curl --fail --silent --show-error "$flux_site_url/style.css" > records/public-v1.css
cmp builds/v1/index.html records/public-v1.html
cmp builds/v1/style.css records/public-v1.css
```

My publication is available at [cs224fluxnginx.app.runonflux.io](<https://cs224fluxnginx.app.runonflux.io/>).
Before the upload, nginx returned **403 Forbidden** from its empty mounted document root.
After synchronization, the public HTML and stylesheet both matched the local build.

### Update the Running Website

Change only the HTML and retain a second local build:

```bash
python3 - <<'PY'
from pathlib import Path
path = Path('site/index.html')
old = 'This is version 1 of a tiny website served by nginx on Flux.'
new = 'This is version 2: the website changed while nginx kept running.'
text = path.read_text()
assert text.count(old) == 1
path.write_text(text.replace(old, new, 1))
PY

install -d builds/v2
cp site/index.html site/style.css builds/v2/
cmp builds/v1/style.css builds/v2/style.css

curl --fail --silent --show-error --no-buffer \
  --header @state/auth-header.txt \
  --form 'index.html=@builds/v2/index.html;type=text/html' \
  "$flux_upload_api/ioutils/fileupload?appname=$flux_app&component=web&folder=appdata" \
  > records/upload-v2-response.txt
```

This sends one changed file to the same ready instance.
It does not submit an application-specification update, restart nginx, or make another hosting payment.

After propagation, compare the files and container identity on all three nodes:

```bash
while IFS= read -r flux_location; do
  flux_node_ip=${flux_location%:*}
  flux_node_port=${flux_location##*:}
  flux_node_api="https://${flux_node_ip//./-}-$flux_node_port.node.api.runonflux.io"

  curl --fail --silent --show-error \
    "http://$flux_node_ip:31080/index.html" > "records/$flux_node_ip-v2.html"
  curl --fail --silent --show-error \
    "http://$flux_node_ip:31080/style.css" > "records/$flux_node_ip-v2.css"
  cmp builds/v2/index.html "records/$flux_node_ip-v2.html"
  cmp builds/v1/style.css "records/$flux_node_ip-v2.css"

  curl --fail --silent --show-error --header @state/auth-header.txt \
    --get --data-urlencode "appname=web_$flux_app" \
    "$flux_node_api/apps/appinspect" > "records/$flux_node_ip-after-update.json"
  jq -e '.status == "success" and .data.State.Running' \
    "records/$flux_node_ip-after-update.json"
  cmp \
    <(jq -S '{id: .data.Id, pid: .data.State.Pid, startedAt: .data.State.StartedAt}' \
      "records/$flux_node_ip-before-update.json") \
    <(jq -S '{id: .data.Id, pid: .data.State.Pid, startedAt: .data.State.StartedAt}' \
      "records/$flux_node_ip-after-update.json")
done < <(jq -r '.data[].ip' records/locations.json)

curl --fail --silent --show-error "$flux_site_url/index.html" > records/public-v2.html
curl --fail --silent --show-error "$flux_site_url/style.css" > records/public-v2.css
cmp builds/v2/index.html records/public-v2.html
cmp builds/v1/style.css records/public-v2.css
```

My version 2 HTML reached all three instances and the public hostname.
The CSS remained identical, and **each container kept its ID, process ID, and start time**.
The registration hash also remained the one paid for above.
That establishes the intended publishing workflow for this experiment: update ordinary files on a ready replica and let Syncthing distribute them while nginx keeps running.

The earlier consistency limitations still apply: different files can arrive at different times, and concurrent edits on different replicas require conflict handling.
For a larger website, distribute versioned assets before the HTML that references them and verify their availability across replicas.
The initial payment covered one subscription month; keeping it online beyond that term requires renewal.

### Inspect the Deployment in the Browser

The [FluxCloud console](<https://cloud.runonflux.com/>) provides a browser interface to the same application we registered through the CLI.
We can use it to inspect the configuration, hosting machines, container state, and website files.

#### Sign In with the Zelcore Extension

1. Open Chrome in the profile containing the [Zelcore browser extension](<https://zelcore.io/browser-extension>) and unlock the account used above.
   In **Apps → Flux ID**, check that the identity matches the owner in `app-spec.json`.
   My deployment uses `1M6KGX5x9CNqVFKGv9Tq3HwauVmhWFsujz`.
2. Open [FluxCloud](<https://cloud.runonflux.com/>), choose **Sign In**, and select the **Zelcore / Flux ID** icon in the wallet-login options.
3. Review the login-message request in Zelcore and approve it with that Flux ID.
   This signs a fresh authentication challenge; the login itself does not broadcast a transaction or spend FLUX.
4. Open **Applications → Management → My Active Apps**, search for `cs224fluxnginx`, and click **Manage**.
   We can also open its [management page directly](<https://cloud.runonflux.com/apps/manage/cs224fluxnginx>).

The owner identity connects the CLI registration to this browser session.
If the application is missing, check which Flux ID signed the login; the native-FLUX payment address and the Ethereum account have different roles.
The [management documentation](<https://docs.runonflux.com/fluxcloud/applications/management/>) describes this application list and its **Manage** and **Visit** buttons.

> The [console's Zelcore login implementation](<https://github.com/RunOnFlux/fluxos-frontend/blob/68937d67781498a473cfbc078436de448f969227/src/@core/components/Login.vue#L1331-L1351>) calls `window.zelcore.protocol()` when the extension supplies it.
> Otherwise, it opens the `zel:` link through the operating system, which can launch Zelcore Desktop.
> If Desktop opens when we intended to use the extension, check the extension's access to the FluxCloud site and reload the page before retrying.

#### Compare the Configuration and Running Instances

The management page combines application-wide information with views of one hosting machine.
Its **FluxNode IP selector at the top right** chooses the machine for node-specific checks; use its refresh button to update the available locations.
Select component **web** wherever a component selector appears.

| Panel | What to verify for our nginx deployment |
| --- | --- |
| [Specifications → Global Specifications](<https://docs.runonflux.com/fluxcloud/applications/management/manage-app/specifications/>) | The registered owner, three requested instances, and component `web`: the pinned nginx image, 0.5 CPU core, 500 MB RAM, 5 GB disk, port `31080` mapped to `80`, and `r:/usr/share/nginx/html`. |
| **Specifications → Local Specifications** | The selected node's installed configuration agrees with the global specification. Repeat for each hosting node. |
| [Instances](<https://docs.runonflux.com/fluxcloud/applications/management/manage-app/instances/>) | Three hosting locations. **App** opens an instance's application endpoint; **FluxNode** opens that provider's FluxOS interface. Locations can change as Flux replaces instances. |
| [Information](<https://docs.runonflux.com/fluxcloud/applications/management/manage-app/information/>) | The selected container is running, uses the expected image and mounted document root, and has the expected resource limits. Its start time helps check whether it continued running across a file update. |
| [Monitoring](<https://docs.runonflux.com/fluxcloud/applications/management/manage-app/monitoring/>) | CPU, memory, network, and storage usage for the selected component and node. |
| [Subscription → Renewal](<https://docs.runonflux.com/fluxcloud/applications/management/manage-app/subscription/>) | The current prepaid subscription end date. Viewing it requires no renewal payment. |

An entry in **Instances** records a hosting location; check **Information** on each node to establish that its container is actually running.
This is the same distinction we encountered while `r:` replicas waited for their initial synchronization.

#### Inspect the Files and Open the Website

Open **Secure Shell → Volume Browser**, select a hosting node and component **web**, and enter `appdata`.
The [Volume Browser](<https://docs.runonflux.com/fluxcloud/applications/management/manage-app/secure-shell/#volume-browser>) lets us download `index.html` and `style.css` for inspection without a local CLI.
As explained earlier, the v8.25.0 backend exposes the component volume here: `appdata/index.html` corresponds to `/usr/share/nginx/html/index.html` inside nginx.

Repeat the inspection on all three nodes.
The downloaded HTML should contain:

```html
<p>This is version 2: the website changed while nginx kept running.</p>
```

For the same verification as our CLI experiment, compare the files downloaded from each node with the saved `builds/v2` files.
Comparing the complete files also checks the stylesheet and the rest of the HTML.
The browser also offers upload and edit operations; those write to the selected replica and propagate through Syncthing as described above.

Finally, use **Visit**, or open [the public website](<https://cs224fluxnginx.app.runonflux.io/>) directly.
We should see **Hello from Flux**, the version 2 sentence, and the stylesheet applied.
Chrome's **Developer Tools → Network** panel can confirm successful responses for the page and `style.css` after a reload.
This checks the public FDN route; the per-node checks establish that every replica has the publication.


### Renew Hosting through the API

#### Why the Browser Asked for an Email

I first tried **Subscription → Renewal** in the browser console and selected three months.
Validation stopped with **"At least one contact email is required."**
The [frontend check](<https://github.com/RunOnFlux/fluxos-frontend/blob/68937d67781498a473cfbc078436de448f969227/src/@core/components/SubscriptionManager.vue#L8952-L8960>) requires a nonempty contact list for specification versions 5 and later, including renewals.
This differs from the [general configuration documentation](<https://docs.runonflux.com/fluxcloud/register-new-app/deploy-with-docker/general/#contact-optional>), which labels contact information optional.

The node API has its own validation.
In [Flux v8.25.0](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appRequirements/appValidator.js#L810-L819>), contacts must be an array and individual entries have limits, but the array can be empty.
My API renewal retained `contacts: []`: validation, the signed update, and the paid renewal all succeeded without providing an email address.
An email address for notifications and a Flux ID for authorization serve separate purposes; the owner still signs the renewal.
Later, [renewing the IPFS application through the browser](#renew-the-ipfs-application-in-the-browser) succeeded after I supplied a contact email.

#### Preserve the Remaining Prepaid Time

A renewal uses the application-update API, with the same application specification and a new `expire` value.
The value counts blocks from the renewed application's paid-message height.
To add three months, we carry forward the blocks still paid for and add **3 × 88,000 = 264,000 blocks**.
The [frontend renewal calculation](<https://github.com/RunOnFlux/fluxos-frontend/blob/68937d67781498a473cfbc078436de448f969227/src/@core/components/SubscriptionManager.vue#L6013-L6040>) follows this same approach.
These are Flux subscription months measured in blocks; the calendar end date is an estimate based on block production.

Continue in the nginx experiment directory, reusing `flux_api`, `flux_app`, `flux_id`, and the authenticated node session from above:

```bash
install -d -m 700 renewal/state
install -d renewal/records

curl --fail --silent --show-error \
  "$flux_api/apps/appspecifications/$flux_app" > renewal/records/spec-before.json
curl --fail --silent --show-error \
  "$flux_api/flux/info" > renewal/records/node-info.json

node --input-type=module <<'JS'
import { readFileSync, writeFileSync } from 'node:fs';
const read = path => JSON.parse(readFileSync(path, 'utf8'));
const previous = read('renewal/records/spec-before.json');
const info = read('renewal/records/node-info.json');
if (previous.status !== 'success' || info.status !== 'success') {
  throw new Error('Missing application or chain information');
}
const { hash, height, ...spec } = previous.data;
const currentHeight = info.data.daemon.info.blocks;
const remaining = height + spec.expire - currentHeight;
if (spec.version !== 8 || remaining <= 0) {
  throw new Error('This example expects an active post-fork v8 application');
}
spec.expire = remaining + 3 * 88000;
writeFileSync('renewal/app-spec.input.json', JSON.stringify(spec, null, 2) + '\n',
  { flag: 'wx' });
JS

curl --fail --silent --show-error \
  --header 'Content-Type: text/plain' \
  --data-binary @renewal/app-spec.input.json \
  "$flux_api/apps/verifyappupdatespecifications" \
  > renewal/records/validation-response.json
jq -e 'if .status == "success" then .data else error(.data.message) end' \
  renewal/records/validation-response.json > renewal/app-spec.json

curl --fail --silent --show-error \
  --header 'Content-Type: text/plain' --data-binary @renewal/app-spec.json \
  "$flux_api/apps/calculatefiatandfluxprice" > renewal/records/quote-response.json
jq -e 'if .status == "success" then .data else error(.data.message) end' \
  renewal/records/quote-response.json
```

Inspect the validated specification before continuing: only `expire` should differ from the previous configuration after removing its `hash` and `height` metadata.
If the authenticated session has expired, repeat the earlier Flux ID login against the same `flux_api`.

My original expiry was block **3,259,203**: paid height **3,171,203** plus **88,000** blocks.
At preparation height **3,171,260**, **87,943** prepaid blocks remained, so the renewed specification requested **351,943** blocks.
The API accepted the empty contact list and initially quoted **US$2.99 / 58.33 FLUX**.
The quote accounts for the remaining prepaid allocation; we use the API's returned price rather than multiplying the original coin payment by three.

#### Sign and Submit the Renewal

This time the message type is **`fluxappupdate`**.
Its envelope version remains **1**, and the application specification remains **v8**.
Prepare the exact bytes once:

```bash
node --input-type=module <<'JS'
import { readFileSync, writeFileSync } from 'node:fs';
const spec = JSON.parse(readFileSync('renewal/app-spec.json', 'utf8'));
const request = {
  type: 'fluxappupdate', version: 1,
  appSpecification: spec, timestamp: Date.now(),
};
writeFileSync('renewal/state/unsigned.json', JSON.stringify(request),
  { flag: 'wx', mode: 0o600 });
writeFileSync('renewal/state/message.txt',
  request.type + request.version + JSON.stringify(spec) + request.timestamp,
  { flag: 'wx', mode: 0o600 });
JS

node tools/flux-wallet-sign.mjs \
  --flux-id "$flux_id" \
  --message-file renewal/state/message.txt \
  --purpose "Renew $flux_app for three additional months, preserving remaining prepaid time and the existing configuration; payment follows separately" \
  --mode extension-protocol \
  --out renewal/state/signature.json
```

Approve the message in Zelcore, then attach its verified signature and submit it:

```bash
node --input-type=module <<'JS'
import { readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
const read = path => JSON.parse(readFileSync(path, 'utf8'));
const request = read('renewal/state/unsigned.json');
const signed = read('renewal/state/signature.json');
const message = request.type + request.version
  + JSON.stringify(request.appSpecification) + request.timestamp;
if (signed.status !== 'verified' || signed.message !== message
    || signed.fluxId !== request.appSpecification.owner) {
  throw new Error('Signature receipt does not match the renewal');
}
request.signature = signed.signature;
writeFileSync('renewal/state/request.json', JSON.stringify(request),
  { flag: 'wx', mode: 0o600 });
writeFileSync('renewal/records/expected-message-hash.txt',
  createHash('sha256').update(message + signed.signature).digest('hex') + '\n',
  { flag: 'wx' });
JS

curl --fail --silent --show-error \
  --header @state/auth-header.txt --header 'Content-Type: text/plain' \
  --data-binary @renewal/state/request.json \
  "$flux_api/apps/appupdate" > renewal/records/submission-response.json
jq -er 'if .status == "success" then .data else error(.data.message) end' \
  renewal/records/submission-response.json > renewal/records/message-hash.txt
test "$(cat renewal/records/message-hash.txt)" = \
  "$(cat renewal/records/expected-message-hash.txt)"
```

The [update API](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/src/services/appLifecycle/advancedWorkflows.js#L3238-L3435>) verifies the owner's signature and distributes the signed update.
Its returned hash identifies this renewal and becomes the payment memo.
The earlier registration hash belongs to the original payment.

#### Pay and Verify the New Expiry

Refresh the price and deployment recipient, then open the existing payment helper:

```bash
curl --fail --silent --show-error \
  --header 'Content-Type: text/plain' --data-binary @renewal/app-spec.json \
  "$flux_api/apps/calculatefiatandfluxprice" > renewal/records/payment-quote.json
curl --fail --silent --show-error "$flux_api/apps/deploymentinformation" \
  > renewal/records/deployment-information.json

jq -n --arg app "$flux_app" \
  --slurpfile quote renewal/records/payment-quote.json \
  --slurpfile deployment renewal/records/deployment-information.json \
  --rawfile memo renewal/records/message-hash.txt \
  'if $quote[0].status != "success" or $deployment[0].status != "success"
   then error("Missing successful payment quote or deployment information")
   else {appName: $app, quoteUSD: $quote[0].data.usd,
         amount: $quote[0].data.flux, address: $deployment[0].data.address,
         message: ($memo | rtrimstr("\n"))} end' \
  > renewal/records/payment-request.json

node tools/flux-wallet-pay.mjs \
  --request-file renewal/records/payment-request.json
```

Check the amount, recipient, network fee, and complete renewal-message hash in the wallet before sending.
Opening the payment request does not establish success.
After confirmation, retrieve the paid specification again:

```bash
curl --fail --silent --show-error \
  "$flux_api/apps/appspecifications/$flux_app" > renewal/records/spec-after.json
jq -e --rawfile hash renewal/records/message-hash.txt \
  '.status == "success" and .data.hash == ($hash | rtrimstr("\n"))' \
  renewal/records/spec-after.json
jq '.data | {name, contacts, hash, height, expire, expiryHeight: (.height + .expire)}' \
  renewal/records/spec-after.json
```

Before payment, the refreshed quote was **58.19 FLUX**.
I paid that amount in the [renewal transaction](<https://explorer.flux.zelcore.io/tx/5338963905b690fe8110a69f78a3ef8b9acf2a1af3385a93428e6b2f6ca235c5>), with a network fee of **0.00002240 FLUX**.
Its `OP_RETURN` contains the full renewal-message hash:

```text
9d2ffde7a6b784e977cd17a2e6466d0aea2bb74012f97adca527d8d084698794
```

The confirmed payment and the application's new specification agreed:

| Check | Result |
| --- | --- |
| Previous expiry | Block **3,259,203** |
| Renewal paid height | Block **3,171,275** |
| New `expire` | **351,943** blocks |
| New expiry | Block **3,523,218** |
| Contacts | `[]` |

I verified that all three hosting nodes saw the new specification.
Each nginx container retained its **ID, process ID, and start time**, and the public HTML and CSS remained byte-for-byte identical to the saved version 2 build.
The renewal extended hosting without republishing files or restarting nginx.

The final expiry is the new paid height plus `expire`.
My payment landed 15 blocks after preparation, so the expiry advanced by **264,015** blocks.
At an assumed 30 seconds per future block, the new expiry is approximately **1 April 2027**; the block height determines the actual end of the term.
Reload **Subscription → Renewal** in the browser console to see its estimated end date, and inspect **Information** on each node to check container continuity.


#### What the Browser Showed after Renewal

After the API renewal, I checked the browser console again and found different expiry displays:

| Browser view | What I saw |
| --- | --- |
| **My Applications → My Active Apps** | Approximately **122 days, 4 hours, 44 minutes** remaining, reflecting the original remaining time plus the three-month extension. |
| **Manage** gear → **Specifications → Local Specification**, with node `80.208.17.21:16137` selected | Approximately **30 days, 12 hours, 34 minutes** remaining. The record still showed the original registration height **3,171,203**, original message hash, and expiry block **3,259,203**. |
| **Manage → Subscription → Update → General**, under **Period** | **"Currently your application is subscribed until 01/04/2027, 17:49."** This means **1 April 2027**, shown in the browser's local time. |

The distinction between [Local and Global Specifications](<https://docs.runonflux.com/fluxcloud/applications/management/manage-app/specifications/>) matters here.
The detail page had **LOCAL** selected and displayed the node's installation record.
A direct API check reproduced the difference: `/apps/installedapps/cs224fluxnginx` on that node still returned the original specification, while `/apps/appspecifications/cs224fluxnginx` returned the paid renewal with expiry block **3,523,218**.
This establishes that the two records differed at inspection; I did not establish when the local record would refresh.

To check the renewed hosting term, select **GLOBAL** in the Specifications panel and compare the renewal-message hash and expiry with the paid API record above.
The Subscription panel's calendar estimate provides another useful cross-check.
The shorter countdown in the local installation view alone does not show that the renewal failed.

The **Subscription → Update → General** view also revealed the empty **Contact \*** email field below **Specification Version**.
That is where I could enter an address if I wanted to provide one.
The simplified **Renewal** view hides that field while still requiring it during validation, explaining why I initially could not find a place to satisfy the error.
Our completed API renewal retained `contacts: []`.

Below **Instances**, I also saw this notice:

> The minimum instances for apps with decentralized persistent storage is 2. To use fewer instances, disable data synchronization in the volume path settings.

This is the synchronized-storage rule discussed under [Deploying Containers](#deploying-containers).
For our `r:` nginx document root, the console permits two or more instances; we chose three.
Its wording connects the lower bound to data synchronization, while the single-instance option requires synchronization to be disabled.


## Learning Flux IPFS by Foot

For this second installation, we can reuse the Flux API, Flux ID, wallet helpers, and registration/payment sequence from the nginx experiment.
The new parts are the IPFS repositories, peer connectivity, and publication CIDs.

### Deploy Two Independent Peers

I deployed application **`cs224fluxipfs`**, with one component named **`ipfs`** and **two instances** of [Kubo v0.43.2](<https://github.com/ipfs/kubo/releases/tag/v0.43.2>).
Each requests **0.5 CPU core, 1,000 MB RAM, and 5 GB disk**.
The image is pinned to this multi-platform digest:

```text
ipfs/kubo:v0.43.2@sha256:31b965f24ee47e3cb3832a5e3973f5102dd643932a9621a8c2fd7dbe5a0a799b
```

Work in a fresh sibling directory, `~/tmp/publishing-flux-basics/ipfs`, and adapt the previous `app-spec.json`:

| Setting | IPFS value |
| --- | --- |
| Application / component names | `cs224fluxipfs` / `ipfs` |
| `instances` | `2` |
| `ram` | `1000` per instance |
| `ports` / `containerPorts` | `[31081, 31082]` / `[8080, 4001]` |
| `domains` | `["", ""]` |
| `containerData` | `/data/ipfs\|m:staging:/staging` |
| `environmentParameters` | `["IPFS_PROFILE=server", "GOMEMLIMIT=700MiB"]` |
| `commands` | `["daemon", "--migrate=true", "--enable-gc", "--agent-version-suffix=flux-blog"]` |
| `expire` | `88000`, one subscription month |

The primary local volume contains each peer's repository; the additional `staging` mount receives our generated files.
**There is no Syncthing prefix.** Each peer keeps its own identity and pin set, and IPFS transfers publication blocks between them.
The two copies are our redundancy choice; the console's synchronized-volume minimum concerns the Syncthing modes discussed earlier.

Flux can replace a lost hosting instance, but this specification does **not automatically restore its repository or pins on a new machine**.
After a move to another hosting node, reapply the configuration below and pin every retained root CID on the new peer, fetching from a surviving provider or reimporting the saved builds.
Check the pin set and actual file delivery after hosting locations change.

The first port exposes the HTTP gateway, and the second exposes IPFS peer traffic over TCP and UDP.
**RPC port 5001 has no public mapping.**
Keep the other ordinary v8 fields from the nginx specification, including our owner identity and `contacts: []`.
Create fresh `state` and `records` directories, reuse the authenticated header while it remains valid, and call the existing helpers through `../nginx/tools/`.
Copy the header with `install -m 600 ../nginx/state/auth-header.txt state/auth-header.txt`; repeat login if that session has expired.
Repeat validation, signing, registration, image testing, and payment with the IPFS specification.

My image test succeeded, and I [paid 19.35 FLUX](<https://explorer.flux.zelcore.io/tx/745032464ef9cfe54bc85702a61b5e72c20469391d093ea2e922580f622cc6e0>) for the **US$0.99** one-month quote, plus **0.00001495 FLUX** network fee.
The paid registration hash is `849c8ba7d3b89dfeb35fa316d37ade8016b976eef848b057b96ad0fa91da4a7e`.
Flux placed the peers on `80.208.17.24:16147` and `82.64.252.35:16137`.
The application also appears in [FluxCloud's management console](<https://cloud.runonflux.com/apps/manage/cs224fluxipfs>) under the same owner identity.

### Configure the Peers through Flux

The authenticated **`POST /apps/appexec`** endpoint runs a command inside a component without exposing its own administrative API.
This small shell function makes the requests:

```bash
flux_app=cs224fluxipfs
flux_peer_a=https://80-208-17-24-16147.node.api.runonflux.io
flux_peer_b=https://82-64-252-35-16137.node.api.runonflux.io

flux_exec() {
  jq -n --arg app "ipfs_$flux_app" --args \
    '{appname:$app,cmd:$ARGS.positional,env:[]}' -- "$@" > state/exec-request.json
  curl --fail --silent --show-error --no-buffer \
    --header @state/auth-header.txt --header 'Content-Type: text/plain' \
    --data-binary @state/exec-request.json "$flux_node_api/apps/appexec"
}
```

Its response is command output; check the expected result rather than assuming HTTP success means the command succeeded.
For each peer, set `flux_node_api` to its API URL and run:

```bash
flux_exec /bin/sh -ec '
  ipfs config Addresses.API /ip4/127.0.0.1/tcp/5001
  ipfs config --json Gateway.NoFetch true
  ipfs config --json Gateway.NoDNSLink true
  ipfs config --json Swarm.Transports.Network.WebTransport true
  ipfs config --json Addresses.Swarm '\''["/ip4/0.0.0.0/tcp/4001","/ip4/0.0.0.0/udp/4001/quic-v1","/ip4/0.0.0.0/udp/4001/quic-v1/webtransport"]'\''
  ipfs config --json Addresses.Announce "[\"/ip4/$FLUX_NODE_HOST_IP/tcp/31082\",\"/ip4/$FLUX_NODE_HOST_IP/udp/31082/quic-v1\",\"/ip4/$FLUX_NODE_HOST_IP/udp/31082/quic-v1/webtransport\"]"
  ipfs config Routing.Type autoclient
  ipfs config --json Provide.DHT.MaxWorkers 4
  ipfs config AutoNAT.ServiceMode disabled
  ipfs config --json Swarm.RelayService.Enabled false
  ipfs config Datastore.StorageMax 4GB
  echo CONFIGURED
'

curl --fail --silent --show-error --header @state/auth-header.txt \
  "$flux_node_api/apps/apprestart/ipfs_$flux_app"
```

Flux supplies `FLUX_NODE_HOST_IP` inside the container.
The announcement addresses tell other peers how to reach its mapped port; this example uses the IPv4 providers listed above.
`Gateway.NoFetch` restricts HTTP delivery to locally available content, while the private RPC remains available to the IPFS CLI inside the container.
The remaining settings limit background resource use and leave disk headroom.
See [Kubo's configuration reference](<https://github.com/ipfs/kubo/blob/v0.43.2/docs/config.md>) and [low-memory guidance](<https://github.com/ipfs/kubo/blob/v0.43.2/docs/production/low-memory.md>).

Restart each peer after configuration, then wait for `flux_exec ipfs id` to succeed.
The returned peer IDs must differ, as required for independent nodes.
The block includes the WebTransport settings I added during the [later browser-retrieval checks](#enable-browser-retrieval-on-the-existing-peers).

### Import and Pin the Website

Reuse `index.html` and `style.css`, changing the first version's paragraph to **"This is version 1 of a tiny website pinned with IPFS on Flux."**
Keep the build in `builds/v1`.
Upload those two files to peer A's **`staging`** directory through the Volume Browser or the same upload API used for nginx:

```bash
flux_node_api=$flux_peer_a
curl --fail --silent --show-error --no-buffer --header @state/auth-header.txt \
  --form 'index.html=@builds/v1/index.html;type=text/html' \
  --form 'style.css=@builds/v1/style.css;type=text/css' \
  "$flux_node_api/ioutils/fileupload?appname=$flux_app&component=ipfs&folder=staging"

flux_exec ipfs add --quieter --recursive --cid-version=1 --hash=sha2-256 \
  --raw-leaves=true --chunker=size-262144 --pin=true /staging > records/cid-v1.txt
flux_cid_v1=$(cat records/cid-v1.txt)
flux_exec ipfs id > records/peer-a-id.json
```

This imports the **directory** and recursively pins its root.
The explicit import settings also let us reproduce the CID from a saved build.
Connect peer B to A and ask it to fetch and pin that root:

```bash
flux_peer_a_id=$(jq -r .ID records/peer-a-id.json)
flux_node_api=$flux_peer_b
flux_exec ipfs swarm connect "/ip4/80.208.17.24/tcp/31082/p2p/$flux_peer_a_id"
flux_exec ipfs pin add --recursive=true --timeout=120s "$flux_cid_v1"
```

Peer B fetched the blocks from A; I did not upload the website or copy A's repository to B.

### Publish Another Revision and Verify Both

For version 2, I changed only the paragraph to **"This is version 2: a new IPFS directory CID, with version 1 still pinned."**
I saved `builds/v2`, uploaded its `index.html` to A's staging directory, and repeated the same `ipfs add` command, recording `records/cid-v2.txt`.
Then I ran `ipfs pin add` for the new CID on B, retaining both earlier pins.

| Revision | Directory CID and public gateway link |
| --- | --- |
| Version 1 | [`bafybeiho5j5jbecx32fbxive32ddxanaryw6zvyqzu2ieghyayb5qvrk7i`](<https://cs224fluxipfs.app.runonflux.io/ipfs/bafybeiho5j5jbecx32fbxive32ddxanaryw6zvyqzu2ieghyayb5qvrk7i/>) |
| Version 2 | [`bafybeif2i5cegydqidcvtrbdxpvjm6kwyixhfble5evphqese5dzra2gne`](<https://cs224fluxipfs.app.runonflux.io/ipfs/bafybeif2i5cegydqidcvtrbdxpvjm6kwyixhfble5evphqese5dzra2gne/>) |

On each peer, run `flux_exec ipfs repo gc`, followed by `flux_exec ipfs pin ls --type=recursive --quiet`.
Both roots should remain listed.
Retrieve `/ipfs/<CID>/index.html` and `/ipfs/<CID>/style.css` through each peer's port `31081` and through the public Flux hostname, comparing them with their saved builds.

My checks passed for **both complete revisions on both peers and the public gateway after garbage collection**.
The stylesheet remained identical.
Both containers retained their IDs, process IDs, start times, and peer identities throughout the two publication steps; the Flux registration hash also stayed unchanged.
Publishing the new CID required no additional hosting payment.
I verified that RPC remained bound to localhost and unmapped; the public gateway returned **404** for `/api/v0/id`.

### Renew the IPFS Application in the Browser

I later completed a **three-month renewal of `cs224fluxipfs` through the web UI**, after providing a contact email in **Subscription → Update → General**.
Once the contact requirement was satisfied, the browser workflow succeeded.
This complements the nginx experiment, where the API accepted a renewal with an empty contact list.

My [confirmed browser-renewal payment](<https://explorer.flux.zelcore.io/tx/07fca0a30b149b933fc96b5160b60854a2e0a0809ad549e3e7943eb6f3506842>) paid **48.75 FLUX**, plus **0.00001495 FLUX** network fee.
The payment memo matches the renewed application's message hash:

```text
ec9ea0bab69dca6a5ed9e922aff162b92be8ed7817ab2ba7c0795f1c490fb839
```

| Check | Result |
| --- | --- |
| Previous expiry | Block **3,259,356** |
| Renewal paid height | Block **3,171,385** |
| New `expire` | **351,977** blocks |
| New expiry | Block **3,523,362**, approximately **1 April 2027** |

The expiry advanced by **264,006 blocks**: a three-month extension is **264,000 blocks**, and the extra six blocks are consistent with a short delay between preparation and confirmation.
The contact list now contains one **`F_S_CONTACTS=...`** Flux Storage reference, while the owner, two instances, image, resource allocations, and storage paths remain unchanged.
Both publication CIDs still retrieved their original HTML and CSS correctly after renewal.

### Retrieve through Other IPFS Gateways

A separate DHT provider lookup found both hosted peer IDs for version 2.
I also retrieved **both versions through Filebase's public IPFS gateway** and verified that their HTML and CSS matched the saved builds byte for byte:

| Revision | Generic gateway link |
| --- | --- |
| Version 1 | [Open through Filebase](<https://ipfs.filebase.io/ipfs/bafybeiho5j5jbecx32fbxive32ddxanaryw6zvyqzu2ieghyayb5qvrk7i/>) |
| Version 2 | [Open through Filebase](<https://ipfs.filebase.io/ipfs/bafybeif2i5cegydqidcvtrbdxpvjm6kwyixhfble5evphqese5dzra2gne/>) |

At that stage I had not uploaded the files to a Filebase account; its gateway retrieved them by CID.
The CID remains the same when we change the gateway hostname.
A recursive gateway can discover a provider and fetch the blocks, subject to its operator's access rules and service availability.
Our peers continue retaining the pinned revisions.

#### Why ipfs.io and dweb.link Now Use the Browser

The [IPFS project's announcement of 25 August 2026](<https://blog.ipfs.tech/2026-08-beyond-sponsored-gateways/>) explains a change in who retrieves the content.
With a conventional HTTP gateway, the gateway server finds IPFS providers, fetches their blocks, and returns our HTML and CSS:

```text
Browser --HTTPS--> gateway server --IPFS--> content providers
```

Browser navigation through `ipfs.io` and `dweb.link` now redirects to **`inbrowser.link`**.
It loads a JavaScript IPFS client in a **service worker**, which retrieves blocks, verifies their hashes, and assembles the files in our browser:

```text
ipfs.io / dweb.link --redirect--> inbrowser.link
                                       |
                             browser service worker
                                       |
                                  WebTransport
                                       |
                                our Kubo peers
```

The directory CID becomes part of the hostname, for example `<CID>.ipfs.inbrowser.link`, giving each publication its own web origin.
The [service-worker gateway's documentation](<https://github.com/ipfs/service-worker-gateway#content-availability>) says its former public fallback gateway has been retired: it needs providers the browser can reach directly.
An ordinary TCP or QUIC address is insufficient for that browser connection.

This also explains the difference between browser and CLI results.
My `curl` requests to `ipfs.io` and `dweb.link` received **HTTP 429** with a migration notice; other automated requests encountered Cloudflare verification.
`curl` does not execute a service worker.
The announcement describes increasing restrictions on automated and hotlinked traffic and recommends dedicated gateways or IPFS clients for backend retrieval.
Our Flux gateway and the Filebase links above still provide ordinary HTTP retrieval.

#### Check Provider Health and Browser Compatibility Separately

My first browser attempt reached the service worker but returned **502 Bad Gateway**:

> No providers with browser-compatible transports were found.

The accompanying [IPFS Check](<https://check.ipfs.network/>) test found **one working provider among three sampled provider records**.
It connected to our peer at `82.64.252.35` over QUIC and found the CID through Bitswap, IPFS's block-exchange protocol.
However, that peer had **no address a browser could use**.
Connection attempts to our other peer, `80.208.17.24`, timed out; the additional record had no addresses available to the test.
The sample established one working retrieval path at that moment, rather than counting all retained copies.

I checked the second peer through its Flux API and direct HTTP gateway.
Some requests timed out, and its Docker inspection record later showed **health-check timeouts followed by successful checks**.
It recovered before I performed the transport restart, with its original container ID and start time intact and both publication roots still recursively pinned.
I did not establish the underlying cause of that temporary availability problem.

For this diagnosis, the authenticated `/apps/appinspect?appname=ipfs_cs224fluxipfs` endpoint provides container state and recent health-check results.
`flux_exec ipfs id` checks whether Kubo answers, and `flux_exec ipfs pin ls --type=recursive` checks retention.
Retrieving each revision's HTML and CSS through that node's gateway tests actual delivery.
An application-location entry or a provider announcement alone does not establish all three.

#### Enable Browser Retrieval on the Existing Peers

My original configuration explicitly listed only TCP and ordinary QUIC.
I added **WebTransport** to both peers; the [configuration block above](#configure-the-peers-through-flux) includes those additions so a fresh installation can start with them:

* Enable `Swarm.Transports.Network.WebTransport`.
* Listen on `/ip4/0.0.0.0/udp/4001/quic-v1/webtransport`.
* Advertise `/ip4/<hosting-IP>/udp/31082/quic-v1/webtransport`.

WebTransport shares the existing UDP mapping **31082 → 4001** with ordinary QUIC, so this required no additional application port or resource allocation.
Kubo adds its certificate hashes to the advertised address automatically; inspect `ipfs id` to see the complete `/webtransport/certhash/...` address.
See [Kubo v0.43.2's transport configuration](<https://github.com/ipfs/kubo/blob/v0.43.2/docs/config.md#swarmtransportsnetworkwebtransport>).

I saved a configuration backup inside each private repository volume, applied the settings, and restarted **one peer at a time** through Flux, beginning with the available peer B.
After each restart, I checked its identity and pins, then requested fresh provider announcements:

```bash
# Run against each peer after its configuration restart and once Kubo answers.
flux_exec ipfs id
flux_exec ipfs pin ls --type=recursive
flux_exec ipfs provide once --recursive \
  "$(cat records/cid-v1.txt)" "$(cat records/cid-v2.txt)"
```

The last command queues announcements; discovery services can take time to reflect the new addresses.
Both peers retained their identities and both publication pins.
The CIDs, paid application specification, resource allocation, and subscription expiry stayed unchanged, and no further payment was needed.
RPC port **5001** remained private.

#### Verify the Pages in a Normal Browser

After the change, I reloaded these entry links in my normal browser and confirmed that **both versions loaded with their styling**:

| Revision | Browser entry link |
| --- | --- |
| Version 1 | [Open through ipfs.io](<https://ipfs.io/ipfs/bafybeiho5j5jbecx32fbxive32ddxanaryw6zvyqzu2ieghyayb5qvrk7i/>) |
| Version 2 | [Open through dweb.link](<https://dweb.link/ipfs/bafybeif2i5cegydqidcvtrbdxpvjm6kwyixhfble5evphqese5dzra2gne/>) |

The direct service-worker destinations are [version 1 on inbrowser.link](<https://inbrowser.link/ipfs/bafybeiho5j5jbecx32fbxive32ddxanaryw6zvyqzu2ieghyayb5qvrk7i/>) and [version 2 on inbrowser.link](<https://inbrowser.link/ipfs/bafybeif2i5cegydqidcvtrbdxpvjm6kwyixhfble5evphqese5dzra2gne/>).
I also repeated all **16 HTTP file checks**: two files in each of two revisions, through each hosting node, the Flux hostname, and Filebase.
Every response matched the corresponding saved build byte for byte.

The automated headless-browser checks were less consistent: the entry domains presented Cloudflare challenges, and some direct service-worker attempts still returned provider-retrieval errors after discovering WebTransport addresses.
The successful end-to-end browser result here is the manual test above; I did not establish the cause of those automated failures.
If a browser route fails, check provider reachability and browser-compatible addresses separately, and test a conventional HTTP gateway as another retrieval path.

#### Find a Gateway in the Public Overview

The [IPFS Public Gateway Checker](<https://ipfs.github.io/public-gateway-checker/>), also reachable through [ipfs.fyi/gateways](<https://ipfs.fyi/gateways>), provides an overview of public endpoints.
The [IPFS documentation](<https://docs.ipfs.tech/reference/diagnostic-tools/#ipfs-gateway-checker>) recommends it for finding gateways and troubleshooting access.
It serves a similar practical purpose to the [AR.IO gateway directory we used in the Arweave article](../publishing-arweave-ario-basics/#retrieve-the-complete-website-through-working-gateways): finding another gateway through which to retrieve the same publication.

The checker draws from a **community-maintained URL list** and runs tests in our browser.
Its columns include online status, response time, hotlinking, CORS, IPNS, origin isolation, and support for verifiable retrieval formats.
The underlying [gateway list is available as JSON](<https://github.com/ipfs/public-gateway-checker/blob/main/gateways.json>) for inspection or scripting.
It is an overview of contributed endpoints, rather than a complete inventory; our Flux-hosted gateway works without appearing there.

Use the results to choose candidates, then test **our exact directory CID, `index.html`, and `style.css`** and compare the returned bytes.
The checker uses its own test content, and its **Verifiable** column checks support for trustless response formats; it does not verify our website's files.
Availability and timing also reflect the browser's network connection at that moment.
This is the same distinction we encountered with AR.IO: a responsive gateway still needs to retrieve the complete publication correctly.

## Conclusion

This was a very pleasant experience.
Of the publishing approaches I have explored in this series, **Flux has been by far the most flexible**.
We can choose our server software, update ordinary files while it keeps running, or operate IPFS peers and retain immutable publication revisions.

That flexibility also leaves room for **limited server-side interactivity** where we want or need it.
A mostly static website could have a small backend component for form submissions, a search endpoint, or another feature that benefits from server-side processing.

Even a small deployment reserves far more computing capacity, memory, and storage than our tiny publication needs.
Our examples hit the **minimum hosting charge**, so reducing their resources would not reduce that one-month bill.
For this small website, the recurring cost is consequently higher than the storage charges in our [Arweave experiment, excluding the ArNS name](../publishing-arweave-ario-basics/), and our [Swarm experiment](../publishing-ethereum-swarm-basics/).

Still, using **€4 per month** as a comparison point for a cheap VPS, **about US$1 per month per Flux application** feels like very good value to me.
That buys a running application, room for more than static files, and considerable freedom over how we publish.

## Appendix

### Naming

Flux already gives our applications useful public addresses.
For the IPFS publication, I also tried three blockchain-based naming systems: ENS, Unstoppable Domains, and ArNS.
All three experiments used the directory CID of **version 2**, which includes both `index.html` and `style.css`:

```text
bafybeif2i5cegydqidcvtrbdxpvjm6kwyixhfble5evphqese5dzra2gne
```

A name selects the publication readers should retrieve.
Our IPFS peers still need to keep that publication pinned and reachable; registering a name does not store another copy of the website.
When publishing a new revision, we can pin and verify its new directory CID before updating the name's record.

#### Default Naming from Flux

The included **Flux Domain Name (FDN)** is already a good starting point.
Our two applications received these HTTPS addresses:

* [cs224fluxnginx.app.runonflux.io](<https://cs224fluxnginx.app.runonflux.io/>) serves the nginx website.
* [cs224fluxipfs.app.runonflux.io](<https://cs224fluxipfs.app.runonflux.io/ipfs/bafybeif2i5cegydqidcvtrbdxpvjm6kwyixhfble5evphqese5dzra2gne/>) reaches our IPFS gateway; the linked path selects version 2.

We choose the application name during registration, and Flux derives the hostname from it.
The application name must be available across the network, and its hostname is predictable.
Flux manages DNS, the HTTPS certificate, and routing to the running instances, with no separate domain purchase or naming subscription.
The [deployment section](#deploying-containers) explains the port-specific names and managed frontend in more detail.

For nginx, we can keep sharing the same root URL while updating its files.
For IPFS, the hostname stays the same, while `/ipfs/<CID>/` identifies a particular immutable revision.
This address depends on Flux's domain and frontend service and on our paid deployment remaining available.
We can also [attach a conventional domain we own](#attach-a-domain-we-own).

#### ENS Names

I bought **`weisser-zwerg.eth`** and configured its **Content hash** record to select our IPFS publication.
ENS supplies the name and record; **ETH.LIMO** reads that record and retrieves the website over HTTPS.

We can configure this through the [ENS App page for the name](<https://app.ens.domains/weisser-zwerg.eth>):

1. Connect the wallet authorized to edit the name.
2. Open **Edit Profile → Advanced → Edit records here → Content hash**. This was the route in the interface I used; the support guide calls the relevant tab **Other records**.
3. Enter the following value, preview and publish the changes, and approve the transaction in the wallet:

```text
ipfs://bafybeif2i5cegydqidcvtrbdxpvjm6kwyixhfble5evphqese5dzra2gne
```

The Content hash record is the setting used for website resolution; the profile's **Website** link is separate metadata.
My update was an **Ethereum mainnet transaction**, paid with ETH for gas.
The [ENS instructions](<https://support.ens.domains/en/articles/17452873-add-a-decentralised-website-to-your-name>) also describe editing the record through ENS Explorer, including for names the App cannot edit.

The resulting address is [weisser-zwerg.eth.limo](<https://weisser-zwerg.eth.limo/>).
ETH.LIMO serves the website while keeping that hostname in the browser's address bar.
There was no additional domain configuration in Flux.

**Confirmation and retrieval happened at different times.**
The [record update transaction](<https://etherscan.io/tx/0x7b8203f2bc6300c096ba7b35fd900f6403275cfd27d5e61df561b45d8d7be176>) confirmed at **15:37:11 UTC**.
The gateway initially reported that the name was not configured, although the transaction had succeeded and the resolver contained the correct CID.
Retrieval worked at approximately **15:42 UTC**, and both HTML and CSS matched our saved version 2 files byte for byte.
That roughly five-minute delay is consistent with ETH.LIMO's [documented five-minute cache](<https://eth-limo.gitbook.io/documentation/introduction/what-is-eth.limo/gateway-basics#caching>).
It is an observation from this update, rather than a guaranteed completion time for every change.

> One troubleshooting trap: a direct lookup through the legacy ENSv1 registry returned empty results for this ENSv2 name.
> The canonical [Universal Resolver](<https://docs.ens.domains/resolvers/universal/>) returned the correct content hash.
> Use a current ENS-aware resolver when checking a name, and verify the transaction and saved record before repeating a paid update.

#### Unstoppable Domains: .brave

I also bought **`weisser-zwerg.brave`** through [Unstoppable Domains](<https://unstoppabledomains.com/>).
This name is an **ERC-721 NFT on Polygon PoS**, chain ID **137**.
An Ethereum-style `0x…` address can own it on Polygon; transferring it to that address does not move the NFT to Ethereum mainnet.
Unstoppable uses several blockchains, and its [TLD metadata](<https://api.unstoppabledomains.com/resolve/supported_tlds>) assigns `.brave` to Polygon.
Choosing a minting wallet selects the receiving account, while the domain ending determines its designated registration chain.

**Connect the intended wallet early.**
Under **Settings → Advanced**, I could add MetaMask and select it as my **minting wallet**.
For a new purchase, I would do that first and check the destination at checkout, so the domain can go directly to the intended wallet.
Unstoppable documents that purchases default to the configured minting wallet, or to its Lite Wallet when none is configured.

> See [Unstoppable's purchase and wallet defaults](<https://support.unstoppabledomains.com/support/solutions/articles/48001257616-buying-and-selling-your-domains-on-the-unstoppable-marketplace>).

I discovered that setting after transferring the domain to my own address.
The domain then disappeared from my Unstoppable domain list because that wallet was not yet connected to my account.
Connecting MetaMask made it appear again.
A read-only Polygon check confirmed that the transfer had succeeded and my address owned the NFT.

To select our website, open **My Domains → Manage → Website**, choose the IPFS website-linking option, and enter the **bare directory CID** shown at the beginning of this appendix.
Save the change and approve any wallet request.
The interface I used stored the value under the legacy record key **`ipfs.html.value`**.
The [current records reference](<https://docs.unstoppabledomains.com/web3/resolution/records-reference>) recommends **`dweb.ipfs.hash`**; Brave nevertheless resolved the legacy record in this experiment.

In **Brave**, enable Unstoppable Domains resolution under `brave://settings/web3` if needed, then visit **`https://weisser-zwerg.brave/`**.
Brave lists `.brave` among its [supported Web3 domain endings](<https://github.com/brave/brave-browser/wiki/Web3-Top-Level-Domains>).
In my browser, that address redirected to:

```text
https://bafybeif2i5cegydqidcvtrbdxpvjm6kwyixhfble5evphqese5dzra2gne.ipfs.inbrowser.link/
```

The page loaded with its styling.
This used the [browser retrieval path we had enabled with WebTransport](#enable-browser-retrieval-on-the-existing-peers).
Readers need a browser or resolver with Unstoppable support to interpret the `.brave` name.

**The management UI lagged behind working retrieval.**
I could already open the website while Unstoppable still displayed **Pending Changes** and prevented further edits.
That message later cleared without another record update.
I did not record an exact elapsed time, so this experiment establishes the ordering rather than a fixed waiting period.

**MetaMask needed a separate NFT import.**
Connecting the wallet to Unstoppable restored its domain list, but the NFT still did not appear automatically in MetaMask.
At the time of this experiment, MetaMask's [NFT help page](<https://support.metamask.com/manage-crypto/nfts/nft-tokens-in-your-metamask-wallet/>) did not list Polygon among its autodetection networks.
I selected the owning account, opened **NFTs → Import NFT**, chose **Polygon**, and entered:

| Field | Value for `weisser-zwerg.brave` |
| --- | --- |
| Contract address | `0xa9a6A3626993D487d2Dbda3173cf58cA1a9D9e9f` |
| Token ID | `91294366195932053140318495695589293207052397514256652138511155194498426680911` |

The NFT appeared after importing it.
This changes MetaMask's display only; the existing on-chain ownership needs no further transfer or payment.
For another domain, look up its own network, contract, and token ID.

#### ArNS: The ipfs Undername Experiment

For ArNS, I reused **`weisser-zwerg`** from the [Arweave article](../publishing-arweave-ario-basics/#give-the-website-an-arns-undername) and added an **`ipfs` undername**.
That gives the intended address [ipfs_weisser-zwerg.ar.io](<https://ipfs_weisser-zwerg.ar.io/>), alongside the existing Arweave publication at the base name.

**Select the blockchain identity before the wallet application.**
In [AR.IO Console](<https://console.ar.io/>), I used **Sign in → Solana Wallets → MetaMask**.
The first screen named MetaMask under **Ethereum Wallets**, while its Solana card mentioned Phantom, Solflare, and more.
MetaMask was also available inside the Solana route.
Choosing Ethereum Wallets gave me my `0x…` identity; choosing Solana Wallets gave me the Solana address that owns the ArNS name.
This was the same owner I had previously used through Phantom, so no ownership transfer was needed.

On the [name's management page](<https://console.ar.io/domains/weisser-zwerg>), I used **Records → Add record** with:

| Field | Value |
| --- | --- |
| Undername | `ipfs` |
| Protocol | **IPFS**, encoded as `targetProtocol: 1` |
| Target | `bafybeif2i5cegydqidcvtrbdxpvjm6kwyixhfble5evphqese5dzra2gne` |
| Cache time / TTL | **3,600 seconds**, or one hour |

IPFS record edits require the Solana wallet's signature and a little SOL, as described in the [Console guide](<https://docs.ar.io/build/guides/working-with-arns/buy-manage-arns-console#who-pays-for-a-change>).
For future experiments, a **300-second TTL** would make later record changes less likely to be hidden by long-lived caches.
It does not guarantee that a gateway can serve the selected protocol.

The optional **Record logo** is metadata for applications displaying the undername.
Its **Upload** control uploads an image to Arweave through Turbo and fills in the resulting transaction ID; **Paste TX ID** reuses an existing Arweave image.
The website can therefore target IPFS while its metadata logo lives on Arweave.
This field does not configure the website's favicon.

> See the Console's [logo upload implementation](<https://github.com/ar-io/ar-io-console/blob/323c6b499f7323f56e0e8a4f39601eaad2c6f882/src/features/arns/components/LogoUploadField.tsx>).

**The record saved successfully, but named retrieval failed.**
A finalized Solana read at **16:22 UTC** confirmed the correct undername, CID, protocol, and TTL.
Requests through the tested AR.IO gateways still returned **HTTP 404**, while the existing base name resolved and our IPFS publication remained retrievable through Flux.

The [gateway resolver](<https://github.com/ar-io/ar-io-node/blob/r88/src/resolution/on-demand-arns-resolver.ts#L118-L125>) applies [43-character Arweave ID validation](<https://github.com/ar-io/ar-io-node/blob/r88/src/lib/validation.ts#L23-L27>) to the saved target.
Our IPFS CID fails that check, and this code path does not choose IPFS retrieval using `targetProtocol`.
The Console landing page also still described IPFS as **coming soon** when checked.
These observations point to a gateway implementation gap; I did not have access to the deployed gateway's logs to confirm its internal error.
There was no evidence that simply waiting for the one-hour TTL would make this route work.

I filed [ar-io-node issue #1157](<https://github.com/ar-io/ar-io-node/issues/1157>) with the finalized record, reproducible gateway requests, and a link to this article.
The related [draft PR #793](<https://github.com/ar-io/ar-io-node/pull/793>) implements multi-protocol ArNS and IPFS retrieval, but was still open and unmerged when checked on **2026-11-30**.

The result of this experiment is therefore **a verified ArNS IPFS record, with unsuccessful website retrieval through the tested AR.IO gateways**.
It demonstrates why we need to check the saved record and then fetch both the HTML and stylesheet through the named URL.
The working ENS and Brave routes select the same publication independently of this ArNS limitation.

### The Domain Service I Would Like to Use

The [Filecoin workflow described below](#filecoin) gives me a useful model: connect a wallet, fund a smart-contract balance (using the [Filecoin Pay Console](#our-wallet-and-the-two-consoles) and the USDFC stablecoin), authorize service payments (using the [Filecoin Drive Console](#our-wallet-and-the-two-consoles)), and manage the publication through a browser console.
I would like a similar experience for **conventional domain registration and DNS hosting**.

> Readers using their browser should not even notice the difference.
> They should simply enter an address such as `weisser-zwerg.dev` and see the Flux-hosted website through ordinary DNS and HTTPS.

The blockchain would provide the publisher's management and payment interface.

My desired workflow would be:

1. **Fund a service balance.** Connect our wallet and deposit cryptocurrency into a smart contract. The console shows the balance available for domain and DNS services, separately from the funds still held in our wallet.
2. **Register a domain.** Choose an available conventional DNS name and approve its price. The contract pays the participating registrar from our service balance, and the resulting registration is associated with our wallet's control.
3. **Manage DNS through a console.** Add A, AAAA, CNAME, MX, or TXT records. Our wallet authorizes changes, and the provider publishes them through ordinary DNS. For a Flux-backed service, those records would direct readers to our application's public entry point.
4. **Renew automatically.** Authorize a renewal policy, including spending limits. Automation triggers the permitted renewals and funds them from the contract balance, without asking us to approve every renewal individually.
5. **Pay for DNS hosting through the same arrangement.** Registration, renewals, and DNS hosting can have separate charges while sharing the same deposited balance and wallet-based management interface.

The relationship would look like this:

```text
Your wallet and management console
                 |
                 v
Smart contracts
Ownership/control, service balance, renewal policy
                 |
                 v
Registrar and DNS service operators
Execute authorized requests and report completion
                 |
                 v
Ordinary DNS and HTTPS
Readers open your Flux-hosted website normally
```

The participating providers would still perform the conventional registry and DNS operations.
I want to access their services through blockchain-authorized requests and contract-managed payments, with the console showing both the requested changes and their actual completion.

#### Nice-to-Have: DAO Governance

An additional improvement would be **DAO governance of the provider organization**, including its treasury, pricing policies, and selection of operators.
That would bring the organization closer to the distributed-service model I am looking for.
The wallet-based workflow above is the core requirement; DAO governance would be an additional benefit.

#### Doma

[Doma Protocol](<https://docs.doma.xyz/readme/protocol-overview>) provides infrastructure for connecting **conventional domain registrars with blockchain-based domain management**.
It uses **Doma Chain**, a blockchain designed for domain operations, together with registrar integrations and wallet-held domain ownership tokens.
The registrar continues to provide the conventional registration and DNS services, while blockchain actions can authorize changes to them.
This looks like a useful building block for the experience described above.

Its documentation describes several relevant capabilities:

| Desired operation | Doma building block |
| --- | --- |
| Control a domain through a wallet | Domain ownership tokens and permissions governing domain operations. |
| Change DNS records | `setDNSRRSet` sets or removes a DNS resource record set. |
| Choose authoritative nameservers | `setNameservers` requests a nameserver update. |
| Manage DNSSEC delegation | `setDSKeys` updates the domain's DNSSEC delegation records. |

The DNS and registry operations require the corresponding permissions.
These are documented in the [smart-contract API](<https://docs.doma.xyz/api-reference/doma-smart-contracts-api/evm-proxy-doma-record-api>).

Doma's [state-synchronization module](<https://docs.doma.xyz/readme/core-modules>) connects the blockchain state with registrar systems, including DNS configuration changes and lifecycle events such as transfers, renewals, and expirations.
That supplies the connection our envisioned service needs: an authorized blockchain request leads to an operation in the conventional domain infrastructure, with the resulting state synchronized between the two.
Readers can continue using ordinary DNS and HTTPS.

For our Flux-backed website, a console could use those interfaces to submit a wallet-authorized DNS change pointing the chosen hostname at the application.
Combining that domain-management layer with a **contract-held service balance, spending permissions, and renewal automation** could bring us closer to the Filecoin-style workflow.
That combination is an architectural proposal; I have not verified a complete Doma-based product offering the entire prepaid registration, renewal, and DNS-hosting experience.
DAO governance of the provider would remain an additional organizational choice.

#### Operating Our Own Authoritative DNS

[Namefi's explanation of the two layers](<https://namefi.io/r/en/blog/dns-on-tokenized-domains>) suggests another way to approach the DNS part of our goal: **operate our own authoritative nameservers**.
These servers would publish the records for our domain, while readers continued using their usual DNS resolvers and browsers.

The arrangement would be:

1. **Register and renew the domain** through a registrar.
2. **Run our own DNS software**, normally on at least two independently hosted instances for redundancy, with reachable public IP addresses and consistent copies of the domain's DNS configuration, called its *zone*.
3. **Delegate the domain to those nameservers** through the registrar. If their names are under the domain itself, such as `ns1.example.org` for `example.org`, we also supply the corresponding IP addresses as *glue records*.
4. **Manage the zone ourselves.** Keep its A, AAAA, CNAME, MX, and TXT records in configuration files, for example in Git, and deploy updates through our hosting workflow.

We would not need a separate DNS-provider console or DNS-hosting subscription.
On infrastructure managed through our wallet, the wallet would authorize deployment changes; the DNS software would serve ordinary records from the configuration we supplied.
The zone itself would not need to live on a blockchain.
Registration and renewals would remain separate: operating DNS does not by itself provide the contract-funded renewal arrangement described above.

> **Could we run this on Flux?** In principle, authoritative DNS software fits the container model. In practice, **standard FluxCloud blocks public application port 53**: the [v8.25.0 configuration](<https://github.com/RunOnFlux/flux/blob/v8.25.0/ZelBack/config/default.js#L402>) explicitly lists it in `bannedPorts`, as did the current source checked.
> Public authoritative DNS needs **UDP and TCP port 53**. Mapping a higher public port to port 53 inside the container would not solve this, because ordinary nameserver delegation specifies a hostname without a port number; see [RFC 1035](<https://www.rfc-editor.org/rfc/rfc1035.html#section-3.3.11>) and its [transport requirements](<https://www.rfc-editor.org/rfc/rfc1035.html#section-4.2>).
> A direct deployment on FluxCloud therefore breaks down at this networking restriction.

#### Market Overview

Several offerings already cover parts of the envisioned service; 3DNS is included below as a historical example.
I have not tested any of them yet.

##### 3DNS

[3DNS](<https://docs.3dns.box/docs/getting-started>) represented conventional domains such as `.com` or `.xyz` as wallet-held NFTs and explicitly documented **storing DNS records on-chain**.
Among the offerings I researched, it was the strongest documented fit for the DNS-management part of our goal: blockchain-authorized configuration combined with ordinary browser access.

3DNS also [helped power the .box project](<https://intercap.com/3dns>), and its [application announces its acquisition by .box](<https://app.3dns.box/>).

However, its [wind-down notice](<https://3dns.box/transfer-to-namesilo>) announced the end of tokenization and renewals and directed non-`.box` domains to NameSilo by **2026-09-30**, with their Web3 functionality removed.
`.box` names remain managed at My.Box (see below).
We should therefore treat 3DNS as **a historical example of the architecture**, rather than a current candidate for our proposed service.

##### Unstoppable Domains: DNS Products

Alongside names such as [our `.brave` domain](#unstoppable-domains:-.brave), Unstoppable offers conventional DNS domains and [tokenization into wallet-held NFTs](<https://support.unstoppabledomains.com/support/solutions/articles/48001255554-tokenization-for-dns-domains>).
Its [DNS-management guide](<https://support.unstoppabledomains.com/support/solutions/articles/48001248014-how-to-update-dns-records>) describes standard records and nameservers hosted through Google Cloud.
That is promising for combining wallet ownership with familiar DNS management, but the precise relationship between on-chain records, wallet authorization, and published DNS changes needs verification before treating it as the service described above.

##### Namefi

[Namefi](<https://namefi.io/r/en/blog/dns-on-tokenized-domains>) combines conventional domains with NFT-based ownership and transfers.
Its explanation makes the division clear: the blockchain governs ownership, while resolution continues through conventional DNS providers; tokenization itself introduces no new renewal mechanism.
It therefore fits wallet-controlled ownership more closely than our proposed contract-managed DNS and payment workflow.

##### Freename

Freename offers conventional registration, while its [Mirroring API](<https://freename.com/apis/mirroring-api>) lets registrars represent existing DNS domains as Web3 assets without replacing their underlying domain infrastructure.
The emphasis is on tokenization, wallet associations, and additional Web3 utilities.
This is another potential integration building block, although those capabilities alone do not demonstrate the prepaid registration, renewal, and DNS-hosting service I want.

##### .box / My.Box

`.box` is a conventional DNS top-level domain, but [My.Box's current product](<https://my.box/>) starts with an ENS-compatible name held in our wallet.
The matching DNS registration is an **optional upgrade**, and its DNS records are stored off-chain, as its [registration agreement](<https://my.box/registration-agreement>) explains.
That makes it a more distant match: it focuses on a particular namespace and on-chain identity rather than a general domain-service balance.
Nevertheless, it illustrates how wallet-held naming and ordinary DNS access can be combined once the DNS service is activated.

##### Handshake

[Handshake](<https://hsd-dev.org/>) takes a different approach: its blockchain manages ownership, registration, renewal, and delegation of **top-level names in an alternative DNS root**.
It reuses the DNS protocol, while replacing the conventional root's source of authority.
Names are acquired through [auctions using its native HNS coin](<https://hsd-dev.org/guides/auctions.html>) and require periodic renewal transactions.
This provides decentralized name control, but does not register or take over a conventional domain such as `weisser-zwerg.dev`.

> **Handshake is the protocol and blockchain; Namebase is a service provider built around it.** [Namebase](<https://namebase.io/faq>) operates registry/registrar and DNS-hosting services for domains under participating Handshake top-level names. Its separate [self-custody wallet](<https://namebase.io/wallet>) lets us hold HNS, participate in auctions, and manage top-level names on-chain.
>
> We can also use Handshake with other wallets and our own node or resolver; using Namebase is optional. The Namebase Learning Center linked below provides practical guides from that service provider.

Handshake's [on-chain resource records](<https://hsd-dev.org/guides/resource-records.html>) normally refer queries to authoritative nameservers, which serve the website's A, AAAA, CNAME, and other records.
Our idea of [operating those nameservers ourselves](#operating-our-own-authoritative-dns) still applies, including the hosting requirements discussed above.

The main gap is **access without reader configuration**: ordinary DNS resolvers generally do not consult the Handshake root.
DNS protocol compatibility alone does not make a Handshake name resolve for everyone.
Several approaches could help:

* **Combine resolution locally.** Our [split-DNS setup for `.incus`](../home-server-infrastructure/#split-dns-for-incus-with-systemd-resolved) provides a useful analogy: route selected Handshake suffixes to a Handshake resolver, keep `.incus` on its local resolver, and send conventional names through the normal DNS path. This routes queries according to an explicit policy rather than merging competing answers. Alternatively, `hsd` already implements [fallback to ICANN for existing TLDs that have not been registered on its blockchain](<https://hsd-dev.org/hsd/dns_server.js.html>). Either arrangement helps devices using that resolver; it does not change how visitors elsewhere resolve names. A browser using its own encrypted-DNS provider would also need compatible settings.
* **Add browser integration.** A Handshake extension could provide browser-specific access, much as [Wayfinder did in our Arweave experiment](../publishing-arweave-ario-basics/#use-wayfinder-in-the-browser). [LinkFrame](<https://github.com/execc/link-frame>) illustrates this approach, but is an older project whose compatibility with current browsers would need checking before choosing it. Each reader would still need the integration.
* **Use a gateway.** The [Namebase resolution guide](<https://learn.namebase.io/development/resolving-handshake>) also describes gateway access. A gateway exposes the website through a conventional DNS hostname, so readers can use a normal URL, at the cost of depending on that gateway and using its address.

**Resolving the name and trusting its HTTPS certificate are separate steps.** DNS configuration alone does not give a browser support for Handshake's DNSSEC/DANE certificate authentication; [Let's DANE](<https://github.com/buffrr/letsdane>) is an experimental proxy approach to that additional integration.
An initial experiment could route one selected Handshake suffix through our local DNS setup, then verify both resolution and HTTPS before choosing how to make it accessible to other readers.

##### User Voices

These personal accounts and customer exchanges connect the service descriptions with practical experience:

1. **Doug Belshaw - [Why I care about running a private, resilient blog](<https://archive.dougbelshaw.com/open-thinkering/private-resilient-blog/>)** (**30 December 2025**).
   Describes a working stack using Njalla for the domain, DNS, and VPS, with DNSSEC, shorter TTLs, backups, and an onion address.
   The blog runs on [Ghost](<https://ghost.org/>), an open-source publishing platform.
   Belshaw publishes under his real name, so this demonstrates privacy and resilience rather than an anonymous publishing identity.

2. **jtagcat - [This blog must move](<https://tail.c7.ee/blog-must-move/>)** (**23 August 2026**).
   Reports a `.cat` registry objection to the registration arrangement used through Njalla, followed by moving the blog from `tail.jtag.cat` to `tail.c7.ee`.
   The account highlights TLD compatibility, email migration, recovery dependencies, and the cost of changing a long-lived pseudonym's domain.
   It does not establish equivalent anonymity for the replacement domain.

3. **[Mynymbox customer and provider exchange](<https://monerica.io/site/mynymbox>)** (**2-6 July 2026**).
   A customer could log in through the onion interface, but DNS management failed with a licensing error.
   Mynymbox acknowledged that the onion hostname was missing from the module's licence configuration; the customer confirmed the fix while still reporting difficulty accessing the clearnet interface through Tor.
   This is a concrete example of testing administration beyond signup.

4. **Marius - [Njalla Has Silently Changed: A Word of Caution](<https://xn--gckvb8fzb.com/njalla-has-silently-changed-a-word-of-caution/>)** (**14 September 2025**, updated **24 November 2025**).
   A longstanding customer investigates a change in Njalla's operating company and jurisdiction through nameserver lookups, archived terms, and support correspondence.
   It explores the continuing trust relationship with an intermediary; the documented exchanges should be distinguished from the author's interpretations of their legal implications.

5. **Privacy Guides - [Private Domain Registrars and VPS Providers](<https://discuss.privacyguides.net/t/private-domain-registrars-and-vps-providers/33824>)** (**December 2025**).
   The opening poster describes buying a Njalla domain, testing Proton email, encountering Spamhaus blocklisting, and then obtaining a different domain through Cloudflare that worked for those tests.
   This concerns email deliverability rather than a demonstrated failure of website resolution, and illustrates a compromise between privacy arrangements and service compatibility.

6. **Tactical Tech - [Domain Games: Role-playing an online identity](<https://www.exposingtheinvisible.org/en/guides/domain-games/>)** (**7 December 2017**, updated **31 July 2020**).
   An older, detailed account of an actual pseudonymous registration experiment: separate contact and payment arrangements, Tor/Tails, rejected purchases, verification, and continued account access.
   Its analysis of public and private linkability remains useful.
   The authors acknowledge that their false registration details violated their registrar agreement, making this a historical case study rather than a current registration recipe.

For our own setup, we should check **TLD compatibility**, keep recovery arrangements independent of the domain, and test DNS administration through the privacy route we intend to use.

### IPFS as a Service

After the [Flux IPFS experiment](#learning-flux-ipfs-by-foot), I wondered whether operating a complete container deployment was overkill just to keep a static website pinned on IPFS.
We had configured containers, persistent volumes, exposed ports, and peer connectivity, and we remained responsible for maintaining the nodes and restoring pins after a hosting-node replacement.
That control is useful, but for this particular task I wanted something slimmer.

By **IPFS as a Service**, I mean handing a content-addressed publication to a provider that operates the storage infrastructure and keeps its blocks available.
We build the website locally, upload its directory or a CAR archive containing its IPFS blocks, and verify that the complete publication is retained and retrievable.
The provider takes care of running the storage nodes.

The directory CID still identifies the publication independently of the provider.
We can keep using the naming arrangements above, and a later update produces a new revision whose CID we assign to the name.
The operational work moves to the service provider; we still need to understand its retention terms, costs, authentication, and payment model.

We had already considered this idea in the [FluxDrive discussion](#ipfs-and-fluxdrive), where the missing directory-root workflow prevented us from proceeding.
That led me to look at **Filebase** and **Filecoin**.

#### InterPlanetary Name System (IPNS)

The [InterPlanetary Name System (IPNS)](<https://docs.ipfs.tech/concepts/ipns/>) provides a stable, updateable pointer, much like the [Swarm feed in our earlier experiment](../publishing-ethereum-swarm-basics/#put-a-stable-feed-in-front).
Its public name is an opaque identifier derived from a public key.
The key holder signs updates pointing to successive website CIDs, without a blockchain transaction.
Supporting gateways resolve `/ipns/<name>/`; [ENS](#ens-names) or [DNSLink](<https://docs.ipfs.tech/concepts/dnslink/>) can supply a human-readable name in front of it.

IPNS records need periodic republication, and the website's blocks still need to remain pinned separately.
We have not configured IPNS in this experiment.

#### Filebase

##### History

[Filebase](<https://filebase.com/>) grew out of the decentralized-storage ecosystem.
Its Sia integration went live in **May 2019**, and its [March 2022 IPFS launch](<https://filebase.com/blog/introducing-support-for-ipfs-backed-by-decentralized-storage/>) initially used Sia as the storage backend.
In **August 2023**, Filebase [announced the retirement of its Sia integration](<https://filebase.com/blog/sunsetting-sia/>) after lower-than-expected adoption, with the migration window ending on **15 November 2023**.
[Sia](<https://sia.tech/>) itself continues to operate.

For our experiment today, Filebase provides a **traditional, account-based managed service**: [sign-up requires an email address, password, and email verification](<https://filebase.com/docs/get-started/sign-up>), and API access uses company-issued credentials.
IPFS still supplies content addressing and distribution, while we rely on Filebase as the storage provider.

##### Sign-Up and Console

I [signed up for a free Filebase account](<https://filebase.com/docs/get-started/sign-up>), which includes **5 GB of storage**, and confirmed my email address.
That is ample capacity for this experiment, but I initially found no console workflow for publishing the complete website on the free plan:

* **Import by CID** required a paid plan, so I could not simply ask Filebase to retain our existing Flux publications through that interface.
* Inside an IPFS bucket, **Upload → Folder** also required a paid plan.

Under **Buckets → Create Bucket**, I selected **IPFS** and left **Import Source** at **None**.
Creating the **bucket itself** worked on the free plan.
All our uploaded objects live under this bucket, so it is a prerequisite for the S3 workflow below.

> My first choice, `ipfs`, was already taken: bucket names must be [globally unique across Filebase accounts](<https://filebase.com/docs/get-started/create-a-bucket#bucket-naming-rules>).
> I accepted the suggested name, **`delightful-purple-lark`**.
> Use your own available bucket name when following along.

The bucket name identifies our storage container in Filebase's shared S3 namespace and appears in object URLs such as `https://s3.filebase.com/delightful-purple-lark/v1.car`.
For a reader-facing portal, Filebase uses a **separate gateway name**.
That name must [also be globally unique](<https://filebase.com/docs/ipfs/gateways/managing-dedicated-gateways#create-a-gateway>), since it becomes a hostname under `myfilebase.com`.

> Under **Hosting → Gateways**, my console lists **`great-copper-penguin`** as the **default gateway** and shows **1/1 Gateways**.
> Its base URL is `https://great-copper-penguin.myfilebase.com/`; the storage bucket remains `delightful-purple-lark`.

Individual file uploads were available, which suggested another possibility: package the website into one archive and upload that.
The distinction between uploading an archive and importing its contents turned out to matter.
The following results describe my free-account tests.

##### CAR Upload

A **Content Addressable aRchive (CAR)** packages IPFS blocks and their CIDs, including the root CID from which our directory can be traversed.
Like a TAR file, it puts several pieces of data into one file; its contents are content-addressed blocks rather than an ordinary list of filesystem entries.
The [CAR format](<https://ipld.io/specs/transport/car/carv1/>) does not compress those blocks by default.

This gives us a workflow we can run without a local IPFS daemon: build the website, construct its IPFS directory and archive locally, then send the CAR to a storage provider.
Filebase [documents CAR imports through its S3-compatible API](<https://filebase.com/docs/ipfs/pinning/pinning-files#pinning-a-folder>), using the metadata header **`x-amz-meta-import: car`**.
That is the path that worked with my free account.

**Prepare the archive.** Continue with the saved builds from the IPFS experiment:

```bash
cd "$HOME/tmp/publishing-flux-basics/ipfs"
install -d filebase/records

# Reuse an existing archive when resuming the experiment.
if [ ! -e v1.car ]; then
  npx --yes ipfs-car@3.1.0 pack ./builds/v1 --output v1.car
fi
npx --yes ipfs-car@3.1.0 roots v1.car
npx --yes ipfs-car@3.1.0 ls v1.car --verbose
```

I used [`ipfs-car` 3.1.0](<https://www.npmjs.com/package/ipfs-car/v/3.1.0>).

> Its command is **`pack`**, not the older `--pack` syntax still shown in Filebase's guide.

The directory root was exactly our original version 1 CID, `bafybeiho5j5jbecx32fbxive32ddxanaryw6zvyqzu2ieghyayb5qvrk7i`.
I also unpacked the archive, which verifies the block hashes, and compared both extracted files with the saved build.
Matching import settings matter when reproducing an existing CID; the CAR then carries those already-addressed blocks to Filebase.

**Configure authentication.** Open **Access Keys → S3 API** in the [Filebase Console](<https://console.filebase.com/keys>).
The fields labelled **Access token** and **Secret key** are the S3 access-key pair.
Filebase issues them, and `curl` uses them to sign requests with **AWS Signature Version 4**.

> We do not need an AWS account or the AWS CLI.

Store the pair outside Git in a private curl configuration. Create the file if needed, then fill it using a text editor:

```bash
install -d -m 700 "$HOME/.config/filebase"
touch "$HOME/.config/filebase/ipfs.curl"
chmod 600 "$HOME/.config/filebase/ipfs.curl"
```

Its contents should be:

```text
aws-sigv4 = "aws:amz:us-east-1:s3"
user = "YOUR_FILEBASE_ACCESS_TOKEN:YOUR_FILEBASE_SECRET_KEY"
```

The secret remains in that local file, and the upload command refers only to its path.
See the [access-key documentation](<https://filebase.com/docs/get-started/access-keys>) for the credential model.
The console's generic S3 panel showed `s3.filebase.io` with region `auto`; the IPFS guide specified **`s3.filebase.com` with `us-east-1`**, which I used for the successful imports below.

**Import the CAR.** The example uses my bucket name; replace it with your own.
Use a fresh object name for a new publication revision so earlier versions remain available.

```bash
filebase_bucket=delightful-purple-lark
filebase_revision=v1
filebase_car="$filebase_revision.car"
filebase_sha256=$(sha256sum "$filebase_car" | cut -d ' ' -f 1)
filebase_object_url="https://s3.filebase.com/$filebase_bucket/$filebase_car"

curl --disable --config "$HOME/.config/filebase/ipfs.curl" \
  --fail-with-body --silent --show-error \
  --header "x-amz-content-sha256: $filebase_sha256" \
  --header 'Content-Type: application/vnd.ipld.car' \
  --header 'x-amz-meta-import: car' \
  --upload-file "$filebase_car" \
  --dump-header "filebase/records/$filebase_revision-upload.headers" \
  --output "filebase/records/$filebase_revision-upload.body" \
  "$filebase_object_url"
```

This is an authenticated **HTTP PUT** of the archive into the existing bucket.
The body hash participates in signing, and `x-amz-meta-import: car` asks Filebase to import the archive's blocks and expose its directory root.
My request returned **HTTP 200** and the expected root CID in **`x-amz-meta-cid`**.

**Verify the stored object and website.** An authenticated HEAD request gives us the object's metadata:

```bash
curl --disable --config "$HOME/.config/filebase/ipfs.curl" \
  --fail-with-body --silent --show-error --head \
  "$filebase_object_url" > "filebase/records/$filebase_revision-head.headers"

rg -i '^(HTTP/|x-amz-meta-(cid|import|pinning-status):)' \
  "filebase/records/$filebase_revision-head.headers"
```

For version 1, the relevant values were:

```text
x-amz-meta-cid: bafybeiho5j5jbecx32fbxive32ddxanaryw6zvyqzu2ieghyayb5qvrk7i
x-amz-meta-import: car
x-amz-meta-pinning-status: pinned
```

The returned CID must match the root printed by `ipfs-car roots`.
Then retrieve both website files and compare them with the saved build:

```bash
filebase_cid=$(npx --yes ipfs-car@3.1.0 roots "$filebase_car")
filebase_gateway="https://ipfs.filebase.io/ipfs/$filebase_cid"

curl --fail --silent --show-error "$filebase_gateway/index.html" \
  > "filebase/records/$filebase_revision-index.html"
curl --fail --silent --show-error "$filebase_gateway/style.css" \
  > "filebase/records/$filebase_revision-style.css"
cmp "builds/$filebase_revision/index.html" "filebase/records/$filebase_revision-index.html"
cmp "builds/$filebase_revision/style.css" "filebase/records/$filebase_revision-style.css"
```

I repeated the CAR import for **version 2**, preserving its original CID too.
To test genuinely new content, I created **version 3**, with new HTML headed **Hello from Filebase** and the unchanged stylesheet, and published that revision **only through Filebase**.

| Revision | CAR size | Verified website |
| --- | --- | --- |
| Version 1 | 1,140 bytes | [Original version 1 CID](<https://ipfs.filebase.io/ipfs/bafybeiho5j5jbecx32fbxive32ddxanaryw6zvyqzu2ieghyayb5qvrk7i/>) |
| Version 2 | 1,152 bytes | [Original version 2 CID](<https://ipfs.filebase.io/ipfs/bafybeif2i5cegydqidcvtrbdxpvjm6kwyixhfble5evphqese5dzra2gne/>) |
| Version 3 | 1,185 bytes | [New Filebase publication](<https://ipfs.filebase.io/ipfs/bafybeihacy4psn3pjdnbwyasx5wxahqi3iyemzvw2osy2ukrdby3gwbtiu/>) |

All three objects reported **pinned**, and the retrieved HTML and CSS matched their local builds byte for byte.
The **S3 Private** label in the console concerned access through the S3 API: an unauthenticated S3 request returned 403, while the website remained public through its IPFS CID.

Alongside the shared gateway at `https://ipfs.filebase.io`, I could retrieve [version 3 through my account's gateway](<https://great-copper-penguin.myfilebase.com/ipfs/bafybeihacy4psn3pjdnbwyasx5wxahqi3iyemzvw2osy2ukrdby3gwbtiu/>).
Its HTML and stylesheet matched the saved build byte for byte through this hostname too.
Both are Filebase entry points to the same publication: the gateway name chooses the portal, and the CID after `/ipfs/` chooses the content.

**Uploading a CAR through the console did something different.**
I prepared a separate **version 4** and used **Upload → File** to upload `v4.car` in the same bucket.
The console accepted and pinned the file, but its returned CID was [the archive itself](<https://ipfs.filebase.io/ipfs/QmREQfxce4nxKWGMMks5k7LUE4WeiXq8yd5xJbQfvQf9D5>), rather than the directory root `bafybeiczpaczyyru6vwhgockwugfxb2vll3sisdh5wxrrvi5taq2nbgyc4` recorded inside it.
Retrieving that console CID returned the exact **1,180-byte CAR file**; appending `/index.html` returned **404**.
Its S3 metadata lacked the `import: car` setting present on our successful API imports.
The [same archive CID through my account's gateway](<https://great-copper-penguin.myfilebase.com/ipfs/QmREQfxce4nxKWGMMks5k7LUE4WeiXq8yd5xJbQfvQf9D5>) behaved identically: it returned the CAR bytes, with 404 for `/index.html`.

The test result summary is therefore: **the S3 API's CAR-import operation worked on my free account; the console's ordinary file upload stored the archive as a file**.
The `.car` extension and a **Pinned** status alone did not establish that Filebase had imported the website directory.

##### Conclusion

For our publishing purposes, Filebase's **5 GB of free storage is a huge allowance**.
The tested S3 CAR-import workflow lets us publish complete IPFS websites, retain earlier revisions, and verify the results without operating our own storage nodes or containers.
As long as our storage and gateway traffic remain within the free-plan limits, Filebase could therefore serve as a **free IPFS backend for our publishing project**.

The trade-off is a **conventional account with email-based sign-up**: we need an email address, a password, and email verification.
We rely on Filebase to retain the publications under its service terms, while the CIDs let us keep using the same content references and naming arrangements.

#### Filecoin

##### History and What We Want to Test

[Filecoin and IPFS](<https://docs.ipfs.tech/concepts/faq/#what-is-the-connection-between-ipfs-and-filecoin>) were both created by Protocol Labs as complementary protocols.
Filecoin's [mainnet went live on 15 October 2020](<https://filecoin.io/blog/filecoin-mainnet-is-live>).
IPFS supplies content addressing, discovery, and transfer; Filecoin adds an economic arrangement in which independent storage providers receive payment for retaining data and cryptographically proving that they still hold it.
The website files live on the providers' storage, while blockchain records coordinate commitments, proofs, and payments.

The ecosystem's funding arrangements have also been changing.
In the Arweave article, I discussed [Interplanetary Shipyard ending its IPFS work in 2026](<../publishing-arweave-ario-basics/#interplanetary-file-system-(ipfs):-interplanetary-shipyard-ends-its-ipfs-work>).
That episode illustrates why storage incentives and the continued maintenance of clients, gateways, and public infrastructure need to be considered separately.

For this experiment, we use [Filecoin Drive](<https://filecoin.io/products/drive>) at [pin.filecoin.cloud](<https://pin.filecoin.cloud/>), which provides a browser interface for wallet connection, storage funding, and file or folder uploads.
This brings Filecoin-backed IPFS publishing within reach without operating our own containers or IPFS nodes.

After the [Filebase experiment](#filebase), I wanted to try that workflow with **wallet-based authorization and payments**, using independently operated storage providers.
We will publish another small website containing `index.html` and `style.css`, keep it public, and check that readers can retrieve both files through IPFS.
We will also verify that **two different providers have registered storage copies**, and inspect the associated payment arrangements.

The walkthrough records my experiment, including the **obstacles**, the eventual successful publication, and **the repair needed** to complete the second copy.

##### Our Wallet and the Two Consoles

I used **MetaMask** with the account `0x031dD3D314348a2CC3A74856fe6CA07530eD9b3F`.
We select [Filecoin Mainnet in MetaMask](<https://docs.filecoin.io/networks-and-tools/assets/metamask-setup>), whose EVM chain ID is **314**.
Its Ethereum-compatible interface lets us use an existing `0x...` account, but balances belong to the selected blockchain.
ETH on Ethereum and USDC on Polygon do not directly pay our Filecoin expenses.

We need two currencies on Filecoin:

| Currency | Purpose in this experiment |
| --- | --- |
| **Native FIL** | Pays gas for the blockchain transactions we authorize through MetaMask. |
| **USDFC** | Funds storage payments to providers through Filecoin Pay. |

<br>

The browser workflow spans two applications:

| Console | What we do there |
| --- | --- |
| [Filecoin Drive](<https://pin.filecoin.cloud/>) | Upload folders, choose public or private storage, inspect content identifiers and confirmed copies, and open or share the publication. |
| [Filecoin Pay Console](<https://pay.filecoin.cloud/console>) | Add storage funds, manage service authorizations, inspect balances and payment rails, and withdraw available funds. |

<br>

Connect **the same MetaMask account** to both.
In the Pay Console, I selected **Connect existing wallet**.
This route required **no email registration**; the console also offered email or Google sign-in for users wanting it to create a wallet.
The [Filecoin quickstart](<https://docs.filecoin.io/getting-started/quickstart>) describes both routes.

**Wallet funds and the storage deposit are separate balances.**
MetaMask retains our wallet keys, and native FIL stays in our account to pay gas.
USDFC held at that MetaMask address is also a wallet balance, available for transfers, swaps, or a deposit.

USDFC funds deposited into [Filecoin Pay](<https://docs.filecoin.cloud/core-concepts/filecoin-pay-overview/>) are **held by a smart contract**, not in our own wallet.

> The deposited USDFC does not appear as part of our MetaMask token balance.<br>
> **MetaMask can show zero USDFC while Filecoin Pay has a funded storage balance.**

This smart contract records the balance credited to our address.
The Pay Console displays and manages this contract account through our connected wallet.

> USDFC held directly in our wallet may also need to be [imported as a custom token](<https://support.metamask.com/manage-crypto/tokens/how-to-display-tokens-in-metamask/>) before MetaMask displays it.
> We will cover the import steps when withdrawing USDFC to obtain more FIL.

We authorize the Warm Storage service to arrange payments from that deposit.
Its **payment rails** record the payer, provider, rate, and associated payment conditions, allowing billing to continue without a new wallet confirmation for every charge.
Some deposited funds are reserved to cover obligations, acting as escrow until the relevant storage and payment obligations have been settled.
The deposit therefore includes both funds available for future use and amounts committed under the contract's rules.
Available, unlocked funds can be withdrawn through a wallet-authorized transaction.

##### Fund Storage from Polygon

I already had **USDC on Polygon**, so I used the Pay Console's **Swap to USDFC** route with **5 USDC** as my experiment budget.
Its Squid-powered funding dialog combines the cross-chain conversion with a deposit into Filecoin Pay and an optional native-FIL top-up for the wallet.
The [Filecoin quickstart](<https://docs.filecoin.io/getting-started/quickstart>) documents this funding option.

To follow the same route:

1. Open the [Pay Console](<https://pay.filecoin.cloud/console>) with the same MetaMask account used in Drive.
2. Select **Add funds → Swap to USDFC**, then choose **Polygon** and **USDC** as the source.
3. Enter the amount and leave **Include 0.05 FIL for transaction fees** enabled. This was the option shown during my test.
4. Select **Review** and inspect the expected USDFC deposit, FIL top-up, and charges. The quote can change; 5 USDC was my chosen budget.
5. Confirm the requested approval and funding transaction in MetaMask. The source transaction needs gas on Polygon; the FIL top-up supplies gas on Filecoin.

The resulting **USDFC goes directly into the payment contract**, while **native FIL goes to the connected wallet**.

> **If "USDC balance is unavailable" appears:** this was my first obstacle, before I could fund storage.
> Chrome's developer tools showed the console making Polygon RPC requests to `polygon.drpc.org` and `polygon-bor-rpc.publicnode.com`, with `ERR_CONNECTION_REFUSED` errors.
> DNS queries returned `0.0.0.0`; Pi-hole reported **Blocked (external, NXRA)**, which [Quad9 documents as an upstream block](<https://docs.quad9.net/Setup_Guides/Miscellaneous/Pi-Hole/#blocked-domains>).
>
> My DNS path was **Pi-hole → dnscrypt-proxy → Quad9**. Local Pi-hole allowlist entries did not override Quad9's filtering.
> I resolved this by forwarding lookups for just those two hostnames through Cloudflare, preserving Quad9 for other domains.
> Changing MetaMask's RPC would not fix these requests: the console made its own browser-side connections to the Polygon endpoints.
> The useful diagnostic is to check the failed requests and DNS responses.

After resolving the balance lookup, I completed the [5 USDC funding transaction on Polygon](<https://polygonscan.com/tx/0xe2ae1443e992685537fc0d109ce7d2f1d87417de4638736a4def0bc3275366a2>).
The balances checked after funding were:

| Location on Filecoin Mainnet | Observed balance | Purpose |
| --- | --- | --- |
| Filecoin Pay contract account | **4.923164 USDFC** | Storage funding credited to my wallet address. |
| MetaMask account: native FIL | **0.062503 FIL** | Wallet balance available for Filecoin transaction fees. |
| MetaMask account: USDFC | **0 USDFC** | The converted storage funds had been deposited directly into Filecoin Pay. |

<br>

The difference between 5 USDC spent and 4.923164 USDFC deposited also helped fund the FIL top-up, so we cannot count the whole difference as fees.

> At this stage, the deposit had no storage lockup or recurring payment rate; storage authorization and publication still lay ahead.

**The interface also showed Squid status errors after the transfer.**
Browser requests to Squid's tracking API returned **HTTP 404**, but independent checks on Filecoin confirmed that both the deposit and wallet funds had arrived.
I did not establish the cause of those status errors, and they should be kept separate from the earlier DNS problem.
Before repeating a funding operation, check the source transaction, the Pay Console's deposit balance, and MetaMask's native-FIL balance on Filecoin Mainnet.

**Pay's FIL top-up and Drive's setup requirement were misaligned.**
The Pay dialog offered **0.05 FIL**, while Drive required a wallet balance of at least **0.1 FIL** to continue setup.
Increasing the USDC amount did not increase that fixed FIL top-up.
My storage deposit was sufficient, but my acquired wallet balance of **0.062503 FIL** still failed Drive's check.

> The 0.1 FIL figure was Drive's application-level balance threshold; it did not mean that setup would consume 0.1 FIL in transaction fees.
> Completing Pay's funding flow therefore left me needing another FIL top-up before I could continue in Drive.
>
> I found no separate FIL-only purchase in the Pay Console: its FIL top-up was bundled with another USDFC deposit.
> Another USDFC deposit could include a second **0.05 FIL** top-up even though my wallet already held FIL; the [console's implementation keeps that option available](<https://github.com/FilOzone/filecoin-pay-explorer/blob/0e2fb84d0fe1a2d3f76108f8fdab697d8b49497d/apps/explorer/src/components/UserConsole/FundsSection/components/DirectSquidDepositDialog.tsx#L452-L459>).
> That would have brought my balance to about **0.1125 FIL before subsequent transaction fees**, while also adding more storage credit.
>
> I chose to use some of my existing USDFC deposit to obtain FIL through an external swap service, [Sushi](https://www.sushi.com/), as described next.

That mismatch led to the next detour.

##### Get Enough FIL to Complete Setup

Drive's **0.1 FIL minimum balance** was still above the approximately **0.0625 FIL** in my wallet after Pay's funding flow.
I chose to convert **0.1 USDFC from my existing storage deposit** into native FIL, keeping the remaining operations on Filecoin Mainnet.
The FIL already in the wallet was sufficient to pay for these transactions.

**Withdraw a small amount from Filecoin Pay.**
In the [Pay Console](<https://pay.filecoin.cloud/console>), select **Withdraw**, enter **0.1 USDFC**, and confirm the transaction in MetaMask using the connected account on Filecoin Mainnet.
This uses the contract's [withdrawal of available, unlocked funds](<https://docs.filecoin.cloud/developer-guides/payments/payment-operations/#withdrawing-unlocked-funds>).

My [withdrawal transaction](<https://filfox.info/en/tx/0xa819a431cb2258485755afd515a820e3c2341d6061a1f35674e130bd83e32ccc>) moved **0.1 USDFC into my wallet**, leaving approximately **4.823164 USDFC** deposited for storage.

> The explorer's **0 FIL transferred** readout is consistent with our transaction: USDFC tokens were transferred, while FIL paid the gas fee.

**Make USDFC visible in MetaMask.**
I initially could not see the withdrawn tokens, even with Filecoin Mainnet selected.
To display them, I first had to import the token into MetaMask.

With Filecoin Mainnet selected, open MetaMask's token-management menu and choose **Add custom token** or **Import tokens**, depending on the version.
Use these values:

| Field | Value |
| --- | --- |
| Token contract address | `0x80b98d3aa09ffff255c3ba4a241111ff1262f045` |
| Symbol | `USDFC` |
| Decimals | `18` |

<br>

Confirm the import; MetaMask should then display the existing wallet balance.
This [token-import operation](<https://support.metamask.com/manage-crypto/tokens/how-to-display-tokens-in-metamask/>) updates the wallet's display.

**Swap USDFC for native FIL through Sushi.**
Open [Sushi with USDFC → native FIL selected on Filecoin](<https://www.sushi.com/filecoin/swap?token0=0x80b98d3aa09ffff255c3ba4a241111ff1262f045&token1=NATIVE>) and connect the same MetaMask account.
I exchanged the full **0.1 USDFC** withdrawn above.
Enter the amount on the **USDFC input side**, check that the output is **native FIL**, and review the current quote and fees.
The amount of FIL received depends on the quote at the time.

This step required **two separate blockchain transactions!**

> I found this very confusing: all the other swap platforms we had used in previous experiments performed the swap without requiring this two-step process.

| Transaction | What it did in my experiment |
| --- | --- |
| [Spending approval](<https://filfox.info/en/tx/0xc5ed3e3c681a8ba9e16bf433e0fb187ecef3e613f9086f2beff5ada832024bde>) | Authorized Sushi's swap contract to spend up to **0.1 USDFC**. The tokens remained in my wallet. |
| [Actual swap](<https://filfox.info/en/tx/0x873bb4240990111afd6e790e16986bad80e20a0a42fc5a69a86a350900cf1fe1>) | Spent that **0.1 USDFC** and delivered native FIL to my wallet. |

<br>

I initially thought the swap had finished after approving the spending cap, but my USDFC balance remained unchanged and the actual swap had not been broadcast.
After the approval is confirmed, return to Sushi, complete **Swap** or **Review swap**, and confirm the second transaction in MetaMask.
Each transaction pays its own FIL gas fee.
We can inspect the two receipts through MetaMask's **Activity** view or the explorer links above.

After the swap, my wallet held approximately **0.253 FIL** and **0 USDFC**, while **4.823164 USDFC** remained deposited in Filecoin Pay.
The swap used the full approved amount, leaving a **zero remaining spending allowance** for that approval.
Refreshing **Drive → Wallet and Storage** now showed enough FIL to complete setup.
Browser-session authorization, encryption-key setup, and storage-payment approval were the remaining steps.

##### Authorize the Browser, Encryption, and Storage Payments

Drive's remaining setup actions used our wallet in three different ways:

| Setup action | What it enables | Wallet operation and gas |
| --- | --- | --- |
| **Authorize browser** | A session key signs permitted storage requests on our behalf until its authorization expires. | Blockchain transaction; pays **FIL gas**. |
| **Add encryption key** | Establishes the browser's access to encryption keys derived from wallet signatures. | Message signatures; **no blockchain transaction or gas**. |
| **Approve storage payments** | Allows Warm Storage to arrange charges and reserve funds against our Filecoin Pay deposit. | Blockchain transaction; pays **FIL gas**. |

<br>

**Authorize the browser session.**
In **Drive → Wallet and Storage**, choose **Authorize browser**, review the requested permissions and session lifetime, and confirm the transaction in MetaMask on Filecoin Mainnet.
My [session-authorization transaction](<https://filecoin.blockscout.com/tx/0x02c27c85f6051bc7881ae605e24b01210d09fd5c4a3fe8b4af2d34a2c0323868>) registered a seven-day session labelled **Filecoin Drive**.
Its three permissions were **create datasets**, **add pieces**, and **schedule piece removals**.

The [session-key mechanism](<https://docs.filecoin.cloud/developer-guides/session-keys/>) lets the browser sign those storage requests **without another MetaMask prompt** for every operation.
The session lifetime limits authorization to make requests.

> MetaMask's main wallet key stays with the wallet, and the session cannot make arbitrary wallet transfers or withdraw our Filecoin Pay balance.
> Its requests can nevertheless create paid storage commitments within the service approval described below.

**Set up the encryption key.**
Drive next asked me to choose **Add encryption key** and approve wallet message-signing requests.
The [documented setup flow](<https://github.com/filecoin-project/filecoin-pin-website/blob/staging/README.md#encryption>) requires this before uploading either public or private files.

> Drive asks for this even though we only want to publish a public website.
> It is a shared prerequisite in Drive's interface; the upload's encryption setting is selected separately afterward.

> For our website, we will turn **Encrypt upload (private)** off in the upload panel so readers receive ordinary HTML and CSS.
> That switch defaults to `on` whenever the panel opens, so check it for each new upload.

> **Why can these signatures expose encrypted files?**
> Drive uses [Keysmith](<https://docs.filecoin.cloud/developer-guides/encryption/keysmith-encryption-keys/>) to derive a secret **group key** from a specific wallet signature.
> That group key lets the application derive the keys for individual encrypted files.
> The displayed **group key ID** identifies the group; it is public metadata, not the secret key.
>
> The derivation is deterministic: the same wallet signing the same derivation request recreates the same key.
> This lets us recover access in another browser using our wallet.
> MetaMask keeps the wallet's private key, but returns the requested signature to the application; for this particular operation, that signature supplies secret input to the [encryption-key derivation](../bip39-bip32-key-derivation/#rationale).
>
> Another site could obtain a matching signature by asking us to sign the same derivation request again.
> For example, a fake Drive page might offer to "restore encryption access", reconstruct the request using our wallet address and public group key ID, and open a MetaMask signing prompt.
> **If we approve that request with the same wallet**, MetaMask returns the matching signature to the fake page.
> The page can then derive the same group key and decrypt files protected by it.
>
> The requesting website's URL is not part of these key-derivation inputs, so another page can reproduce the request.
> It does not need to read the original Drive tab or steal its original signature.
> **Visiting a page or connecting our wallet alone does not provide this signature; approving the matching signing request is the critical step.**
> Knowing our public wallet address or group key ID alone is insufficient; obtaining the derivation signature gives the other site the missing secret input.
>
> No blockchain transaction is broadcast, so there is no gas fee.
> The consequence is access to encrypted content, and revoking a browser session afterward cannot take back an encryption key already copied.
> Drive's [encryption notes](<https://github.com/filecoin-project/filecoin-pin-website/blob/staging/README.md#encryption>) therefore treat these signatures and derived keys as sensitive.
>
> Our HTML and CSS will be published unencrypted; this warning concerns private uploads protected by the group key.

**Authorize storage payments.**
Open **Wallet and Storage → Payment approval**, review the checkbox granting Warm Storage **unlimited rate and lockup allowances**, select **Approve storage payments**, and confirm the transaction in MetaMask.
The [operator-approval model](<https://docs.filecoin.cloud/developer-guides/payments/payment-operations/#approving-operators>) permits the service to create payment rails and lock funds for storage obligations against our deposited USDFC.

My [Warm Storage approval transaction](<https://filecoin.blockscout.com/tx/0xb06874608f1bbf2b978e9eeefa08e36dfa56dcae00abfd732ad5cfc1193ff96c>) succeeded.
The **4.823164 USDFC** deposit remained unchanged, with no storage lockup or recurring payment rate yet; the approval enabled billing for subsequent storage operations.
After refreshing Drive's setup panel, funding and authorizations were ready for our public folder upload.

##### Upload Our Public Website Folder

For Filecoin, I prepared a new **version 5** of our small website:

```text
~/tmp/publishing-flux-basics/ipfs/builds/v5/
├── index.html
└── style.css
```

The HTML is headed **Hello from Filecoin**, identifies itself as version 5, and loads `style.css` through a relative link.
The two source files total **946 bytes**.
I uploaded this revision **only to Filecoin**, keeping its content distinct from the earlier Flux and Filebase publications.

**Upload the folder through Drive.**
With the funded wallet connected and the setup steps complete, open [Filecoin Drive](<https://pin.filecoin.cloud/>):

1. Choose **Upload** and turn **Encrypt upload (private)** **off**. Check this each time a new upload panel opens, since the default is private.
2. Leave **Upload location** empty for this experiment; that field organizes records within Drive.
3. Select **Folder** and choose the entire **`v5` directory**, including both files.
4. Click **Upload** and keep the browser tab open while Drive prepares, transfers, and registers the publication.

Drive constructs the IPFS directory and packages its linked blocks into a **CAR archive in the browser**.
The directory root CID gives `index.html` and `style.css` a common starting point, preserving the relative stylesheet link.
This browser workflow requires no separate `ipfs-car` command or local IPFS node.
It also keeps the folder together as one uploaded item; choosing several individual files would create separate uploads.

> See Drive's [upload instructions](<https://github.com/filecoin-project/filecoin-pin-website/blob/staging/docs/user-guide.md#upload-files>) and [folder-upload explanation](<https://github.com/filecoin-project/filecoin-pin-website/blob/staging/docs/user-guide.md#folders-and-search>).

**Check the resulting publication.**
Open the uploaded folder's details and inspect the current status:

| Check | What we want to see |
| --- | --- |
| Privacy | **Public**, so ordinary IPFS retrieval returns readable website content. |
| Content identifiers | An **IPFS root CID** for the directory and a **Piece CID** for the stored archive. Save both. |
| IPFS indexing | **Indexed**, indicating that the publication has been advertised for discovery. |
| Storage copies | **2 of 2 copies confirmed**, with two different providers reporting **Storage confirmed**. |

<br>

**Stored alone is not our completion criterion.**
Drive can use that label once one copy is confirmed, while another is still pending or has failed.
Likewise, successful file transfer does not by itself establish a registered, paid storage commitment, and indexing does not guarantee that a particular gateway can retrieve the website.
We will inspect the storage records and fetch both HTML and CSS later in the walkthrough.

My first upload attempts failed before reaching this state, which is the next part of the experiment.

##### My First Attempts Failed

In my first attempt, my public folder upload reached **provider 5, Mongo2Stor Mainnet**, at `https://pdp.lotus.dedyn.io` and failed with **HTTP 500**.
The error reported **Failed to store piece data** during the upload to the provider's `/pdp/piece/uploads/<upload-id>` endpoint.
This was a server response from the storage provider.

Drive offered **Retry folder upload**.
I retried with the same `v5` folder and public-upload setting, and the operation failed again:

| Attempt | Result | Error ID |
| --- | --- | --- |
| Initial upload | HTTP 500 - `Failed to store piece data` | `6a08cd1a-16ff-4e87-8b4e-23660bd56d37` |
| Retry | HTTP 500 - `Failed to store piece data` | `1e75d1ff-3cc5-434d-b92c-abf2137d4612` |

<br>

The different error ID confirmed a fresh failed attempt, rather than the interface merely showing the original error again.
I next checked whether the funding, approval, or input files could explain the failure.

**Inspect the setup.**
Drive uses [Synapse SDK and Synapse Core](<https://github.com/FilOzone/synapse-sdk>) together with [Filecoin Pin](<https://github.com/filecoin-project/filecoin-pin>).
I used these software packages for local packaging, read-only contract queries, provider connectivity checks, and a CLI dry run.

These checks established that:

* **Funding and payment approval were sufficient.** The Pay deposit still held approximately **4.823164 USDFC**, Warm Storage was approved, and no storage lockup or recurring payment rate had started.
* **Local packaging worked.** The two-file website produced a **1,232-byte CAR**, matching the browser's reported upload size.
* **Several providers were approved and reachable.** At that check, Warm Storage approved providers **5, 38, 43, and 53**; all four answered `GET /pdp/ping` with **HTTP 200**.
* **A dry run with another provider passed.** Selecting **provider 38, Brown Storage UK**, for one copy produced a ready funding estimate with no additional deposit required.

> A successful ping checks connectivity, and a dry run checks preparation and estimated funding.
> Neither demonstrates that a provider can actually write the uploaded data.
> Provider 5's ping returned 200 while its upload operation returned 500.
> I did **not** execute an upload to provider 38 during this diagnosis; the CLI dry run made no upload or payment.

At the time, Filecoin Cloud's [storage-provider incident](<https://status.filecoin.cloud/incident/1134987>) reported reduced operations and unavailable write API calls.
That was relevant context, but I could not connect my specific error IDs to the incident or establish the provider's internal cause.

**Retry through the browser a couple of days later.**
I returned to Drive with the same saved `v5` directory and again selected a public folder upload.
This time, **provider 5 accepted the upload**, and the [successful registration transaction](<https://filecoin.blockscout.com/tx/0x70d2d7fdfa390977b55748ae6a7be083ec8aac588e8ddd4a4c2b25e3426c7ce3>) created **dataset 2066** and **payment rail 3528**.
The website's HTML and CSS were then retrievable and matched the local files.

I was not able to establish why the earlier errors had disappeared.
The later success shows that this provider could store the publication a couple of days later.

Drive initially confirmed only **1 of 2 copies**, so publication had progressed, but completing the intended redundancy still required the separate repair described later.

##### Understand the Stored Publication

The successful upload gave us several identifiers for different parts of the same arrangement.
Using our first confirmed copy, the relationships are:

| Item | What it represents | Our record |
| --- | --- | --- |
| **IPFS root CID** | The website directory and the links to its HTML and CSS blocks. This is the identifier readers and naming systems use. | `bafybeie63...`, shown in full below. |
| **CAR archive** | A serialized collection of those IPFS blocks, including the directory root. | The browser produced **1,232 bytes** from our 946-byte website. |
| **Piece CID** | Filecoin's cryptographic commitment to the stored piece, which contains our CAR archive. | `bafkzcibdua...`, shown in full below. |
| **Dataset and piece ID** | The registered collection of pieces for this storage arrangement, and a piece's position within it. | **Dataset 2066**, containing our archive as **piece 0**. |
| **Provider** | The operator responsible for storing the piece and submitting possession proofs. | **Provider 5, Mongo2Stor Mainnet**. |
| **Payment rail** | The Filecoin Pay record connecting the payer, payee, recurring rate, and payment conditions. | **Rail 3528**, from my MetaMask account to provider 5's registered payee. |

<br>

```text
index.html + style.css
          |
     IPFS directory  -------- root CID
          |
      CAR archive    -------- Piece CID
          |
  dataset 2066 / piece 0
          |
      provider 5     -------- payment rail 3528
                              my wallet -> provider's payee
```

The [registration transaction](<https://filecoin.blockscout.com/tx/0x70d2d7fdfa390977b55748ae6a7be083ec8aac588e8ddd4a4c2b25e3426c7ce3>) ties these records together: it created the dataset, added the piece and its website metadata, and established the payment rail.
The HTML, CSS, and archive bytes remain on provider storage; the blockchain records the commitments and payment arrangement.
The [piece explorer](<https://pdp.filecoin.cloud/mainnet/piece/bafkzcibduadanyxhdvgrto52emlpawggdqdapbwbesjrmvjyjvzt6uqglwrwbvby>) and [provider explorer](<https://pdp.filecoin.cloud/mainnet/providers/0x010ecc2436e0c5ea4741cd25a27a5476fe7a252c>) offer complementary views of those records.

> If the PDP explorer labels the provider as **Owner**, that identifies the party responsible for the dataset at the storage/proving layer.
> My wallet is the **payer and authorizing identity** in the Warm Storage arrangement.

**The same website can have different archive commitments.**
During diagnosis, I also packed `v5` locally with Filecoin Pin.
Comparing that archive with the browser's uploaded CAR revealed an instructive difference:

```text
Browser CAR:  stylesheet block -> HTML block -> directory block
Local CAR:    HTML block -> stylesheet block -> directory block
```

Both archives were **1,232 bytes** and contained **identical blocks with identical bytes**.
The [CAR format](<https://ipld.io/specs/transport/car/carv1/>) carries the blocks and their identifiers; changing their order in the archive did not change the directory block or any of its links.
The website therefore retained the same root CID, while the different serialized archive bytes produced different Piece CIDs:

```text
IPFS root CID - both archives:
bafybeie63bzkr4iov2wrrufawajkszzeb4thjoim6sozb65ttvtbhytcwe

Piece CID - uploaded browser CAR:
bafkzcibduadanyxhdvgrto52emlpawggdqdapbwbesjrmvjyjvzt6uqglwrwbvby

Piece CID - locally packed diagnostic CAR:
bafkzcibduadam24xqjurzbcgwd6shjesxuupdjtcg43iofdvjgbhsjc7haki2qyk
```

I downloaded the browser-uploaded archive from provider 5 and recomputed its Piece CID and IPFS root CID; both matched the recorded values.
The locally packed archive was a diagnostic artifact, not another uploaded copy.
For the later commit-only repair, I therefore needed the **Piece CID of the archive already held by the provider**.

**Registration and later possession proofs are separate milestones.**
The successful transaction establishes the registered storage arrangement.
Under [Proof of Data Possession (PDP)](<https://docs.filecoin.cloud/core-concepts/pdp-overview/>), the provider must subsequently answer periodic challenges, and contracts verify proofs against the committed data.
Those proofs have their own on-chain history, used by the storage service when accounting for performance and payments.

At the first inspection, the explorer showed **Last proven: Never**, zero missed proving periods, and a future challenge time.
That was consistent with a newly registered dataset awaiting its first proving period.
I had verified registration and current retrieval; I had not yet verified a history of successful periodic proofs.

The later repair added the **same stored Piece CID** on **provider 1**, as **piece 0 in dataset 2069**, with **payment rail 3531**.
That second copy has its own storage and payment records while preserving the website's root CID and the archived publication.

##### Retrieve and Verify the Website

Our public `v5` website was accessible through both of these routes:

* [Open version 5 through the browser gateway](<https://bafybeie63bzkr4iov2wrrufawajkszzeb4thjoim6sozb65ttvtbhytcwe.ipfs.inbrowser.link/>).
* [Open version 5 through Filebase's public gateway](<https://ipfs.filebase.io/ipfs/bafybeie63bzkr4iov2wrrufawajkszzeb4thjoim6sozb65ttvtbhytcwe/>).

Both displayed **Hello from Filecoin**, version 5, with its stylesheet.
The first uses the [service-worker retrieval explained in our Flux IPFS experiment](#why-ipfs.io-and-dweb.link-now-use-the-browser).
The Filebase URL returns ordinary HTML; the browser then requests `style.css` relative to the same directory root.

**Why does Filebase serve a Filecoin publication?**
I uploaded `v5` only to Filecoin Drive.
An [IPFS gateway](<https://docs.ipfs.tech/concepts/ipfs-gateway/>) retrieves content by CID, independently of which service originally accepted the upload.
A recursive gateway can obtain missing blocks from reachable providers, while cached blocks can satisfy later requests.
Filebase's public gateway could therefore retrieve this publication without an upload into my Filebase account.

> Serving the CID through that gateway does **not** create an object in my Filebase bucket or establish a Filebase retention subscription.
> My paid persistence arrangement remains with the Filecoin providers.
>
> A successful gateway request also does not reveal which provider supplied its blocks, or whether the response came from a cache.

**Compare the retrieved files with our saved build.**
From our experiment directory, we can download both files and compare their bytes:

```bash
cd ~/tmp/publishing-flux-basics/ipfs

root_cid=bafybeie63bzkr4iov2wrrufawajkszzeb4thjoim6sozb65ttvtbhytcwe
gateway="https://ipfs.filebase.io/ipfs/$root_cid"
mkdir -p retrieved/v5

curl --fail --location "$gateway/index.html" --output retrieved/v5/index.html
curl --fail --location "$gateway/style.css" --output retrieved/v5/style.css

cmp builds/v5/index.html retrieved/v5/index.html
cmp builds/v5/style.css retrieved/v5/style.css
```

Both comparisons succeeded with no output and exit status **0**.
The saved verification and a fresh retrieval agreed:

| File | Local and retrieved size | Result |
| --- | --- | --- |
| `index.html` | **524 bytes** | Identical bytes. |
| `style.css` | **422 bytes** | Identical bytes. |

<br>

Their SHA-256 hashes also matched.

**A provider endpoint can return CAR data.**
Provider 5 exposes the [stored archive through its Piece CID](<https://pdp.lotus.dedyn.io/piece/bafkzcibduadanyxhdvgrto52emlpawggdqdapbwbesjrmvjyjvzt6uqglwrwbvby>).
That response contains the **1,232-byte CAR** checked in the previous subsection.
Its `/ipfs/<root-CID>/index.html` endpoint also returned **HTTP 200**, but with **`Content-Type: application/vnd.ipld.car`** and a download disposition.
Filebase returned **`text/html`** for the HTML and **`text/css`** for the stylesheet.

The [HTTP gateway specification](<https://docs.ipfs.tech/reference/http/gateway/#trustless-verifiable-retrieval>) distinguishes returning reassembled files from returning blocks in a verifiable CAR stream.
The latter needs a client that can verify and decode those blocks before presenting the page.
A CAR response for one requested path can contain only the blocks needed for that path; it need not equal the complete stored archive.
For ordinary browsing, we use the HTML-serving gateway or the browser service-worker route above.

##### Finish the Missing Second Copy through the SDK

The website worked, but Drive still showed only **1 of 2 copies confirmed**.
Provider 5 had registered its copy; **provider 1, ezpdpz-main**, showed **File received; submission receipt not recorded**.
Pressing **Check status** did not complete that second copy.

**Separate receiving bytes from committing storage.**
The [upload pipeline](<https://docs.filecoin.cloud/developer-guides/storage/upload-pipeline/>) has distinct transfer and registration steps.
A provider can receive and temporarily hold, or *park*, a piece before an authorized commitment registers it in a dataset and establishes its payment arrangement.
Provider 1 already held our browser-uploaded archive, but the corresponding dataset and payment rail were missing.

Drive's [recovery instructions](<https://github.com/filecoin-project/filecoin-pin-website/blob/staging/docs/user-guide.md#refresh-and-recover>) explain that **Check status** refreshes confirmations without restarting unfinished transfer or submission steps.
It could discover a delayed registration, but could not create the missing commitment for us.
The browser also had no provider-1 transaction hash to follow.

I therefore used the SDK to finish that operation while preserving provider 5's working copy.
This repair used **Synapse SDK 2.0.2**, **Synapse Core 0.10.3**, and **Filecoin Pin 2.4.0**.

**Check for a delayed registration first.**
I queried the wallet's datasets again, including records created by Drive rather than filtering for the CLI's own uploads.
Only **dataset 2066 on provider 5** existed.
I also checked that provider 1 was approved for Warm Storage, still held the exact browser-uploaded **Piece CID**, and that the existing Pay deposit and service approval covered the additional copy.
No additional deposit was required.

The Piece CID mattered here: our separately packed local CAR had different bytes and a different commitment, despite identifying the same website.
The repair needed to commit the archive already held by provider 1.

**Authorize a separate CLI session.**
The repair helper generated a new session key locally and produced a Filecoin Pay authorization link for its public address.
I connected the same MetaMask owner account and authorized only:

* **Create data set** (`createDataSet`).
* **Add pieces** (`addPieces`).

This was an on-chain authorization with a small FIL gas fee.
The wallet's main private key remained in MetaMask; the local helper signed storage requests with its delegated key.
Those requests could create storage obligations against the existing approved Pay deposit, so the limited permissions still represented spending authority for storage.
I did not grant piece-removal or service-termination permissions for this repair.
The grant can be revoked through [Filecoin Pay's session-key page](<https://pay.filecoin.cloud/console/session-keys>); see the [session-key model](<https://docs.filecoin.cloud/developer-guides/session-keys/>) for the authorization mechanism.

**The first commit exposed a signing bug.**
The SDK's first commit request failed with **`InvalidSignature`**, before returning a transaction hash.
A fresh chain query still showed only dataset 2066.
The diagnosis led to two different addresses in provider 1's registry entry:

| Role | Provider 1's address |
| --- | --- |
| Storage operator, `serviceProvider` | `0xe08f33C193225a4D21A3bb06F9deDfCfaf0F5Cf3` |
| Registered payment recipient, `payee` | `0x5383C2F8C0d13e5AA74634bD214DED6C9E1fc01B` |

<br>

The dataset-creation signature includes the **payee**.
SDK 2.0.2 filled that field with `provider.serviceProvider`, while the deployed contract verified it against the registered `provider.payee`.
Changing that field changes the signed message, so the contract recovered a different signer and rejected the request.
Provider 5 used the same address for both roles, which is why its successful registration did not expose this mismatch.

This was a bug in the SDK path I used for the repair.

**Verify the correction before submitting it.**
I checked the saved request and corrected it using Synapse Core's lower-level signing API:

1. Recover the original signature using the contract's expected payee. This reproduced the exact unexpected signer address reported by the rejection.
2. Sign the dataset-creation request with **`provider.payee`** in the payee field. Keep the original client request identifier, add-pieces nonce, Piece CID, and metadata.
3. Verify that the corrected signature recovers our authorized CLI session address.
4. Simulate the corrected request against the deployed contracts with **`eth_call`**. The simulation succeeded without broadcasting a transaction.

The upstream project had already merged the same correction in [Synapse SDK PR #1180](<https://github.com/FilOzone/synapse-sdk/pull/1180>).
My preserved SDK 2.0.2 installation still contained the older code.
For this repair, I supplied the corrected presigned authorization as **`extraData`** to **`StorageContext.commit()`**; no dependency upgrade or edit inside `node_modules` was needed.

**Commit the existing piece without uploading it again.**
Provider 1 submitted the [successful repair transaction](<https://filecoin.blockscout.com/tx/0x02fe52b67daded6f8a5784e692c5615fe3552c5baaa9f1290b1a2768c6b80eac>), confirmed in **block 6606062**.
It created **dataset 2069**, registered the existing archive as **piece 0**, and established **payment rail 3531**.
I saved the transaction hash as soon as it was returned, then checked its receipt and the resulting contract state.
The commit required **no archive reupload** and left provider 5's dataset intact.

I verified that both datasets were live, both pieces active, and both payment rails active with the expected payer and registered payees.
Downloading directly from each provider returned the **same 1,232-byte CAR**, matching the saved browser upload byte for byte, its Piece CID, and the website's root CID.
A separate **`filecoin-pin data-set list --all`** check also found both datasets; `--all` included the records carrying Drive's source metadata.

| Copy | Provider | Dataset | Piece ID | Payment rail |
| --- | --- | --- | --- | --- |
| Original, preserved | **5 - Mongo2Stor Mainnet** | **2066** | **0** | **3528** |
| Repaired | **1 - ezpdpz-main** | **2069** | **0** | **3531** |

<br>

Drive subsequently discovered the second registration and showed **Stored - 2 of 2 copies confirmed**, **Indexed**, and **Storage confirmed** for both providers.
For provider 1 it still said **Transaction hash unavailable in this browser**, because the SDK had submitted that operation outside its saved browser workflow.
The old **Last saved progress** entry also left the replication step as **Not verified**.
The contract records, direct retrieval checks, and Drive's current copy count now agreed on two registered copies.

##### Understand the Bill and Compare It with Swarm

For the dollar comparison, I use **1 USDFC ≈ US$1** and the Swarm article's recorded exchange rate.
A Filecoin billing month means **30 days**.

**Separate setup fees from recurring charges.**
Each provider has its own dataset and payment rail, so our two-copy arrangement incurs both sets of charges:

| Component | One provider | Our two providers |
| --- | --- | --- |
| Create a dataset, once | **0.025 USDFC** | **0.050 USDFC** |
| Add one piece, once: `0.008 + 0.003` | **0.011 USDFC** | **0.022 USDFC** |
| **Initial operation fees, total** | **0.036 USDFC** | **0.072 USDFC** |
| Fixed proving-service fee, per 30 days | **0.120 USDFC** | **0.240 USDFC** |
| Size-based storage for our archive, per 30 days | Approximately **0.000000003 USDFC** | Approximately **0.000000006 USDFC** |
| **Recurring total, per 30 days** | **≈0.12 USDFC** | **≈0.24 USDFC** |

<br>

The [pricing breakdown](<https://docs.filecoin.cloud/developer-guides/storage/storage-costs/>) separates the size-based charge of **2.50 USDFC/TiB per 30 days** from the **0.12 USDFC per active, nonempty dataset** proving-service fee.
For our **1,232-byte archive**, the size-based component is almost invisible.
Nearly the entire recurring bill pays for the ongoing proving service, which has overhead even for a tiny publication.
The fixed fee applies per dataset; several pieces or website revisions in the same dataset can share it, while adding pieces still incurs operation fees and increases stored volume.

**Locked funds are separate from money already spent.**
Our initial quote reserved approximately **0.62 USDFC per new copy**: **0.50 USDFC** as a lifecycle reserve for operations, plus about **0.12 USDFC** covering the 30-day streaming-payment lockup.
The **0.036 USDFC** operation charge came out of that lifecycle reserve, leaving **0.464 USDFC** there.
Together with the streaming lockup, that left approximately **0.584 USDFC per copy** reserved after setup, before accrued obligations.

For both copies, the remaining lifecycle reserves therefore totalled **0.928 USDFC**, plus approximately **0.24 USDFC** in streaming lockup: about **1.168 USDFC** reserved.
The **0.072 USDFC** setup charge was already paid from the reserves; adding it again to the initial reserve requirement would count it twice.
Under the [payment and lockup model](<https://docs.filecoin.cloud/cookbooks/payments-and-storage/>), reserved funds secure obligations and cannot all be withdrawn while those obligations remain.
Unused lifecycle reserves can be released when the payment rails are finalized, subject to outstanding charges.

**The dashboard overstated what was available.**
With only the first copy registered, Pay's **Funds overview** showed **Locked <0.001 USDFC** and **Available 4.787 USDFC**.
Direct contract reads, including the SDK's allowance for accrued obligations, showed a different picture:

| One-copy snapshot | Dashboard | Contract-based check |
| --- | --- | --- |
| Remaining deposited balance | **4.787 USDFC** | **≈4.787164 USDFC** |
| Reserved funds and accrued obligations | **<0.001 USDFC** | **≈0.584 USDFC** |
| Currently withdrawable | **4.787 USDFC** | **≈4.203 USDFC** |

<br>

The deposited balance agreed; the displayed locked and available amounts did not.
I did not establish whether the discrepancy arose from indexing or the dashboard calculation.
Its **Funded until 16 March 2030** forecast also reflected the then-current single-copy arrangement, rather than a contractual expiry date for our intended two-copy publication.

After both registrations, the saved contract check showed **4.751164 USDFC remaining** from the **4.823164 USDFC** deposit before uploading: the difference was the **0.072 USDFC** in setup fees.
Only approximately **3.583 USDFC** was available after lockups and accrued obligations at that check.
Those amounts change as storage obligations accrue and payments settle.

**Compare the recurring cost with Swarm.**
In the [Swarm postage purchase](../publishing-ethereum-swarm-basics/#buy-postage-through-the-browser-wallet), I paid **16.8 xBZZ**, funding an estimated **355 days** at the recorded rent.
Using the article's exchange rate of **US$0.0795 per xBZZ** gives:

```text
Swarm:     16.8 × $0.0795 ÷ 355 × 7 ≈ $0.0263 per week
Filecoin:  0.24 USDFC ÷ 30 × 7      ≈ $0.0560 per week
```

| Publishing arrangement | Per week | Per 30 days |
| --- | --- | --- |
| Swarm minimum postage batch | **≈US$0.026**, or **2.6 cents** | **≈US$0.113** |
| Filecoin, one provider | **≈US$0.028**, or **2.8 cents** | **≈US$0.120** |
| Filecoin, our two providers | **≈US$0.056**, or **5.6 cents** | **≈US$0.240** |

<br>

At those snapshots, our two-provider Filecoin arrangement cost roughly **2.1 times** the minimum Swarm batch.
Swarm's **depth-17 batch** buys **512 MiB of nominal capacity**, with lower usable file capacity because of bucket constraints and overhead, and rent applies even to unused capacity.
Filecoin combines the fixed proving fee with the volume actually stored: even **512 MiB on each of our two providers** would total only about **0.2424 USDFC per 30 days**, scarcely above this tiny publication's bill.

Swarm handles distribution and redundancy through its network; we did not separately purchase two named provider copies there.
Its storage rent and xBZZ exchange rate can change, so this is a dated comparison of our experiments.
The totals compare ongoing storage, excluding currency acquisition, wallet gas, naming, and any gateway or CDN retrieval charges.

##### Conclusion and What Drive Could Improve

The experiment ultimately delivered what I wanted: a public website stored with **two independent Filecoin providers**, retrievable through IPFS, with wallet-based authorization and payment and no email registration.
I did not need to keep my own IPFS node or container deployment running.
Both registered copies served the same archive, and the retrieved HTML and CSS matched my saved build.

Getting there, however, was exhausting.
Funding detours, failed uploads, an incomplete second copy, and SDK signature debugging turned a two-file publication into a substantial troubleshooting project.
**That is a user experience that really puts you off.**
I only reached the successful result because I was **really, really determined** to make it work.
Someone who simply wants to publish a small website should be able to complete the browser workflow without investigating contract signatures.

The most useful improvements follow directly from those obstacles:

| Observation | Consequence | Suggested improvement |
| --- | --- | --- |
| Quad9 blocked the console's Polygon RPC domains. | Funding failed with **USDC balance is unavailable**; I had to diagnose and reconfigure DNS. | Treat RPC reachability as a service responsibility: monitor common DNS filters, investigate and resolve blocklist entries, and provide reliable fallbacks and clear connectivity errors. |
| Pay offered **0.05 FIL**; Drive required **0.1 FIL**, with no separate FIL-only purchase in Pay. | Storage was funded, but setup remained blocked. | Align funding guidance across consoles; offer a FIL-only top-up. |
| Setup mixed session authorization, encryption signatures, and payment approval, even for public uploads. | Several wallet prompts obscured their different purposes. | Show one checklist explaining each permission and fee; let public uploads skip encryption setup. |
| Provider uploads returned HTTP 500 and error IDs; retrying failed again. | I had no actionable explanation or recovery route. | Identify the failing stage and provider; provide diagnostics, incident links, and guidance on retrying or switching providers. |
| Provider 1 held the archive without a commitment; **Check status** could not finish it. | Completing the second copy required an SDK repair. | Preserve resumable operation state; offer commit-only recovery after checking for prior registration, retaining confirmed copies. |
| Pay understated locked funds and overstated the withdrawable balance. | Available funds and runway appeared more generous than they were. | Use a consistent contract snapshot; show forecasts for both current and intended copy counts. |
| Two copies were confirmed while saved progress still said **Not verified**, with a missing transaction link. | The repaired publication still looked partly unfinished. | Prioritize current verified state, label historical checkpoints, and recover transaction links for external repairs. |

<br>

**Publishing still leaves operational responsibilities.**
We need to keep the **Filecoin Pay deposit funded**, monitor the registered copies and subsequent possession proofs, and periodically test retrieval.
My checks established registration and byte-identical retrieval; I had not yet verified a history of successful periodic proofs.
The local website build, CAR archive, content identifiers, dataset IDs, and payment records remain useful recovery material.

Future revisions need publication and verification, followed by updating whichever naming record points at the current root CID.
Signing-session permissions need renewal or revocation as appropriate; their expiry does not itself terminate existing storage or its billing.
Unneeded stored revisions and payment arrangements require explicit cleanup.

I still find the underlying publishing model attractive: pay providers to retain IPFS content while choosing naming and retrieval separately.
For me, the successful outcome demonstrated that model, while the path to it exposed how much work remains in making Drive approachable for ordinary publishers.

#### Swarm as an IPFS Backend

There is another possibility worth exploring: combine IPFS content addressing with the postage-funded storage from our [Swarm experiment](../publishing-ethereum-swarm-basics/).
Could we retain our existing IPFS publications on Swarm and continue accessing them by CID?
This section is an outlook; I have not implemented or tested these integrations.

**MetaProvide's Hive is the most relevant bridge candidate.**
[Hive](<https://github.com/MetaProvide/hive>) describes an IPFS-facing service in front of **Kubo**, **Bee**, and a **Hyperdrive local cache**.
It mirrors content into Swarm, records **CID-to-BZZ mappings**, and serves bridged HTTP reads from Swarm, with local-cache and IPFS fallback paths.
It also supports publishing indexed directory content as Swarm collection manifests.
This Hive is separate from the [Hive blockchain publishing platform](../publishing-hive-basics/) used elsewhere in this series.

```text
IPFS-facing HTTP clients
          |
         Hive
          |
    +-----+------+-----------+
    |            |           |
   Bee          Kubo      Hyperdrive
    |            |        local cache
  Swarm         IPFS      and mappings
```

The [roadmap at the revision reviewed here](<https://github.com/MetaProvide/hive/blob/dd460c6c0d6ff05452993a34b7ba472dc56a07c8/README.md#roadmap>) still lists more robust static-site directory publishing and production hardening as work in progress.
Running this stack ourselves would require maintaining its services, mappings, cache, and Swarm postage.
A hosted version could provide a publishing service; self-hosting would bring back infrastructure responsibilities.

For a later experiment, I would check both preservation of the original blocks and retrieval through unrelated IPFS clients and gateways.
Serving `/ipfs/<CID>` through Hive alone would not establish that public IPFS routing can discover a Swarm-only copy.
Recovery after losing local bridge mappings would also need testing.

**Related tools address narrower tasks.**
[Solar Punk's ipfs-to-swarm](<https://github.com/Solar-Punk-Ltd/ipfs-to-swarm>), listed in the [official Swarm developer resources](<https://docs.ethswarm.org/docs/develop/resources/>), migrates files and directories into a native Swarm publication with a new Swarm reference.
The [Swarm CID converter](<https://github.com/agazso/swarm-cid-converter>) represents Swarm references as CIDs; that encoding does not transform an existing IPFS website CID into its Swarm counterpart or provide network retrieval.

Hive would be the starting point for a later experiment with our two-file website, testing ongoing IPFS access backed by Swarm.

#### Our Homeserver as an IPFS Backend

Another future experiment would keep the website pinned on a **Kubo node on our home server**, behind the home router.
I would like to explore publication through outbound connections, without requiring inbound port forwarding or a public HTTPS gateway at home.
The motivation is **censorship-resistant publishing with independently replaceable intermediaries** on the publisher's and reader's sides.

The desired request path would be:

```text
Reader's browser: IPFS client
             |
             | WebTransport + libp2p/Bitswap
             v
C: public retrieval proxy
             |
             | fetches from A through B
             v
B: public circuit relay
             |
             | connection initiated outward by A
             v
A: home Kubo node + pinned website
```

**A holds and advertises the publication**, while **B relays connections** using a reservation and the connection A maintains outward.
**C accepts browser requests and obtains missing blocks on the reader's behalf**.
The browser verifies those blocks against their CIDs and reconstructs the files.
The aim is for C to discover A and its relay route through content and peer routing, without the publisher registering separately with every C.

Keeping B and C separate is deliberate.
If the publisher cannot reach B₁, A could use B₂ and update its advertised reachability.
If a reader cannot reach C₁, they could use C₂ without a new publication.
The website's root CID would remain unchanged.
The goal is to make any **compatible, willing relay or retrieval proxy** usable, with alternative discovery paths as well as alternative data paths.

**This requires more than ordinary Kubo peering.**
WebTransport supplies browser-compatible connectivity; it does not make a peer fetch missing blocks for another peer.
Ordinary [Bitswap serving](<https://docs.ipfs.tech/concepts/bitswap/>) answers from the node's available blocks, so C would need an explicit recursive retrieval service.
The [circuit-relay protocol](<https://github.com/libp2p/specs/blob/master/relay/circuit-v2.md>) also permits resource limits, and Kubo's handling of limited connections needs checking before assuming the entire content transfer can remain relayed through B.

**There is relevant prior work.**
In a [2018 discussion of proxy mode](<https://github.com/ipld/ipld/issues/57#issuecomment-443976141>), Stebalien described forwarding Bitswap wantlist requests as a desired capability, particularly for mobile clients.
Alan Shaw's [2019 proposal, "2 hop bitswap"](<https://github.com/ipfs/notes/issues/386>), explored fetching on behalf of selected peers and forwarding requests within a configurable hop budget.
That discussion is now in an archived repository.

Protocol Labs' [2020 "Jumping Bitswap" research](<https://research.protocol.ai/blog/2020/teaching-bitswap-nodes-to-jump/>) went further: its prototype forwarded requests, fetched blocks for other peers, and returned them along the reverse request path.
It demonstrated the recursive behaviour we want at C, while also exposing duplicate traffic and cancellation problems.
These proposals and experiments are useful starting points; they do not establish that our complete topology works with stock Kubo today.

I would test this with a unique website revision initially held only by A, verifying identical HTML and CSS from a fresh browser through C.
The checks would need to confirm the actual path through B and C, then test replacing each intermediary independently while preserving the CID.
The home node would still need to remain available, or another retained copy would have to take over.

This would explore censorship resistance through route diversity.
Publisher anonymity would need separate consideration: ordinary IPFS [provider metadata is public](<https://docs.ipfs.tech/concepts/privacy-and-encryption/>), so this arrangement would not automatically inherit Tor's anonymity properties.

##### Iroh, Pkarr, and Nym Mixnet

Could we also keep the home server's network address hidden from the public bridge?
The [Orivon browser discussed in our earlier article](../digital-civil-rights-nextcloud-i/#orivon:-a-web3-browser-with-integrated-nym-mixnet-routing) provides an interesting inspiration: it embeds a Nym mixnet client.
Its [architecture notes](<https://github.com/OrivonBrowser/orivon-mvp/blob/main/docs/decisions/ADR-0083-nym-is-the-built-in-tunnel-and-runs-in-a-utility-process-of-its-own.md>) describe operation without paid bandwidth credentials or a NymVPN account at the time reviewed.
That observation is specific to the integration and current network behaviour; it does not establish a permanent free-service guarantee.

Three existing building blocks could support a future experiment:

* [**Iroh**](<https://github.com/n0-computer/iroh>) authenticates endpoints by public key and supplies encrypted connections between them.
* [**Pkarr**](<https://github.com/pubky/pkarr>) publishes signed, updateable DNS records under a public-key identity through the Mainline DHT or HTTP relays. It could help discover a changing endpoint while retaining a stable identity; it does not itself hide network traffic.
* [**iroh-nym-transport**](<https://github.com/n0-computer/iroh-nym-transport>) already carries Iroh's QUIC packets through the Nym mixnet. This is an experimental implementation, with an [echo example](<https://github.com/n0-computer/iroh-nym-transport/blob/main/examples/echo.rs>) demonstrating bidirectional communication.

The echo example disables direct IP transports, ordinary Iroh relays, and default address lookup.
Both endpoints use Nym clients and exchange a ticket containing the Iroh endpoint identity and its Nym address.
An additional Iroh relay is therefore unnecessary for that connection; Nym's gateways and mix nodes carry it.

Our proposed IPFS integration could use the following request path:

```text
Reader's browser
       | WebTransport / IPFS
       v
C: public retrieval proxy
       | IPFS
       v
B: public IPFS bridge + Iroh/Nym adapter
       | Iroh connection through Nym
       v
A: home publisher agent -> local Kubo
```

Here B would advertise the publication under its public IPFS identity and obtain missing blocks from A through Nym.
**B would become an application bridge**, replacing its earlier role as an ordinary circuit relay.
C would still need the recursive retrieval behaviour discussed above.
Readers could use browser-compatible IPFS connections to C without running Nym themselves.

Pkarr could supply an application-specific record connecting a stable publishing identity to the current Iroh identity, Nym address, and available bridges.
The existing transport example exchanges tickets manually; this discovery integration would be additional work.
Publishing and resolving those records would also need a protected path, potentially using [Pkarr's HTTP relays](<https://github.com/pubky/pkarr/blob/main/design/relays.md>) through Nym.
The home agent would need to avoid exposing its address through ordinary IPFS announcements, direct connections, or fallback paths.

This remains an outline, not a tested publishing system.
The transport prototype reports approximately **1-3 seconds round-trip latency and 15-20 KiB/s in testnet measurements**, making small pages and bridge caching sensible starting points.
Those measurements are specific to the prototype, rather than general limits of Nym.
A later experiment would need to verify block retrieval, protected discovery, independent replacement of B and C, and the absence of direct connections revealing the home server's address.

##### Censorship-Resistant "reverse-Nextcloud" for Identity-Free Web Publishing

In my earlier [reverse-Nextcloud proposal](../censorship-resistant-reverse-nextcloud-for-identity-free-publishing/), I imagined a home appliance that publishes thoughts to the public web while keeping its operator's identity and network location private.
The appliance would connect outward through a privacy network, and independently operated gateways would give readers ordinary HTTPS access.
The aim was publishing without depending on a single hosting landlord, with replaceable gateways, publisher-controlled updates, and readable names.

**The IPFS approach could fulfil much of that vision for static publications using existing building blocks.**
Iroh over Nym could provide the protected connection from home to a public bridge.
Once that bridge or another provider pins the complete publication, IPFS can distribute it independently of the home server:

```text
Publish: home server -> Iroh/Nym -> public bridge -> pinned IPFS revision
Read:    browser -> gateway or IPFS client -> any reachable provider
```

The earlier proposal already allowed caching and mirrors.
Here, content addressing, verified block exchange, and provider discovery would supply much of that machinery.
Readers could retrieve retained copies while the home server is disconnected, and the slow mixnet path would not have to carry every reader's request.
Ordinary caches can be evicted; deliberate pinning would provide the retained copies this depends on.

IPNS could select successive revisions under a stable signing identity, with ENS or DNSLink supplying a readable name.
The [naming and gateway experiments above](#naming) demonstrate how much of the reader-facing infrastructure already exists, while also showing the remaining ArNS IPFS limitation.
Compatible gateways would retrieve ordinary IPFS content without needing to understand Iroh or Nym.

This would meet many of the original goals for blogs, articles, and downloads.
Live application features would still need a reachable backend, and hiding the home connection would not by itself establish identity-free publication: discovery, accounts, naming, and payments would also need to avoid revealing the publisher.
The protected bridge remains an integration to build and test, but the distribution and naming layers could largely reuse systems we have already explored.

### Privacy Through Intermediaries

Another route is to put a **privacy-focused intermediary between us and conventional domain registrars or hosting companies**.
We pay the intermediary in cryptocurrency, and it handles the upstream service relationship.
The aim is to keep our legal name out of that relationship while readers continue using ordinary DNS and HTTPS.
This introduces a commercial provider we need to trust; it does not require the service itself to be decentralized.
I have not tested any of the following services in this experiment.

#### Njalla: Domain Registration

[Njalla](<https://njal.la/>) describes itself as a customer of domain registration services, acting as a privacy shield for its own customers.
Its [FAQ](<https://njal.la/faq/>) lists signup through email or XMPP and payments including Bitcoin, Litecoin, Monero, and Ethereum.

The important distinction is **who appears as the registrant**.
Under its [terms](<https://njal.la/tos/>), domains are normally registered in Njalla's name, while our agreement with Njalla establishes our rights and the option to transfer the registration to ourselves or another party.
This goes beyond hiding contact details from public WHOIS: Njalla stands between us and the upstream registrar.
We consequently depend on Njalla for continued service and execution of a transfer.
The domain could point to our Flux-hosted website using ordinary DNS.

#### NoctHost: Cloud Hosting

[NoctHost](<https://nocthost.com/>) applies a similar intermediary model to **server hosting**.
Its [service description](<https://nocthost.com/docs/how-it-works>) explains that we fund a USD-denominated prepaid balance with cryptocurrency, choose a server through its dashboard or API, and pay for it by the hour.
Its [terms](<https://nocthost.com/terms>) describe both its own infrastructure and servers provisioned through providers such as Hetzner, Vultr, and DigitalOcean.
We use NoctHost's account and billing interface instead of opening a separate account with each upstream cloud provider.
That prepaid balance is managed by NoctHost; it is not the smart-contract-held deposit envisioned above.

NoctHost says signup normally requires an email address rather than a legal name or identity documents, while reserving exceptions where law or its providers require additional information.
**This does not mean that no identifying metadata is retained.**
Its [privacy policy](<https://nocthost.com/privacy>) lists cryptocurrency sending addresses and transactions, payment-related IP addresses and browser metadata, and server allocation records.
Crypto payment can reduce the personal details needed to obtain hosting, but its privacy also depends on the payment trail, account, and connections we use.

#### IncogNET: Domain Registration and Hosting

[IncogNET](<https://incognet.io/>) offers domain registration, VPS, web hosting, DNS, and email services, with signup using an email address rather than personal identity details.
Its [domain-registration FAQ](<https://incognet.io/domain-registration>) explicitly describes a proxy arrangement: it uses its company name, address, and contact details when placing an order with the upstream registrar.
The company holds the registration while we control its use; it can change the registrant details to ours if requested.
This is the same important distinction we saw with Njalla: privacy extends to the upstream registration relationship, beyond public WHOIS redaction.

Domain registration includes DNS hosting through IncogDNS.
IncogNET says it processes payments in currencies including Bitcoin, Monero, and Litecoin in-house, while offering other coins through an integrated third-party service.
Some domain orders involve manual review and activation.

#### Mynymbox: Domain Registration and Hosting

[Mynymbox](<https://mynymbox.io/>) combines VPS and web hosting with private domain registration, accepting an email alias for signup and supporting access through Tor or a VPN.
Its [domain-registration page](<https://mynymbox.io/domainregistration>) expressly identifies **Mynymbox Hosting LLC as the registrant of record**.
Our rights to control, use, renew, assign, and transfer the name come from our agreement with the company, subject to its terms and registry rules.
Some TLDs cannot be registered under this arrangement.

The client portal includes DNS records, nameserver settings, and DNSSEC management.
Mynymbox describes direct payments in Bitcoin (including Lightning) and Monero through its own gateway; other coins can use an integrated swap service.
It is therefore another candidate for obtaining a conventional domain without supplying our own registrant details upstream, while retaining dependence on the intermediary.

#### BitLaunch: Cloud Hosting

[BitLaunch](<https://bitlaunch.io/>) offers its own servers alongside infrastructure from **DigitalOcean, Vultr, and Linode**, managed through one interface and paid for by the hour with cryptocurrency.
We fund a service balance and deploy through its console, API, or command-line tooling.
That makes it comparable to NoctHost as a hosting intermediary, rather than a domain-registration service.

Its [privacy explanation](<https://help.bitlaunch.io/en/articles/4847100-privacy>) describes signup with an email address and password, including temporary mailboxes, and an in-house cryptocurrency payment system.
We can obtain the server through BitLaunch without opening our own account with each upstream cloud provider.
Its [terms](<https://help.bitlaunch.io/en/articles/4847094-terms-and-conditions>) also bind us to the upstream providers' policies and state that payments cannot be refunded or withdrawn.
The deposited balance remains a provider-managed balance, rather than a smart-contract-held fund.

These services cover both domain registration and compute, giving us different ways to put an intermediary between our publishing identity and conventional infrastructure providers.
The precise registration rights, retained account data, and payment arrangements matter more than the shared label of privacy-friendly hosting.

#### Directories

Several directories help discover and compare these services, much as conventional VPS directories help compare hosting offers.
Their scope is usually broader than the intermediary model: accepting crypto, avoiding routine identity checks, hiding public WHOIS details, and supplying the provider's own registration details are different features.
For our purpose, the central question is **who appears in the upstream relationship**, followed by what information the intermediary retains and how we can transfer or replace the service.

##### Monerica

[Monerica](<https://monerica.com/>) is a directory of services accepting Monero, with useful categories for [cloud resellers and aggregators](<https://monerica.com/web-hosting/resellers-and-aggregators>) and [domain registration and DNS](<https://monerica.com/web-hosting/domains>).
That makes its category structure particularly close to the two kinds of intermediary discussed here.
Profiles include descriptions, policy information, user reviews, and incident notes.
Its [verification policy](<https://monerica.com/how-we-verify>) explains that a Verified listing has demonstrated Monero acceptance in a real transaction; this does not establish every privacy claim about the service.
Sponsored placements are identified separately.

##### KYCnot.me

[KYCnot.me](<https://kycnot.me/>) covers hosting and domains alongside other cryptocurrency-funded services.
Its [documentation](<https://kycnot.me/docs>) explains listing verification, privacy and trust scores, and community reviews.
Individual service pages can include quoted contractual clauses, changes to policies, and operational warnings.
For example, its [SporeStack review](<https://kycnot.me/service/sporestack>) flags maintenance mode and restricted signup, illustrating why a service's privacy attributes and its suitability for a new deployment need separate consideration.

##### Bitcoin-VPS

[Bitcoin-VPS](<https://bitcoin-vps.com/>) maintains a substantial list of cryptocurrency-accepting hosting providers, including resellers and domain services.
Entries record company and server locations, payment processors, and notes about signup requirements, Tor policies, and other operational details.
Country codes and keywords make the page searchable, although it is a manually maintained list rather than a resource-and-price comparison engine.
It is useful for broad discovery; accepting Bitcoin alone does not establish the identity or registration arrangement we want.

##### NoKYCApps

[NoKYCApps](<https://nokycapps.com/>) provides separate [VPS](<https://nokycapps.com/vps/>) and [domain](<https://nokycapps.com/domains/>) comparisons, with filters for payment currencies, account requirements, and onion access.
Listings distinguish identity-check policies and show when their information was checked.
Its domain overview separates ordinary WHOIS privacy from the stronger registrant-of-record model.
The [published methodology and funding explanation](<https://nokycapps.com/about/>) describe how it researches listings and labels sponsorship and affiliate links.

##### nokyc.watch

[nokyc.watch](<https://nokyc.watch/c/hosting>) offers a smaller hosting catalogue with filters for identity-check policies, currencies, Tor access, and listing status.
Its [methodology](<https://nokyc.watch/about>) distinguishes routine document-free access from circumstances where a service may request verification.
Availability timestamps and community contributions can help identify candidates, but a website answering a check does not establish that a new server can be ordered successfully.
It is a supplementary discovery source, with the provider's current terms and actual ordering process still worth checking.
