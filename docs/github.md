# Registering Hades at GitHub

Hades connects to GitHub as a GitHub App. Whoever publishes Hades registers that app once. People who use Hades never do this; they sign in with GitHub or press **Connect GitHub**.

It takes a few minutes in the browser. Nothing in it is secret: Hades needs only two public values from it, the **Client ID** and the app's short name. **Do not make a client secret or a private key.** Hades uses neither, and GitHub shows them only to be kept safe.

## 1. Open the form

1. Sign in at github.com and click your picture at the top right.
2. Click **Your organizations**, then **Settings** beside Mashed-Potato-Studios. The app then belongs to the organization and not to one person.
3. In the left sidebar click **Developer settings**, then **GitHub Apps**.
4. Click **New GitHub App**.

## 2. Fill it in

| Field | What to choose |
|---|---|
| GitHub App name | `Hades by Mashed Potato Studios`. The name must be free on all of GitHub and at most 34 characters long. People see it when they connect |
| Description | `Leads a team of AI agents on your computer. Opens, updates and merges pull requests when you say so.` |
| Homepage URL | `https://github.com/Mashed-Potato-Studios`, until Hades has its own address |
| Callback URL | Leave empty |
| Expire user authorization tokens | **On.** Hades relies on it. If the form does not show it, it is always on |
| Request user authorization (OAuth) during installation | Off |
| Enable Device Flow | **On.** Without it nobody can connect |
| Setup URL | Leave empty |
| Webhook, Active | **Off** |

## 3. Permissions

Under **Repository permissions** set these eight and leave everything else at **No access**. Nothing under Organization permissions or Account permissions.

| Permission | Access | Why Hades needs it |
|---|---|---|
| Actions | Read-only | The log of a check that failed |
| Checks | Read-only | Which checks passed |
| Commit statuses | Read-only | Checks of older services |
| Contents | Read & write | Fetching the project, sending a branch, merging |
| Metadata | Read-only | GitHub sets this one itself |
| Pull requests | Read & write | Opening, answering and merging |
| Repository creation | Write | **Put on GitHub** |
| Workflows | Write | Sending a change to automation files, after a warning |

Do not choose **Administration**. It would also allow creating projects, but far more besides.

## 4. Who may use it

Under **Where can this GitHub App be installed?** choose **Any account**. With **Only on this account**, the people you invite could not connect their own projects. This shows the app's name and page to everybody. It does not show the source of Hades, and it gives nobody access to your projects.

Click **Create GitHub App**.

## 5. The two values

The page that opens is the app's own page.

- **Client ID**: near the top. It begins with `Iv`.
- **Short name**: the last part of the app's public address, `https://github.com/apps/SHORT-NAME`.

They go into `pkg/connect/github_sign_in.blood` as `GITHUB_CLIENT` and `GITHUB_APP`. If GitHub offers to generate a private key or a client secret, leave it.

## 6. Let it see your projects

Open `https://github.com/apps/SHORT-NAME/installations/new`, choose the account, then **Only select repositories** and the projects Hades may use. This can be changed at any time.

## Later changes

A new permission has to be accepted again by everybody who uses the app, so change them rarely. Ending the app under **Advanced** ends every connection at once.
