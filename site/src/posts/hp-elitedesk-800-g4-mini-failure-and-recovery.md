---
layout: "layouts/post-with-toc.njk"
title: "HP EliteDesk 800 G4 Mini: Endpoint Security Controller Problem and Recovery"
description: "Five red and two white flashes (code 5.2), failed resets and a successful motherboard replacement: my experience and an invitation to share yours."
creationdate: 2026-12-09
keywords: HP EliteDesk 800 G4 Mini, HP EliteDesk 800 G4 Desktop Mini, 35 W, HP Endpoint Security Controller Problem, five red two white flashes, blink code 5.2, motherboard replacement, L19395-001, L05127-001, CMOS reset, CR2032, home server, hardware failure, recovery, experience report
date: 2026-12-09
tags: ['post']
---

## Rationale

On November 20, 2026, my HP EliteDesk 800 G4 Desktop Mini (35 W), running the setup from my [Home Server Blueprint](../home-server-infrastructure/), developed a boot problem.
It first displayed an **HP Endpoint Security Controller Problem** warning, then stopped booting with **five red and two white flashes**.
A replacement motherboard eventually brought it back to life.

I found little clear information about this particular failure.
This short experience report records the symptoms, the unsuccessful attempts, and the repair that worked for me.
If you have encountered the same problem, please share your experience in the comments section below so we can build a useful reference together.

## How It Started

The server had been running 24/7 for about a year without any sign of trouble.
Normal operation was flawless, and automatic startup after power-on had worked as intended.

After a security update on November 20, 2026, it did not come back online following a reboot.
I unplugged it and moved it somewhere I could connect a monitor, mouse, keyboard, and Ethernet.
There I saw the **HP Endpoint Security Controller Problem** warning.

> **HP Endpoint Security Controller Problem**
>
> There is a problem with the HP Endpoint Security Controller on the unit.
> Please contact HP Inc. to have the unit serviced.

Selecting **OK** by pressing Enter allowed Debian to boot, and the server worked normally again.
The problem appeared only during startup.

However, in its usual location the server had only power and Ethernet connected and needed to boot unattended.
Having to acknowledge a warning was no workable solution.
That was where the odyssey began.

## Related User Reports

These reports helped guide the troubleshooting, although the models and symptoms did not all match mine exactly:

- [EliteDesk 800 G4 Mini: Endpoint Security Controller warning (HP Community)](https://h30434.www3.hp.com/t5/Business-Notebooks/Endpoint-Security-Controller-Problem/td-p/8924328): A 65 W model still worked normally after continuing past the warning. A BIOS update and fresh Windows installation did not remove it.
- [EliteDesk 800 G3: EC firmware failure (Reddit)](https://www.reddit.com/r/techsupport/comments/1bdudb4/hp_elitedesk_800_g3_ec_firmware/): Immediate five-red/two-white flashes and a blank screen persisted despite CMOS, RAM and power-supply checks. The owner later reported a successful motherboard replacement.
- [EliteDesk 800 G4 Mini: no POST after BIOS reset (Reddit)](https://www.reddit.com/r/MiniPCs/comments/1eyspm5/hp_elitedesk_800_g4_mini_no_postbeeps_after_bios/): Three 35 W Minis stopped booting after CMOS resets. The owner repaired all three using an external programmer to flash BIOS images rebuilt with help from the Badcaps community.
- [ProDesk 600 G2: five long and two short signals (VLab, Russian)](https://vlab.su/viewtopic.php?f=289&t=148468): The fault appeared immediately when power was connected. Replacing the CMOS battery, resetting the board and transplanting a known-working BIOS chip did not resolve it.

## Troubleshooting Sequence

Before these attempts, the server had already been powered off and unplugged for quite some time while I moved it to another location and connected the peripherals.
After reconnecting power there, I could still boot it by acknowledging the warning with **OK**.

While trying to restore unattended boot, I went through the following steps:

1. **Power reset:** Following [HP's desktop power-reset procedure](https://support.hp.com/us-en/document/ish_1997210-1528385-16), I unplugged the power and held the front power button for about 15 seconds to drain residual charge. After reconnecting power, the screen stayed blank and the power LED repeated **five red and two white flashes**. I could no longer reach the warning screen and continue with **OK**.
2. **First CMOS reset:** To restore the BIOS settings to their factory defaults, I followed [the model's service guide (printed page 91)](https://h10032.www1.hp.com/ctg/Manual/c06063157.pdf#page=99) and held the internal yellow CMOS button for five seconds with power disconnected. The machine still would not boot.
3. **Longer power-button hold:** As an additional troubleshooting attempt, I held the front power button for about a minute to see whether it would switch the machine off. The blink sequence continued and the fan stayed off.
4. **Repeated CMOS reset:** I repeated the five-second internal CMOS reset with power disconnected. The screen remained blank and the same flashes continued.
5. **Power-only test:** To check whether an external device was contributing to the fault, I disconnected all external cables except power, leaving the RAM and drives installed. The fault appeared immediately when power was connected, before I pressed the power button. The beeping stopped by itself after a while, but the flashes continued.
6. **New CMOS battery:** HP notes that [the clock battery is used only when AC power is disconnected](https://h10032.www1.hp.com/ctg/Manual/c06063157.pdf#page=35), so I tried ruling out an exhausted battery. I replaced the coin cell with a fresh **CR2032**, following [HP's battery-replacement video (14:02)](https://www.youtube.com/watch?v=x--nNAu_9_A&t=842s). The same fault remained.

HP's [explanation of the original warning](https://jp.ext.hp.com/v-ivr/workstation/power/faq/30/) identifies a controller-chip problem and calls for system-board replacement.
At that point, I stopped these troubleshooting attempts and began looking for another way to get the services running.

## Recovery Options

I had paid **CHF 409** for the refurbished machine in November 2025, sold as **"A / Wie neu"** (like new).
Getting only about a year of use before this failure, with the warranty already expired, was disappointing.

I considered four ways forward:

- **Replace the motherboard:** A matching [L19395-001 board from China](https://www.ebay.com/itm/167760203250) cost US$65 plus US$25 shipping. I could reuse the case, CPU, cooler, RAM and drives, but would need to wait for delivery and do the repair myself.
- **Buy another refurbished Mini:** A [G4 Mini offered for CHF 169](https://www.galaxus.ch/de/s1/product/recare-hp-elitedesk-800-g4-8-gb-256-gb-b-sehr-gut-pc-refurbished-78032963) came with 8 GB RAM and a 256 GB SSD. Transferring my existing 32 GB RAM and NVMe server drive could restore the installation quickly, while leaving the original machine available for repair.
- **Rent a temporary VM:** I would need a capable CPU, about 32 GB RAM, 1-2 TB of SSD storage, and nested virtualization for my existing Incus VM. Rental cost and the provider's access to my private data mattered: keeping mail, calendars, files and Git repositories under my control was a reason for self-hosting in the first place.
- **Use my spare Dell Wyse 5060:** I already owned this [thin client](../dell-wyse-fujitsu-futro/), so it offered a local fallback without waiting for another computer. Its initial 8 GB RAM was a constraint compared with the EliteDesk's 32 GB. Preparing and upgrading it could also give me a useful development and test machine afterward.

The motherboard and replacement-Mini prices are from November 2026, when I was weighing these options.

> **Buying the correct motherboard:** Look for the white label beside the RAM slots. Two useful search keys are the **SP#** (spare part number) and **AS#** (assembly number). The board I bought carries **SP# L19395-001** and **AS# L05127-001**. These are part identifiers, separate from the board's unique serial number.
>
> [Hand Me Down Tech shows the same two numbers at 2:25](https://www.youtube.com/watch?v=fqc1VX8-ruk&t=145s). He reports finding a cheaper offer using the second number, so search both.
>
> Match the **EliteDesk 800 G4 Desktop Mini, 35 W** variant; [the video explains the 35 W/65 W differences at 4:03](https://www.youtube.com/watch?v=fqc1VX8-ruk&t=243s).
> Compare photos of the seller's actual label, connectors and CPU socket with your board, checking for bent pins.
> If a part number or suffix differs, ask the seller to confirm compatibility.
> Also ask whether it cold-boots without a BIOS password or the HP controller warning.

## Quick Recovery: A Replacement Mini

I bought the refurbished G4 Mini described above and transferred the failed server's **32 GB RAM** and **2 TB WD Black SN770 NVMe SSD** into it.
The existing Debian installation and encrypted service data came with the SSD.
After booting the replacement and unlocking the encrypted volume, I could continue using the existing setup.

By November 23, checks confirmed that the mail services, Nextcloud and Gitea were running again, along with Chatmail and Pi-hole in Incus.
The NVMe health checks and Btrfs device error counters showed no errors.
The transferred RAM and SSD remain in this machine, which now runs my home-server services.

> **Lower power consumption:** My Shelly smart plug showed a pleasant surprise: the old device drew **10 W and above**, while the replacement draws **5 W and above**.
> I still do not know why the replacement uses less power.

<!-- -->

> **Possible explanations:** Different BIOS or firmware settings could affect idle consumption; HP documents [CPU idle and PCI Express power-saving options](https://h10032.www1.hp.com/ctg/Manual/c06063157.pdf#page=63) for this model.
> Differences in the CPU, peripherals or background activity could also contribute.
>
> The two adapters are different models: **TPN-CA16** (HP spare **L40094-001**) and **TPC-DA54** (HP spare **741346-001**).
> Both labels specify **65 W, 19.5 V, 3.33 A** and **efficiency Level VI**.
> That [efficiency classification](https://www.belfuse.com/resource-library/tech-paper/efficiency-standards-for-external-power-supplies) does not guarantee identical losses at light loads.
> Their different AC input current ratings, **1.7 A** and **1.2 A**, do not describe their actual consumption while running the server.
>
> Comparing the same Mini with each compatible adapter, using the same Shelly plug and similar workloads after startup activity settles, would help isolate the adapter's contribution.
> I have not done that comparison yet, so the cause of the lower consumption remains unknown.

## Repairing the Original Mini

Once the motherboard from China arrived, I replaced the original board following [Hand Me Down Tech's motherboard-replacement video](https://www.youtube.com/watch?v=fqc1VX8-ruk).
The replacement was successful.
Reconnecting the small antenna connectors on the Wi-Fi/Bluetooth module was unfamiliar to me, so I also followed [HP's service video at 5:16](https://www.youtube.com/watch?v=x--nNAu_9_A&t=316s).
After that, everything worked correctly.

The original RAM and SSD are staying in the replacement server.
I have ordered RAM and a new **2 TB NVMe SSD** for the repaired Mini and am still waiting for them to arrive.
Once equipped, I plan to use it as a separate test machine for developing my [recursive Incus infrastructure](../incus-agent-jail-recursive-ii-1-concepts/).

## Conclusion

While troubleshooting, I found very few firsthand reports of this failure.
I wrote this post as a "condensation core": a place for other people with similar problems to collect their experiences.

If this happened to you, please share your model and motherboard part numbers, warning or blink code, attempted fixes, and eventual outcome in the comments below.
Unsuccessful attempts are useful too, especially when followed by an update explaining what finally worked.

