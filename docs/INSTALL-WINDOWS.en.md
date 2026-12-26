[العربية](INSTALL-WINDOWS.md)

# Installing Luqma

There are two ways. The first is easier and never expires

## 1. The web app

**[Open Luqma](https://luqma-71e.pages.dev)** and install it on your device. It needs no computer, no account and no renewal

![Open the site, tap Share, then Add to Home Screen](images/guide/en-install.png)

- **iPhone (Safari):** Share → **Add to Home Screen** → **Add**
- **Android (Chrome):** menu → **Install app**
- **Computer (Chrome or Edge):** the install button in the address bar

Open the app once while online and wait until it says "Ready" next to **Working offline** (tap the cloud on the home screen). The download is about 18 MB and happens once

How it differs from the iPhone app: steps come through [a ready-made shortcut you add once](STEPS-SHORTCUT.en.md), estimating a meal from a photo needs an AI provider or [the Claude connector](DEPLOY-CLOUDFLARE.en.md), and reminders go into your phone's calendar

## 2. The iPhone app from Windows, through AltStore

You need an iPhone on iOS 17 or later, a cable and an Apple account. A second Apple account, not your main one, is the better choice

1. Install iTunes from the Microsoft Store. iCloud is not needed
2. Download AltServer from [altstore.io](https://altstore.io), unzip it and run `Setup.exe`. Then search Windows for AltServer, open it with **Run as administrator**, and allow it on private networks if asked
3. Connect the iPhone and tap **Trust**. In iTunes, turn on Wi-Fi sync
4. From the AltServer icon next to the clock: **Install AltStore** → choose your iPhone
5. On the iPhone: Settings → General → VPN & Device Management → your account → **Trust**. Then Settings → Privacy & Security → **Developer Mode**
6. In AltStore: **Sources** → **+** → paste this link, then install Luqma:

```
https://github.com/ji2v111/luqma/releases/latest/download/apps.json
```

Updates appear inside AltStore

### How long it lasts

| Account | Runs for | Limit |
|---|---|---|
| Free Apple account | 7 days; AltStore renews it while AltServer runs on the same network | 3 apps, AltStore included |
| Apple Developer, $99 a year | A year | Without that limit |

When the time is up the app stops opening but your data is not deleted, and it works again after renewal. Do not delete the app

### If something goes wrong

- **The iPhone does not show up:** open iTunes, check that it sees the phone, and try another cable
- **Maximum number of apps:** delete an app installed the same way
- **Invalid Anisette Data (3021):** check the computer's date and time, and that AltServer is the latest version. There is an [open report](https://github.com/altstoreio/AltStore/issues/1906) about this error on Windows. The web app is not affected
- **Unable to verify app:** check the internet connection and repeat step 5
- **AltServer not found:** make sure the phone and computer are on the same network, or connect the cable
