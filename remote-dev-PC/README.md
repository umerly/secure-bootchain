# Remote Desktop Access to the Fedora PC

This guide explains how to connect to the Fedora PC's desktop from your own computer, from anywhere, using **Tailscale** (a private, encrypted network between devices) and **Remote Desktop (RDP)**.

If you want to connect to the PC, follow [Part 1: For users](#part-1-for-users). If you manage the Fedora PC, see [Part 2: For the administrator](#part-2-for-the-administrator).

---

## Connection details

| | |
|---|---|
| Machine name | `fedora` |
| Tailscale IP | `100.112.212.7` |
| Remote Desktop port | `3389` |
| Administrator | Umer Farooq, umr.farooq@proton.me |

> Do not share these details, or any credentials you receive, with anyone else. If someone else needs access, send them to the administrator.

---

## How it works

The Fedora PC is not exposed to the internet. It is part of a private Tailscale network (a "tailnet"). Once your device is allowed into that network, it gets an encrypted connection to the Fedora PC and can reach it at its Tailscale IP, as if you were on the same local network. Remote Desktop then runs through that encrypted connection.

Because of this, you need two kinds of permission, and both come from the administrator. **Network access** lets your Tailscale account reach the Fedora PC at all; without it, your device cannot see the PC even if you know the IP and password. **Login access** is the Remote Desktop credentials plus your own user account on the Fedora PC.

You cannot give yourself either one. If you don't have access yet, start at Step 1.

---

## Part 1: For users

### Step 1: Request access from the administrator

Contact the administrator (see [Connection details](#connection-details)) and send them the following:

| What to send | Why it's needed |
|---|---|
| The email address you will use to sign in to Tailscale | The invitation is sent to this address |
| How you sign in (Google, Microsoft, GitHub, Apple, etc.) | Tailscale has no passwords of its own. You sign in through one of these, and it must match the invited email |
| Your preferred username for the Fedora PC | The administrator creates an account for you |
| The device you will connect from (Windows, Mac, Linux, phone) | So they can help if something goes wrong |

The administrator will send you back a **Tailscale invitation** (an email or a link), the **Remote Desktop username and password**, and **your Fedora username and a temporary password**.

### Step 2: Install Tailscale

| Device | How to install |
|---|---|
| Windows | Download and run the installer from https://tailscale.com/download |
| macOS | Install from the Mac App Store, or download from https://tailscale.com/download |
| iPhone, iPad, Android | Install "Tailscale" from the App Store or Google Play |
| Linux | Run the commands below |

On Linux:

```bash
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up
```

### Step 3: Accept the invitation and sign in

Open the invitation from the administrator and sign in with **the same account the invitation was sent to**. Then sign in to the Tailscale app on your device with that same account.

What you see next depends on the type of invitation. If the administrator **shared the Fedora PC** with you, accepting adds the PC to your own Tailscale network, and it appears in your device list. If you were **invited to the administrator's tailnet**, you join their network; if the app asks which network to use, choose theirs.

Check that it worked. On Windows (PowerShell), Linux, or macOS (Terminal):

```bash
tailscale status
```

The Fedora PC should appear in the list and should not say `offline`. Then test the connection:

```bash
tailscale ping 100.112.212.7
```

You should see `pong` replies. If the PC shows a different `100.x.y.z` address in your Tailscale app, use that address everywhere this guide says `100.112.212.7`.

### Step 4: Install a Remote Desktop app

| Device | Remote Desktop app |
|---|---|
| Windows | Already built in: **Remote Desktop Connection** (`mstsc`) |
| macOS | **Windows App** (formerly Microsoft Remote Desktop) from the Mac App Store |
| iPhone, iPad, Android | **Windows App** or **Microsoft Remote Desktop** from your app store |
| Linux | **Remmina**, from your distribution's software center (make sure its RDP plugin is installed) |

### Step 5: Connect

Make sure Tailscale is switched on, then open your Remote Desktop app.

On Windows, press **Win + R**, type `mstsc`, and press Enter. In **Computer**, enter `100.112.212.7` and click **Connect**. In other apps, add a new PC with the same address.

You will be asked for credentials twice, and they are different:

| Prompt | What to enter |
|---|---|
| First, in the Remote Desktop app | The **Remote Desktop** username and password from the administrator |
| Second, on the Fedora login screen | **Your own** Fedora username and password |

The first time you connect, you will see a warning that the remote computer's identity can't be verified. This is expected for this setup. Check "Don't ask me again for connections to this computer" and click **Yes**.

After your first login, change your temporary password. Open a terminal on the Fedora PC and run:

```bash
passwd
```

### When you're finished

**Log out** from the menu in the top-right corner of the Fedora desktop, then close the Remote Desktop window.

**Never choose Power Off, Restart, or Suspend.** Nobody can turn the PC back on remotely, so it would stay off until someone is physically there.

---

## Troubleshooting

| Problem | Likely cause | What to do |
|---|---|---|
| The Fedora PC doesn't appear in `tailscale status` | The invitation wasn't accepted, or you signed in to Tailscale with a different account | Check which account the Tailscale app is signed in with. It must match the invited email. Ask the administrator to confirm your access |
| The Fedora PC appears but says `offline` | The PC is off, asleep, or has lost internet | Contact the administrator |
| `tailscale ping` works, but a normal `ping` says "General failure" (Windows) | Something on your Windows PC is blocking the Tailscale network adapter | Disconnect any other VPN. Check whether antivirus software (McAfee, Norton, etc.) has its own firewall blocking Tailscale. Exit and reopen Tailscale from the system tray, or restart Windows. See the check below |
| Ping works, but Remote Desktop can't connect | The Remote Desktop service on the PC is off, or your access doesn't include Remote Desktop | Run the port test below and send the result to the administrator |
| Credentials are rejected | The two sets of credentials were mixed up | The app prompt takes the Remote Desktop credentials. The Fedora login screen takes your own account |
| Black screen, or it disconnects right after login | You may already be logged in at the PC or in another session | Log out of any other session. If it keeps happening, contact the administrator |
| Connection is slow or laggy | Traffic is going through a Tailscale relay server instead of directly | Run `tailscale ping 100.112.212.7`. If it says `via DERP(...)`, the connection is relayed. Lower the display resolution or color depth in your Remote Desktop app, or try a different network |

**Windows network checks.** In PowerShell, this shows which network adapter Windows uses to reach the PC. `InterfaceAlias` should say **Tailscale**:

```powershell
Find-NetRoute -RemoteIPAddress 100.112.212.7 | Select-Object InterfaceAlias, NextHop
```

This tests whether the Remote Desktop port can be reached. `TcpTestSucceeded : True` means the connection path works:

```powershell
Test-NetConnection 100.112.212.7 -Port 3389
```

---

## Part 2: For the administrator

### One-time setup of the Fedora PC

These steps have already been done on this machine. They are kept here for reference, or for rebuilding the setup.

**1. Install Tailscale and connect it to the tailnet:**

```bash
sudo dnf config-manager addrepo --from-repofile=https://pkgs.tailscale.com/stable/fedora/tailscale.repo
sudo dnf install tailscale
sudo systemctl enable --now tailscaled
sudo tailscale up
```

On Fedora 40 and older, the first command is `sudo dnf config-manager --add-repo https://pkgs.tailscale.com/stable/fedora/tailscale.repo`.

**2. Turn on Remote Login.** Go to **Settings → System → Remote Desktop → Remote Login**, switch it on, and set the Remote Desktop username and password. Remote Login (rather than Desktop Sharing) lets users sign in with their own accounts when nobody is at the PC.

**3. Check the firewall.** The default Fedora Workstation zone already allows TCP ports 1025–65535, which covers 3389. If the firewall has been tightened, open the port:

```bash
sudo firewall-cmd --permanent --add-port=3389/tcp
sudo firewall-cmd --reload
```

**4. Stop the PC from sleeping.** Go to **Settings → Power** and turn off **Automatic Suspend**. To also stop anyone from suspending it remotely, disable sleep entirely:

```bash
sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
```

**5. Disable key expiry.** In the Tailscale admin console (https://login.tailscale.com/admin/machines), open the **⋯** menu next to the Fedora PC and choose **Disable key expiry**. Otherwise the PC drops off the tailnet when its login expires, roughly every six months.

**6. Verify everything is running:**

```bash
tailscale status
sudo ss -tlnp | grep -Ei 'remote|xrdp'
```

The second command should show a service listening on port 3389.

### Adding a new user

**1. Give them network access.** There are two ways to do this:

| | Share the machine | Invite to the tailnet |
|---|---|---|
| What the user can see | Only the Fedora PC | Every device your access rules allow |
| What the user needs | Their own free Tailscale account | A sign-in matching the invited email |
| Best for | Guests, occasional users, people outside your organization | Team members who need ongoing access to several machines |

**Sharing the machine** is the simplest and safest choice for most people. In the admin console, go to **Machines**, open the **⋯** menu next to the Fedora PC, choose **Share**, and either enter the user's email or copy the share link and send it to them.

**Inviting to the tailnet:** in the admin console, go to **Users → Invite users**, enter their email, and give them the **Member** role. Free plans limit how many users a tailnet can have, so check Tailscale's current pricing page if you plan to add several people.

**2. Create their Fedora account.** Replace `username` and the full name:

```bash
sudo useradd -m -c "Full Name" username
sudo passwd username
sudo passwd --expire username
```

The last command forces them to choose a new password at first login. Don't add remote users to the `wheel` group unless they genuinely need `sudo` (administrator) access.

**3. Send them their details:** the Tailscale invitation, the Remote Desktop credentials, their Fedora username and temporary password, and a copy of this README.

### Optional: limit users to Remote Desktop only

By default, everyone in your tailnet can reach every device on every port. To limit other users to Remote Desktop on the Fedora PC only, open **Access controls** in the admin console (https://login.tailscale.com/admin/acls) and replace the default policy with something like this:

```jsonc
{
  "hosts": {
    "fedora-rdp": "100.112.212.7"
  },
  "acls": [
    // The administrator can reach everything
    {"action": "accept", "src": ["admin@example.com"], "dst": ["*:*"]},

    // Everyone else can only reach Remote Desktop on the Fedora PC
    {"action": "accept", "src": ["autogroup:member", "autogroup:shared"], "dst": ["fedora-rdp:3389"]}
  ]
}
```

Replace `admin@example.com` with your own Tailscale login. If you also use Desktop Sharing, add its port (for example `fedora-rdp:3390`). Policy changes take effect immediately for every device, so review the rules carefully before saving, and check them against Tailscale's access control documentation at https://tailscale.com/kb.

### Removing a user

**1. Remove their network access.** If you shared the machine, go to **Machines**, open the **⋯** menu next to the Fedora PC, choose **Share**, and revoke that person's access. If they were invited to the tailnet, go to **Users**, open the **⋯** menu next to them, and remove them.

**2. Delete their Fedora account.** Back up anything you need from their home folder first, because this deletes it:

```bash
sudo userdel -r username
```

**3. Change the Remote Desktop password** in **Settings → System → Remote Desktop → Remote Login**, since all users share it. Send the new password to the remaining users.

### Security notes

Never forward port 3389 on the router. All remote access should go through Tailscale, which keeps the PC invisible to the internet. Use a long, unique Remote Desktop password, and give every person their own Fedora account rather than sharing one, so access can be removed individually. Keep the system up to date with `sudo dnf upgrade --refresh`, and review the users and shared machines in the Tailscale admin console from time to time to remove anyone who no longer needs access.