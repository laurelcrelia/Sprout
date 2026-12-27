# The online server

[Back to the README](../README.md)

The server runs on [Cloudflare](https://dash.cloudflare.com) at <https://sprout.sprout-quiz.workers.dev/v1/questions/latest> and writes questions by itself every day. When a change to the server is merged, GitHub tests it and puts it online. You can follow this under **Actions > Deploy server** on GitHub, where **Run workflow** tries again.

GitHub signs in to Cloudflare with a token that can only change this server and the account's databases. To create or replace it:

1. In Cloudflare, open [Account API tokens](https://dash.cloudflare.com/?to=/:account/settings/api-tokens), choose **Create token**, name it `GitHub deploy`, and choose **Start from scratch**.
2. Add a policy for **Specified Workers**, pick `sprout`, and give it **Editor**.
3. Add a second policy for **Entire Account** and set **D1** to **Edit**.
4. Choose **Review token**, then **Create token**, and copy it. Cloudflare shows it only once.
5. On GitHub, open [the repository's secrets](https://github.com/laurelcrelia/Sprout/settings/secrets/actions), and save it as `CLOUDFLARE_API_TOKEN`.

To put the server online from your Mac instead, run `npm run deploy` in the `server` folder. If Cloudflare asks you to sign in, run `npx wrangler login` first.

To replace the Claude API key, run `npx wrangler secret put ANTHROPIC_API_KEY` and paste the new key.
