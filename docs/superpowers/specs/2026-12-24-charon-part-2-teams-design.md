# Charon part 2: teams, invites and devices

This fills in part 2 of `2026-12-24-charon-login-design.md`, which was approved. Its rules, above all section 7,
still hold. Where this document is more exact, it wins.

## 1. What people can do after it

- Make a team, rename it, and switch between the teams they are in.
- Invite someone with a link that works once. The other person sees who invites them to what before they agree.
- See who is in the team and in which role. Change roles, remove people, hand the team over, leave, delete it.
- See every device they are signed in on, and sign out any of them.

**Not possible yet:** a real teammate on another Mac. The accounts server still runs on one Mac only, and part 3
puts it on the internet. Until then teams are tried with the made-up people.

Moved to part 3, because nothing in part 2 would use them: `Mailer` (comes with email links) and `Listener`.

## 2. Roles

A team has exactly one owner at every moment.

| Act | Owner | Admin | Member |
|---|---|---|---|
| See the team and its members | Yes | Yes | Yes |
| Rename the team | Yes | Yes | No |
| Invite a member, or take back such an invite | Yes | Yes | No |
| Invite an admin, or take back such an invite | Yes | No | No |
| Remove a member | Yes | Yes | No |
| Remove an admin | Yes | No | No |
| Make a member an admin, or an admin a member | Yes | No | No |
| Hand the team over (the old owner becomes an admin) | Yes | No | No |
| Leave | No, hand over or delete first | Yes | Yes |
| Delete the team | Yes | No | No |

Nobody can remove the owner, change their own role, or remove themselves other than by leaving. The rules are one
plain function, `charon.core.may`, and the server asks it for every call.

## 3. Invites

- An invite is 32 random bytes. The server keeps only the fingerprint, as it does for sessions.
- The link is `{server}/v1/join#{secret}`. It works once and for 7 days. A browser never sends what stands after
  the `#`, so the secret stays out of requests, logs and any program that holds the port.
- Opening the link in a browser changes nothing and tells nothing about the team. The page says to copy the link
  and choose **Join a team** in the app.
- The app sends the secret in the body of a request, never in an address. First it asks who invites to what, then
  the person agrees.
- An invite works only while the person who made it could still make it. If they have left, were removed or have
  lost the role, it is dead.
- Someone who is in the team already uses nothing up and just goes there.
- A dead, used, old or made-up invite gives the same answer: a stranger must not learn which.

## 4. Devices

- A device is a session. It has the name the app gave it, and when it was first and last used.
- The list never holds a token or the stored fingerprint. A device's ID is a fingerprint of that fingerprint.
- Signing out another device also ends what that person had begun with a provider, as signing out does today.
- A person sees and ends only their own devices.

## 5. Who learns what

- Members of a team see each other's name, email and picture. Nobody else does.
- Open invites are shown only to people who may take them back.
- A team that does not exist and a team one is not in give the same answer (404). A member without the role gets 403.
- An invitation shows the team's name, the inviter's name and the role. Nothing more.
- The event list says who did what in which team, without names or links.

## 6. Limits

| What | Limit |
|---|---|
| Team name | One line, 1 to 60 bytes after cleaning |
| Teams one person owns | 20 |
| Members of a team | 200 |
| Open invites of a team | 50 |

## 7. The screens

All of them are drawn over the app, close with Escape, and work from the keyboard.

- **Account menu:** two new lines, the current team with **Switch or manage**, and **Devices**. An app that wants
  no teams leaves the first out.
- **Devices:** each device with its name and when it was last used. This one is marked. The others have **Sign out**.
- **Team:** the teams to switch between, the members with their roles, open invites, and what the person may do.
  A control someone may not use is not drawn.
- **Invite:** choose the role, get the link, **Copy link**. The link is shown once.
- **New team** and **Join a team:** one field each. Joining shows the invitation before **Join**.
- Handing over, removing, leaving and deleting ask first, and say what will happen in that sentence.
- Without a connection the pages show what is known and say that nothing can be changed now.

## 8. Tests

- Every role with every act, against the table in section 2.
- Through the real API, each of these must fail: a member doing each thing above their role; an admin removing an
  admin or inviting one; a stranger reading, changing or deleting a team; an invite used twice, after 7 days, after
  it was taken back, after its maker lost the role; an owner leaving; a second owner; another person's device.
- A removed member's next call is refused. A device signed out elsewhere is signed out at its next call.
- Two people at once: one invite accepted twice leaves one new member.
- No secret of an invite in the database, a log, an event or an error.
- A database from part 1 opens, and its people stay signed in.
- A Keychain entry from part 1 is still read.
- Every screen in both looks and at 900 x 600 and 1080 x 700, and looked at.
