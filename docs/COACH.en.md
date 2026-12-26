[العربية](COACH.md)

# Ask the coach

The coach is a chat inside Luqma that knows your day and your recipes. Write to it the way you talk. It answers, logs for you, or writes a full recipe that you check and add

It lives in the **Coach** tab, and on the **Ask the coach** card on Today

![Example chats with the coach](images/en-chat.jpg)

> The images are examples with sample data. What the AI answers depends on the provider and the model you choose

## What to say

| You write | What happens | Needs a key? |
|---|---|---|
| I ate two eggs and bread | It prepares the amounts, you check them and they go into your diary | No |
| How many calories in kabsa? | An instant answer from the food database on your phone | No |
| I drank 500 ml of water | Logs the water | No |
| My weight today is 82.5 | Logs the weight | No |
| How much do I have left today? | Works it out from your goal and your diary | No |
| What should I eat for dinner? | Picks from Luqma's recipes what suits the rest of your day, and says why | Without one you get the recipes, not the reasons |
| Why is my weight stuck? | Reads your week and explains | Without one you get general advice |
| Write me a light bechamel pasta recipe | A full recipe with amounts, times and steps | Yes |

What needs no key works offline and spends no tokens. Under every answer you see where it came from: **From your phone, no tokens**, or the provider's name and how many tokens it took

## A recipe it writes for you

1. Ask in your own words: the dish, the ingredients you have, or the calories you want
2. Tap **Check the recipe**. You go through the amounts and then the steps before the add button appears, and the app shows which values come from Luqma's database and which are estimates
3. Something to change? Tap **Ask for a change** and say what: make it lighter, no dairy, or enough for 6 people
4. Add it, and find it in the plan on the **From the coach** shelf

A recipe you add reaches other people on the **From people** shelf: its name, amounts and steps only. You can turn sharing off in Settings. [Details](../README.md#privacy)

## Adding a key

1. Open **More** → **AI**
2. Choose a provider, and use the link on that page to make a key on its site
3. Paste the key and choose a model

The key stays on your device and is sent only to its provider. A monthly subscription to a provider's app is one thing and a key is another, with its own billing. Some providers offer free use up to a daily limit

No key? You can connect Luqma to the Claude app itself with the [Claude connector](DEPLOY-CLOUDFLARE.en.md)

## How it saves you tokens

- **Food only:** a question that has nothing to do with food or health is answered by your phone and never sent to the provider
- **It looks in Luqma first:** it finds the recipes, foods and notes that match your question on your phone and sends them with it, so the answer comes from them and you get their cards to add in one tap
- **It sends only what your question needs,** not your whole diary

The coach is for food and habits, and does not replace a doctor or a dietitian
