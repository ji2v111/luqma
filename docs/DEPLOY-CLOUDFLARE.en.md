[العربية](DEPLOY-CLOUDFLARE.md)

# Connecting Luqma to Claude with your own server

**Luqma works fully without this page.** Open the [web app](https://luqma-71e.pages.dev) and start logging; your data stays on your device.

This guide is for people who want Claude to read their day, log for them and read product photos. That takes a small server of your own on Cloudflare. There are no commands to type, and the free plan is enough for personal use.

**You need:** a [Cloudflare](https://dash.cloudflare.com/sign-up) account, a [GitHub](https://github.com/signup) account and a [Claude](https://claude.ai) account.

[1. Server](#1-create-your-server) · [2. Link](#2-get-the-connector-link-from-luqma) · [3. Claude](#3-add-the-link-in-claude) · [Product photos](#product-photos) · [Privacy](#what-the-server-keeps-and-for-how-long) · [Updating](#updating-your-copy) · [Troubleshooting](#if-something-does-not-work)

## 1. Create your server

[![Deploy to Cloudflare](https://deploy.workers.cloudflare.com/button)](https://deploy.workers.cloudflare.com/?url=https://github.com/ji2v111/luqma)

![Press the deploy button, connect GitHub and enter a code, then open the address](images/guide/en-cloudflare.png)

*Illustration. Your Cloudflare page may be arranged differently.*

1. Press the button above and sign in to Cloudflare.
2. Connect your GitHub account. A copy of the project is created there under your name.
3. Leave the names as they are, and enter a code of your own in `OWNER_CODE`: 12 characters or more, used nowhere else. Save it, because Cloudflare will not show it again.
4. Press **Deploy** and wait for it to finish. You get an address ending in `workers.dev`. That is your site. Open it.

The database is created for you.

### If the page did not ask for `OWNER_CODE`

The code locks the server to you: anyone with the address can open the app, but cannot link a device to your server. Without a code no device is accepted, yours included. Add it like this:

![Adding the code in the settings of luqma](images/guide/en-secret.png)

1. Open [Workers & Pages](https://dash.cloudflare.com/?to=/:account/workers-and-pages) → **luqma** → **Settings** → **Variables and Secrets** → **Add**.
2. Type **Secret**, name `OWNER_CODE`, value your code. Do not choose Text, which is wiped by every deployment.
3. Press **Deploy**. You change the code later in the same way.

## 2. Get the connector link from Luqma

Open **your own site** from step 1, not the public one.

![From the home screen to More, Settings and Advanced settings](images/guide/en-app-1.jpg)

1. Tap the person icon at the top.
2. Open **Settings**.
3. Scroll to the end and open **Advanced settings**.

![Creating the link, entering the code and copying](images/guide/en-app-2.jpg)

4. Tap **Create the connector link**.
5. Enter the code you put in `OWNER_CODE`, then **Link**.
6. When it says **Server linked**, tap **Copy connector link**.

**In the iPhone app** the steps are the same, but you enter your site's address first.

> The link is secret, like a password: anyone who has it can read and change your diary. Do not photograph or send it. To cancel it, tap **Unlink server**.

## 3. Add the link in Claude

![Adding a custom connector, pasting the link and choosing no sign-in](images/guide/en-claude.png)

*Illustration. Your Claude page may be arranged differently.*

1. Open the [connectors page](https://claude.ai/customize/connectors) → **Add** → **Add custom connector**.
2. Name it `Luqma`, paste the link into URL, then **Continue**.
3. Choose **No sign-in**, then **Add**.

Try it in a new chat: "What do I have left today?" or "Log two eggs for breakfast".

## Product photos

- If the barcode is clear and the product is known, it appears at once, without Claude.
- Otherwise the photo goes to your server and waits. **Claude does not start by itself**: tell it "Read the Luqma photos and log them", and the values and amount come back to your diary.

## What the server keeps, and for how long

| Data | Kept for |
|---|---|
| Photos | Deleted as soon as Claude returns the result, 24 hours at most |
| Food, water, exercise, weight and fasting | The last 7 days only |
| Everything from a device | Cleared after 7 days without use, or at once when you unlink the server |
| Progress photos, GLP-1 and AI keys | Never sent to the server |

The clean-up runs every hour, so deletion can be up to an hour late. Permanent storage is on your device only, so save a backup now and then.

## Updating your copy

The deploy button gives you a fixed copy that does not update by itself. To be able to update with one press, deploy this way instead:

1. On the [project page](https://github.com/ji2v111/luqma) press **Fork**.
2. In Cloudflare: [Workers & Pages](https://dash.cloudflare.com/?to=/:account/workers-and-pages) → **Create application** → **GitHub** → choose your fork.
3. **Build command:** `npm run build`, **Deploy command:** `npx wrangler deploy`. Deploy, then add `OWNER_CODE` as above.

When there is an update, open your fork on GitHub and press **Sync fork**. Your site then updates itself.

## If something does not work

- **"This server is private":** enter exactly the value in `OWNER_CODE`. If you forgot it, change it under **Variables and Secrets**.
- **A linked device asks for the code again:** it was away for more than a week, so the server cleared it. Enter the code again; the data on your device is untouched.
- **Claude does not see your latest entry:** open Luqma while online, then Advanced settings → **Sync now**.
- **The deployment failed:** open luqma in Cloudflare → **Deployments** and read the last lines of the log.

## For developers

- From the command line: `npm ci`, `npm run deploy`, then `npx wrangler secret put OWNER_CODE`.
- A site without a server on Cloudflare Pages: build command `npm run build`, output directory `web/dist`. It builds itself without server linking, and each person's data stays on their device.
