[العربية](STEPS-SHORTCUT.md)

# Your steps, from Health to Luqma

A browser cannot read the Health app. The answer is a shortcut in Apple's **Shortcuts** app: it copies today's step count, and Luqma pastes it.

- **Setup:** once. Add a [ready-made shortcut](#the-quick-way-a-ready-made-shortcut) with one tap, or build it yourself.
- **After that:** tap the shortcut, open Luqma, **Update**, then **Paste**.
- **No server and no account.** The number only moves inside your phone.

The same guide is inside Luqma: Today → the **Steps** card → **How to make the shortcut**.

**Using the iPhone app, not the web app?** The iPhone's own steps are read automatically. You need a shortcut [only for a watch](#the-iphone-app-with-a-watch).

[Ready-made shortcut](#the-quick-way-a-ready-made-shortcut) · [Build it yourself](#build-it-yourself) · [Every day](#whenever-you-want-to-update-your-steps) · [When to update](#when-to-update) · [Troubleshooting](#if-it-does-not-work) · [No taps](#with-no-taps-at-all-advanced)

> The pictures are from an iPhone set to English. In another language the same buttons are in the same places under their translated names, so search for the word in your language.

## The quick way: a ready-made shortcut

### **[Add the Steps To Luqma shortcut](https://www.icloud.com/shortcuts/7f3ea9f2cfdc467f8d9fd8dd4b5e30ca)**

1. Open the link on your iPhone. Tap **Get Shortcut** if it appears, then **Add Shortcut**.
2. In the Shortcuts app tap its card once. It asks for access to Health, so tap **Allow**. A check mark means your steps were copied.

   <img src="../App/Resources/Guide/guide-card.webp" width="280" alt="The card of the shortcut">

3. [Add it to your Home Screen](#9-open-its-menu) with steps 9 to 11 below, then see [how to update your steps](#whenever-you-want-to-update-your-steps).

**What does it do?** It reads today's steps from Health, adds them up and copies the number. It sends nothing anywhere, and you can look at its actions before adding it. If you wear a watch, give it the source filter as in [step 3](#3-choose-todays-steps).

## Build it yourself

The same shortcut, made by you in 11 short steps.

### 1. Create a new shortcut

Open the **Shortcuts** app and tap **+** at the top.

<img src="../App/Resources/Guide/guide-new.webp" width="360" alt="The plus sign on the shortcuts page">

### 2. Add the Health search

Tap **Search Actions** at the bottom, type `Health`, then choose **Find Health Samples**.

<img src="../App/Resources/Guide/guide-find.webp" width="360" alt="Typing Health and choosing Find Health Samples">

### 3. Choose today's steps

- Set **Type** to **Steps**.
- On the **Start Date** line tap **is in the last** and change it to **is today**.
- Add no other filter, and no Value filter.

<img src="../App/Resources/Guide/guide-today.webp" width="360" alt="Type is Steps and Start Date is today">

**Do you wear a watch?** The iPhone and the watch count the same walk, so it may be added twice. Tap **Add Filter**, choose **Source**, then your watch instead of the iPhone in the picture:

<img src="../App/Resources/Guide/guide-source.webp" width="360" alt="The source filter">

### 4. Add the total

Go back to the search field at the bottom, type `Statistics`, then choose **Calculate Statistics**.

<img src="../App/Resources/Guide/guide-stats.webp" width="360" alt="Typing Statistics and choosing Calculate Statistics">

### 5. Make it add up the steps

Tap the blue word **Average** and choose **Sum**. The sentence should read: Calculate the **Sum** of Health Samples.

<img src="../App/Resources/Guide/guide-sum.webp" width="360" alt="Choosing Sum from the menu">

### 6. Add the copy

Type `Clipboard` in the search field and choose **Copy to Clipboard**. Take care, not Get Clipboard.

<img src="../App/Resources/Guide/guide-clip.webp" width="360" alt="Typing Clipboard and choosing Copy to Clipboard">

### 7. Try it once

Tap the play button ▶ at the bottom. The first time it asks for access to Health, so tap **Allow**. You should see today's step count.

<img src="../App/Resources/Guide/guide-run.webp" width="360" alt="The play button and the step count">

### 8. Name it

Tap the name at the top, then **Rename**, and type `Steps To Luqma`. Go back with the arrow. It saves by itself.

<img src="../App/Resources/Guide/guide-name.webp" width="360" alt="The name at the top of the shortcut">

### 9. Open its menu

On the shortcuts page, press and hold your shortcut, then choose **Share**.

<img src="../App/Resources/Guide/guide-share.webp" width="280" alt="The menu of the shortcut and Share">

### 10. Add it to the Home Screen

Scroll to the end of the menu, tap **Add to Home Screen**, then **Add**.

<img src="../App/Resources/Guide/guide-home.webp" width="360" alt="Add to Home Screen">

### 11. Put it next to Luqma

Drag its icon next to Luqma's so it is easy to find. The setup is done, and you never repeat it.

<img src="../App/Resources/Guide/guide-icons.webp" width="360" alt="The Luqma icon with the shortcut beside it">

Luqma is not on your Home Screen yet? [Here is how](INSTALL-WINDOWS.en.md).

## Whenever you want to update your steps

1. **Tap the shortcut** on the Home Screen. It copies your step count up to this moment.
2. **Open Luqma and tap Update** on the **Steps** card on Today. The button appears there once you tap **Done** at the end of the guide in the app, or after your first update from the Steps page.
3. **Tap Paste** in the small bubble that appears, then the number updates.

<img src="../App/Resources/Guide/guide-paste-en.webp" width="360" alt="Update, then Paste">

The Paste bubble is a permission from the iPhone itself. It appears every time, and Luqma cannot remove it.

## When to update?

- **The number does not change by itself.** Each update takes your steps up to the moment you copied them. Walked since? Copy and update again.
- **Repeat it as often as you like.** An update replaces today's number and does not add to it. Update at noon with 3,000 and at night with 6,240, and your day shows 6,240.
- **Before bed is the best time.** The shortcut reads today's steps only, and starts from zero after midnight.
- **Copy, then update straight away.** Copying anything else in between replaces the number.
- **Missed a day?** Open that day on Today and type the number yourself on the Steps card. You will find it in the Health app.

## If it does not work

| Problem | Fix |
|---|---|
| The number is zero, or nothing appears | iPhone Settings → Privacy & Security → Health → Shortcuts, and turn on Steps |
| The number is far too high | The Start Date line must say **is today**, not is in the last 7 days |
| The number is about double and you wear a watch | Add the Source filter and choose the watch, as in step 3 |
| The number is very small | Step 5: it must be **Sum**, not Average |
| Luqma says it found no step count | Run the shortcut first, then come straight back and tap Update. Check that you chose Copy to Clipboard |
| The Paste bubble went away | Tap Update again |
| The browser did not allow pasting | Type the number yourself on the Steps page |

## The iPhone app with a watch

The iPhone's own steps are read automatically. To bring in the watch's steps:

1. Do steps 1 to 5 above, and add the **Source** filter with your watch.
2. Type `Luqma` in the search field, choose the action that logs steps (**تسجيل الخطوات**), and put the **Sum** result in it.
3. Name the shortcut as in step 8.
4. In the **Automation** tab tap **+**, then **App**, then **Choose** and pick **Luqma**. Keep **Is Opened** and **Run Immediately** selected, tap **Next**, and choose your shortcut.

From then on the watch's steps update whenever you open Luqma. The same guide, with pictures, is in the app.

## With no taps at all (advanced)

For the web app: if you have linked [your own server on Cloudflare](DEPLOY-CLOUDFLARE.en.md), a second shortcut can send it the steps by itself. The **Update** button keeps working alongside it, so use whichever suits you. Only today's total is sent, and it stays on your server for 7 days at most.

1. Do steps 1 to 5 above.
2. Type `Contents of URL` in the search field and choose **Get Contents of URL**. In Luqma: the Steps card → How to make the shortcut → **Set up automatic sending**, and in step 6 **Copy your link**. Paste it in place of URL, then add the **Sum** result right after it, with no space.
3. Name it as in step 8, with a different name from the copying shortcut.
4. Open the **Automation** tab and tap **+**:

   <img src="../App/Resources/Guide/guide-auto.webp" width="360" alt="The plus sign on the automation page">

5. Scroll down and choose **App**:

   <img src="../App/Resources/Guide/guide-autoapp.webp" width="360" alt="Choosing App">

6. Tap **Choose** and pick an app you open every day, such as WhatsApp, because a web app does not appear in this list. Keep **Is Opened** and **Run Immediately** selected, tap **Next**, and choose your shortcut:

   <img src="../App/Resources/Guide/guide-autowhen.webp" width="360" alt="Choosing the app and running at once">

From then on your steps are sent each time you open that app, and Luqma shows them the next time you open it while online.

> The steps link is secret, like a password. Do not send or photograph it.
