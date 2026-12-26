[العربية](DEPLOY-CLOUDFLARE.md)

# Connecting Luqma to Claude with your own server

**Luqma works fully without this page.** Open the [web app](https://luqma-71e.pages.dev) and start logging; your data stays on your device

This guide is for people who want Claude to read their day, log for them and read product photos. That takes a small server of your own on Cloudflare. There are no commands to type, and the free plan is enough for personal use

**You need:** a [Cloudflare](https://dash.cloudflare.com/sign-up) account, a [GitHub](https://github.com/signup) account and a [Claude](https://claude.ai) account

[1. Server](#1-create-your-server) · [Secret code](#your-secret-code-owner_code) · [2. Link](#2-link-your-server-from-luqma) · [3. Claude](#3-add-the-link-in-claude) · [Product photos](#product-photos) · [Privacy](#what-the-server-keeps-and-for-how-long) · [Updating](#updating-your-copy) · [Troubleshooting](#if-something-does-not-work)

## 1. Create your server

[![Deploy to Cloudflare](https://deploy.workers.cloudflare.com/button)](https://deploy.workers.cloudflare.com/?url=https://github.com/ji2v111/luqma)

![Press the deploy button, connect GitHub and enter a code, then copy the address](images/guide/en-cloudflare.png)

*Illustration. Your Cloudflare page may be arranged differently*

1. Press the button above and sign in to Cloudflare
2. Connect your GitHub account. A copy of the project is created there under your name
3. Leave the names as they are. In `OWNER_CODE` enter **a secret code you make up**, like a password, and save it for yourself. [What is this code?](#your-secret-code-owner_code)
4. Press **Deploy** and wait for it to finish. If there was no `OWNER_CODE` field, carry on and add it afterwards. You get an address like `luqma.your-name.workers.dev`. **Copy it: this is your server's address**, and step 2 needs it

The database is created for you

## Your secret code (`OWNER_CODE`)

**`OWNER_CODE` is a secret code you make up, like a password for your server.** It must be saved in Cloudflare so that your server can link with the Luqma app. You enter the same code in two places:

| Where | When | Why |
|---|---|---|
| In **Cloudflare**, under the name `OWNER_CODE` | Once | So the server knows your code |
| In **Luqma**, under your server's address | Once per device | The server compares it with its own, and links your device if they match |

- **Without it no device can link, yours included.** Knowing your server's address is not enough to get into it
- **How to choose it:** 12 characters or more, used nowhere else. Any language and spaces are fine
- **Save it** in your password manager, because Cloudflare does not show it again. Do not send it to anyone

**Did you enter it on the deploy page?** You are done, go to [step 2](#2-link-your-server-from-luqma)

### The deploy page did not ask for it, or you want to change it

Add it yourself in Cloudflare:

![Opening the settings of luqma, adding the secret code, then saving](images/guide/en-secret.png)

1. Open [Workers & Pages](https://dash.cloudflare.com/?to=/:account/workers-and-pages) and press **luqma**
2. Open **Settings**, go down to **Variables and Secrets**, and press **Add**
3. Fill in the three fields:

   | Field | What to enter |
   |---|---|
   | **Type** | Choose **Secret**. Do not choose Text, which stays visible and is wiped by every deployment |
   | **Variable name** | Exactly `OWNER_CODE`, in capitals and with no spaces |
   | **Value** | The secret code you made up |

4. Press **Deploy** to save it

To change the code later, edit it in the same place. Linked devices stay linked, and any device you link afterwards needs the new code

## 2. Link your server from Luqma

Open Luqma wherever you normally log: the [web app](https://luqma-71e.pages.dev) or the iPhone app. **Your data stays where it is**, and you do not need to open Luqma from the server's address

![From the home screen to More, Settings and Advanced settings](images/guide/en-app-1.jpg)

1. Tap the person icon at the top
2. Open **Settings**
3. Scroll to the end and open **Advanced settings**

![Pasting the address and entering the secret code, linking, then copying the connector link](images/guide/en-app-2.jpg)

4. Paste **your server's address**, copied from Cloudflare, and under it enter **your secret code**, the one you saved as `OWNER_CODE`
5. Tap **Link the server**
6. When it says **Server linked**, tap **Copy connector link**

> The connector link is secret, like a password: anyone who has it can read and change your diary. Do not photograph or send it. To cancel it, tap **Unlink server**

**A second device?** Paste the whole connector link into the address field and leave the secret code empty. Both devices show the same diary, and the last 7 days are carried over

## 3. Add the link in Claude

![Adding a custom connector, pasting the link and choosing no sign-in](images/guide/en-claude.png)

*Illustration. Your Claude page may be arranged differently*

1. Open the [connectors page](https://claude.ai/customize/connectors) → **Add** → **Add custom connector**
2. Name it `Luqma`, paste the link into URL, then **Continue**
3. Choose **No sign-in**, then **Add**

Try it in a new chat: "What do I have left today?" or "Log two eggs for breakfast"

## Product photos

- If the barcode is clear and the product is known, it appears at once, without Claude
- Otherwise the photo goes to your server and waits. **Claude does not start by itself**: tell it "Read the Luqma photos and log them", and the values and amount come back to your diary

## What the server keeps, and for how long

| Data | Kept for |
|---|---|
| Photos | Deleted as soon as Claude returns the result, 24 hours at most |
| Food, water, exercise, weight and fasting | The last 7 days only |
| Everything from a device | Cleared after 7 days without use, or at once when you unlink the server |
| Progress photos, GLP-1 and AI keys | Never sent to the server |

The clean-up runs every hour, so deletion can be up to an hour late. Permanent storage is on your device only, so save a backup now and then

## Updating your copy

The deploy button gives you a fixed copy that does not update by itself. To be able to update with one press, deploy this way instead:

1. On the [project page](https://github.com/ji2v111/luqma) press **Fork**
2. In Cloudflare: [Workers & Pages](https://dash.cloudflare.com/?to=/:account/workers-and-pages) → **Create application** → **GitHub** → choose your fork
3. **Build command:** `npm run build`, **Deploy command:** `npx wrangler deploy`. Deploy, then [add your secret code](#the-deploy-page-did-not-ask-for-it-or-you-want-to-change-it)

When there is an update, open your fork on GitHub and press **Sync fork**. Your server then updates itself

## If something does not work

- **"This server is private":** enter your secret code
- **"The server did not answer":** check that the whole address was copied. A server deployed before 26 December 2026 does not accept links from the web app, so [update it first](#updating-your-copy)
- **"There is no Luqma server at this link":** you pasted the public site's address. You need your own, ending in `workers.dev`
- **"The secret code is wrong":** it differs from the one in Cloudflare, or none was added. If you forgot it, [set a new one](#the-deploy-page-did-not-ask-for-it-or-you-want-to-change-it), and check that the name is `OWNER_CODE` and the type is Secret
- **A linked device asks for the secret code again:** it was away for more than a week, so the server cleared it. Enter the code again; the data on your device is untouched
- **Claude does not see your latest entry:** open Luqma while online, then Advanced settings → **Sync now**
- **The deployment failed:** open luqma in Cloudflare → **Deployments** and read the last lines of the log

## For developers

- From the command line: `npm ci`, `npm run deploy`, then `npx wrangler secret put OWNER_CODE`
- A site without a server on Cloudflare Pages: build command `npm run build`, output directory `web/dist`. It builds itself without server linking, and each person's data stays on their device
- The shared recipe book runs on the public Pages site; its code is in `server/src/shared.js`. For your own copy, create a D1 database and bind it to the Pages project as `RECIPES`; the tables are made on the first request. You can also bind Workers AI as `AI` to settle close matches; without it, a recipe very close to an existing one is not added. Then change the address in `web/src/shared.js` and `App/Sources/Shared.swift`
- To hide a recipe from the book, open the D1 database → **Console** and run `update recipe set hidden=1 where id='…'`; it leaves people's devices at their next daily update
