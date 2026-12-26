[العربية](DEPLOY-CLOUDFLARE.md)

# Deploying Luqma on Cloudflare

One deployment gives you two things at the same address: the **web app** (installs on phones and computers and works offline) and the **Claude connector**. You type no commands.

## Deploying from the browser

1. Open the [Cloudflare dashboard](https://dash.cloudflare.com/?to=/:account/workers-and-pages) → **Create application** → **GitHub**.
2. Choose the `luqma` repository and keep the name `luqma`.
3. Check that **Build command** is `npm run build` and **Deploy command** is `npx wrangler deploy`, then **Save and Deploy**.
4. You get an address ending in `workers.dev`. Open it.

The database is created on the first deployment. After that, every push to `main` updates the site, and the app tells you a new version is ready.

Or deploy a separate copy to your own account:

[![Deploy to Cloudflare](https://deploy.workers.cloudflare.com/button)](https://deploy.workers.cloudflare.com/?url=https://github.com/ji2v111/luqma)

From the command line: `npm ci`, then `npm run deploy`.

## Lock the server to yourself

Anyone with the address can open the app, but the server accepts a new device only with your code:

1. In Cloudflare open `luqma` → **Settings** → **Variables and Secrets** → **Add**.
2. Type **Secret**, name `OWNER_CODE`, and a value of your own (12 characters or more, used nowhere else). Then **Deploy**.

Without this secret no new device is accepted. Devices already linked carry on, but need the code after more than a week away. Do not choose the Text type: every deployment erases it.

## A public copy without a server

To publish the app without showing people your server's address, deploy it as a second site on Cloudflare Pages:

- **Build command:** `npm run build`
- **Build output directory:** `web/dist`

That build leaves the server out by itself: every feature works offline, and the Claude section points to this page. Each person's data stays on their own device.

## Installing the web app

- **iPhone (Safari):** Share → Add to Home Screen.
- **Android (Chrome):** menu → Install app.
- **Computer (Chrome or Edge):** the install button in the address bar.

Open the app once while online and wait until **Working offline** says it is ready (tap the cloud on the home screen). The download is about 18 MB and happens once.

## Connecting Claude

1. In Luqma: More → Settings → **Advanced settings** → create the connector link → enter the server code → copy the link.
2. In Claude open the [connectors page](https://claude.ai/customize/connectors) → **Add** → **Add custom connector** → paste the link → **Continue** → choose **No sign-in** → **Add**.
3. Ask Claude something like "What do I have left today?" or "Read my Luqma photos and log them".

The iPhone app has the same steps, but you enter your site's address first.

The link is as secret as a password: anyone who has it can read and change your diary. To cancel it, disconnect the server in the same screen.

### Product photos

- If the barcode is clear and the product is saved, it appears at once, without Claude.
- Otherwise the photo goes to the server and waits. **Claude does not start by itself**: you open the chat and ask it to read the photos, and the values and amount come back to your diary.

## What the server keeps, and for how long

| Data | Kept |
|---|---|
| Photos | Deleted as soon as Claude returns the result, and after 24 hours at most |
| Food, water, exercise, weight and fasting | The last 7 days only |
| Everything of a device | Erased after 7 days without use, or at once when you disconnect the server |
| Progress photos, GLP-1 and AI keys | Never sent to the server |

Cleaning runs every hour, so deletion can be up to an hour late. Permanent storage is on your device only, so save a backup now and then.
