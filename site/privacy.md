# Privacy

Short version: Hades works on your computer. It sends your code to the model service you choose, and to GitHub if you connect it. Nothing goes to us.

## What the app sends

| When | To | What |
| --- | --- | --- |
| An agent works | The service of its model | The task, the agent's instructions, what it read in your project, what its commands answered, and the comments and failed checks you sent back. For some models also pictures of your app |
| You connect a service or look at its models | That service | Your key or sign-in for that service, and nothing about your project |
| You press Check model | That service | One short request that costs a few tokens |
| You sign in with ChatGPT | OpenAI | The sign-in, and a random name for this installation |
| You connect GitHub | GitHub | The sign-in. While Hades is open it then asks for news of your project's pull requests, every one to five minutes |
| You put a project or a task on GitHub | GitHub | The commits and the text you saw before you pressed |
| You look at a pull request | GitHub | A request for its content and for the pictures of the people in it |
| You copy a project from the internet | The address you gave | What Git sends to fetch it |
| Hades checks for preview updates every hour | This site | A request for the version list. Older versions and invited nightly builds may also send your invite link. |
| You open a page in the Browser tool | That page | What every browser sends |
| You allow a command to use the internet | Wherever the command goes | Whatever the command sends |

Requests to a model say that they come from Hades. What a service keeps, and whether it learns from it, is up to that service. Read its terms, above all for free models.

Hades has no counting, no advertising and no reports that send themselves.

**Settings → More → Test report** shows counts, times and tokens of your tasks, the names of the models you switched to, and how often Hades ended unexpectedly. It has no code, file names, project names, messages or keys. Hades never sends it: you copy it and send it yourself, if you want to. After a week Hades reminds you once that it is there.

## Accounts and GitHub

You can use Hades without an account. Hades' sign-in uses GitHub directly on your computer: we do not run an
account server and receive nothing from your sign-in. GitHub sees that you signed in to Hades. Teams and other
providers are not part of this version.

## What stays on your computer

Settings, the log of every task and the agents' copies of your projects are in Hades' folder. Keys and sign-ins are in your computer's own key storage. [Help](/help/) says where, and how to remove it all.

## This website

This site sets no cookies and counts nobody. It loads nothing from other companies.

This site is hosted by Vercel. Like every host, Vercel sees the internet address you come from, the page you ask for and what your browser says about itself. Its rules are in [Vercel's privacy notice](https://vercel.com/legal/privacy-policy).

## Your invite

You need no invite to use Hades. If we gave you an invite link, it holds a secret. We keep a list with that secret, the name we gave the invite and the date. We do not record who opens it or how often. Ask us, and we take the invite away and delete the line.

If you write to us, we have your email and use it only to answer.
