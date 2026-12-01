# MCP publishing, uploads, and analytics

Other software can use Overseek Socials' authenticated MCP server at
`https://YOUR_HOST/api/mcp` to publish immediately, create and edit drafts,
schedule posts, upload media, and read workspace analytics. It uses **Streamable HTTP** with JSON responses,
not the legacy SSE transport or a local stdio process. No extra container or port
is needed. Run database migrations when deploying this version (`npm run db:migrate`
in `app/`). The existing Redis
and publishing worker must be running. Always use HTTPS outside local development.

## Create an API key

As a workspace **owner or admin**, open **Settings → Accounts & Shopping → MCP
Publishing**, name the integration, and choose a key preset. **Drafting agent**
grants `read` and `manage_posts`, without publishing, scheduling, or uploads.
Choose **Read-only** for discovery, or **Publishing integration** for immediate
publishing with optional post management and uploads. Copy the key immediately: the
server stores only its SHA-256 digest. Keys created here expire after 90 days.
Use **Revoke** to disable a key, and create a new one to rotate it. Never put a
key in a URL, repository, prompt, or frontend bundle. Store it in the calling
software's secret store.

Keys are tied to their workspace and issuing user. Each HTTP request rechecks
membership, bans, expiry, revocation, and current permissions. Removing/demoting
the issuer removes the corresponding access. Only owners/admins manage keys.
`publish` requires both `posts.create` and `posts.publish`; `read` requires
`accounts.view`, listing media additionally requires `media.view`, and the
analytics tools additionally require `analytics.view`. Create a
read-only key if the client only needs discovery/status. Uploading requires the
explicit `upload` key scope **and** the issuer's current `media.upload` permission.
Existing keys do not gain upload access automatically: create a replacement key
with uploads enabled, switch the integration, then revoke the old key. Upload-only
keys can be created through the key-management API; they cannot publish or read
post status. Inspecting media status requires `read` and `media.view`. Analytics
needs no new key scope: an existing `read` key gains the analytics tools as soon
as its issuer has `analytics.view`, and loses them again when that permission is
removed. A key whose issuer has **only** `analytics.view` can read metrics and
nothing else.
Likewise, a `read` key whose issuer has only `media.view` can list media and read
media status without gaining account, analytics, or publishing access.

Draft creation, editing, and scheduling require the opt-in `manage_posts` scope.
Existing keys do not gain it automatically; create a replacement key with the
new option enabled. The issuer needs `posts.create` for drafts and `posts.edit`
for edits. Scheduling (including edits to automatic schedules) additionally
requires the `publish` scope and the issuer's `posts.schedule` and `posts.publish`
permissions. The key-management API can create a `manage_posts` key without a
`publish` scope if the integration only needs to write drafts.

Example for Claude Code's `.mcp.json`: replace `YOUR_HOST` with your deployment
and supply `OVERSEEK_MCP_KEY` through the client's environment. Other clients may
use different property names or secret-reference syntax.

```json
{
  "mcpServers": {
    "overseek-socials": {
      "type": "http",
      "url": "https://YOUR_HOST/api/mcp",
      "headers": { "Authorization": "Bearer ${OVERSEEK_MCP_KEY}" }
    }
  }
}
```

Clients must support custom Authorization headers; OAuth discovery and dynamic
client registration are not provided. If a client cannot securely send a Bearer
key, it is not supported by this initial implementation. The endpoint accepts
POST only; GET/SSE and DELETE sessions return 405. Send the MCP-standard Accept
header (`application/json, text/event-stream`); the SDK handles this for you.
Browser cross-origin calls are rejected; this is a server-to-server integration.
Configure `AUTH_URL` (or `NEXTAUTH_URL`) to the public application URL behind a proxy.

## Use the agent skill

Download the [Overseek Socials skill](../app/public/skills/overseek-socials-mcp/SKILL.md)
from **Settings → Accounts & Shopping → MCP Publishing → Download the AI agent skill**.
Save it as `overseek-socials-mcp/SKILL.md` in your client's skills directory
(for example, `.agents/skills/` in an OpenCode project or `.claude/skills/` in a
Claude Code project). The skill provides instructions;
configure the MCP connection separately with a key for the intended workspace.

For **OpenCode V2**, you can load the skill directly from your deployment instead of
copying it. Merge this example into `opencode.jsonc`, replace `YOUR_HOST` in both
URLs, and supply `OVERSEEK_MCP_KEY` to OpenCode through your environment or secret manager:

```json
{
  "$schema": "https://opencode.ai/config.json",
  "skills": ["https://YOUR_HOST/skills/"],
  "mcp": {
    "servers": {
      "overseek-socials": {
        "type": "remote",
        "url": "https://YOUR_HOST/api/mcp",
        "oauth": false,
        "headers": { "Authorization": "Bearer {env:OVERSEEK_MCP_KEY}" }
      }
    }
  }
}
```

**First check:** with a read-only key and account view access, ask your agent:
“Use the Overseek Socials skill to list my connected accounts by platform and handle.”
It should call `list_accounts` with `{}`. An empty account list is a valid result.

## Available tools

- `list_accounts`: active connected accounts, excluding manual-only accounts.
- `list_media`: workspace media IDs, filenames, MIME types, pixel dimensions, duration and
  transcoding status. Search `query` against filenames, alt text and tags; filter by
  `type` (image/video/audio), `usage` (used/unused), `folderId` or `orientation`
  (portrait/landscape/square; excludes unknown dimensions). `limit` is 1–50 (default 50), with optional `offset`.
- `upload_media`: save file bytes (base64, up to **8 MiB decoded**) to the media
  library. Returns the new media `id` for `publish_now.mediaIds`.
- `get_media_upload_config`: discover the streaming multipart upload path and
  limits for larger files, using the same Bearer API key.
- `get_media_status`: accepts `mediaId`; checks workspace media metadata and
  video transcoding status without publishing anything.
- `publish_now`: immediately publish to **one account per operation**. Accepts
  `requestId` (UUID), `accountId`, `caption`, `mediaIds`, optional `firstComment`,
  and optional `settings` (post type and platform-specific publishing options).
- `get_drafting_context`: accepts `accountId`; returns a compact writing brief from workspace
  brand settings, up to three recent published examples from that account (last 90 days),
  and platform limits. Unconfigured fields are empty; no pending brand insights are included.
- `validate_draft`: accepts the content arguments to `create_draft`, **without** a `requestId`.
  Returns `canSaveDraft`, `readyToPublish`, and `issues` with a `stage`, `severity`, `field`,
  `code`, `message` and `suggestedFix`. This is a local content check, not an authorization
  to publish or a guarantee the platform will accept the post. It never reserves a request ID or queues a job.
- `create_draft`: saves a draft with the usual content fields and an optional `plannedFor`
  for calendar placement. Returns its `postId`, `plannedFor` and same-origin `reviewUrl`.
- `get_draft`: accepts `postId`; returns the full caption, first comment, account, ordered
  `mediaIds`, MCP-editable settings, `plannedFor`, `revision` and `reviewUrl` for a workspace draft.
  Scheduled, live and unknown posts do not return draft content.
- `list_unpublished_posts`: find IDs for workspace drafts and future-scheduled
  posts, with caption previews, draft planning times and publishing schedules (25 per page; optional `offset`).
  Requires account read access plus permission to edit or schedule.
- `edit_post`: accepts `requestId`, `postId`, and one or more of `caption`,
  `firstComment`, `mediaIds`, `settings`, or (drafts only) `plannedFor`. Omitted fields are preserved;
  `mediaIds: []` detaches media from the post without deleting library files.
  Only drafts and future-scheduled posts can be edited. The account and schedule
  cannot be changed by this tool. Send `expectedRevision` from `get_draft` to prevent
  overwriting a newer edit. Success includes the new `revision` and `reviewUrl`.
- `schedule_post`: accepts `requestId`, `postId`, and a future `scheduledAt` in
  ISO 8601 format with `Z` or an explicit UTC offset. Automatically publishes an
  existing draft at that time, or moves a future-scheduled post to the new time.
- `get_publishing_status`: accepts `postId`, returns status, publication timestamp,
  scheduled timestamp, and confirmation guidance. Does not retry or publish anything.
- `get_analytics_summary`: engagement and posting totals for a period, with
  previous-period percentage changes and data-freshness timestamps.
- `get_account_growth`: followers, follower change, profile views and website
  clicks per connected account.
- `get_top_posts`: the five best published posts in a period by engagement rate.
- `get_post_analytics`: accepts `postId`; stored metrics plus publishing context.

Discovery tools require a `read` key scope. `publish_now` requires `publish`.
Post status checks are available with account read access or permission to publish
or schedule through MCP. Upload tools
require `upload`. The analytics tools require `read` **and** the issuer's current
`analytics.view` permission; they are not advertised without it. There are **no
tools for deleting or republishing posts**, or for editing published posts.
Only `schedule_post` accepts `scheduledAt`; no tool accepts an `autoPublish`
override. Media must belong to the same workspace. Social network OAuth tokens
are never returned to the client.

Upload media with MCP, the streaming endpoint, or the application, then reference
its IDs. Arbitrary external URL imports and reading server-local file paths are
not supported. Discovery returns up to 100 accounts. Platform-specific requirements still apply (for
example, Instagram requires media; Pinterest uses `settings.boardId`; YouTube
uses `settings.videoTitle`). The tool schema exposes supported settings.

Example `publish_now` arguments:

```json
{
  "requestId": "4cd9b01c-a81b-40a4-9afd-d5c70b5aefdd",
  "accountId": "ACCOUNT_ID_FROM_LIST_ACCOUNTS",
  "caption": "Our latest update",
  "mediaIds": ["MEDIA_ID_FROM_LIST_MEDIA"],
  "settings": { "postType": "FEED" }
}
```

## Draft and review with an agent

Use a **Drafting agent** key. After `list_accounts`, call `get_drafting_context` for the chosen
account. If an attachment is needed, try `list_media` with e.g.
`{"query":"launch","type":"image","usage":"unused","orientation":"portrait","limit":5}`.
Write the copy, then call `validate_draft`. A missing Pinterest board, for instance, is a
publish-stage issue: the work can still be saved if `canSaveDraft` is true. Call `create_draft`
with the same content and a fresh operation UUID. Share its `reviewUrl` relative to the
configured MCP origin (e.g. `/compose?edit=POST_ID`); the reviewer signs into the app normally.

**Dated drafts:** to save “doors open Friday” for December 11 without scheduling it, call
`create_draft` with `{"accountId":"ACCOUNT_ID","requestId":"NEW_UUID","caption":"Doors open Friday","plannedFor":"2026-12-11"}`.
A bare date uses **noon in the workspace timezone**; give an ISO timestamp with `Z` or an
explicit offset for a specific time. The result reports that instant in UTC; the calendar displays
it in the viewer's timezone. `status` stays `draft`, `scheduledAt` is `null`, and no publish or
publish-reminder job is created. The date is not a reserved publishing slot. Past dates are allowed.
To date an existing draft, move it, or clear its date, use `edit_post` on the same `postId`
with a new `plannedFor` or `null`. Only use `schedule_post` if automatic publication is requested.

This needs no new key scope or database migration. After deploying the updated server,
reconnect the agent and check `tools/list`: `create_draft.inputSchema.properties` should include
`plannedFor`. If it does not, the client is still seeing the older tool definition.

For a revision, call `get_draft`, change only what the user requested, and pass its exact
`revision` as `edit_post.expectedRevision`. On `code: "revision_conflict"` the edit did not
apply: read again, reconcile the user's change with the latest copy and use a **new** UUID
for the revised operation. Do not remove the precondition to force the edit. Older clients
can omit it, but then receive no stale-edit protection. A lost response still uses the
**original** UUID and identical arguments as described below.

The brief and preflight require both key scopes, `accounts.view`, and `posts.create` or
`posts.edit`. The brief also requires `settings.view`; checking attachments requires
`media.view`. Full draft readback requires both scopes plus `accounts.view` and `posts.edit`.

## Upload a file, then publish it

### Small files directly through MCP

Call `upload_media` with the following arguments (encode the actual file bytes
in the calling software, not a filename or a data URI):

```json
{
  "filename": "launch.png",
  "mimeType": "image/png",
  "contentBase64": "BASE64_ENCODED_FILE_BYTES",
  "tags": ["launch", "product"]
}
```

`folderId` is optional and must belong to the key's workspace. Tags are optional,
with up to 50 entries of 100 characters each; commas are not allowed inside a tag.
Filename extensions must match the MIME type. Supported files match the library's
image, MP4/MOV video, and audio formats; SVG/HTML/executables are not accepted.

Example successful result:

```json
{
  "status": 201,
  "id": "NEW_MEDIA_ID",
  "filename": "launch.png",
  "mimeType": "image/png",
  "dimensions": { "width": 1080, "height": 1350 },
  "transcodeStatus": null
}
```

Pass `"mediaIds": ["NEW_MEDIA_ID"]` into `publish_now`. The uploaded file also
appears in the normal workspace media library and can be reused for other posts.
Uploading alone never creates or publishes a post. Audio storage is supported,
but each social platform still decides which media types can be published.

For an Instagram draft, check `dimensions.width` in the upload result, or call
`get_media_status` with the existing `mediaId` and read `media.width` and `media.height`.
A `null` dimension means the measurement is unavailable. A measured width below
320 px is too small; check the source file rather than resending the same bytes.

### Large files via streaming multipart upload

Call `get_media_upload_config`, then have your software stream the file to the
returned **same-origin** path `/api/mcp/media`, not `/api/mcp`. This companion
endpoint is ordinary HTTP, not JSON-RPC. It avoids base64 expansion and keeps
large videos off the MCP message/LLM context. Limits are **1 GiB for videos** and
**100 MiB for other media**, subject to reverse-proxy upload/time limits.

```bash
curl --fail-with-body 'https://YOUR_HOST/api/mcp/media' \
  -H "Authorization: Bearer $OVERSEEK_MCP_KEY" \
  -F 'file=@./launch.mp4;type=video/mp4' \
  -F 'tags=launch,product'
```

Send one `file` part, with optional `folderId` and comma-separated `tags` fields.
Let your HTTP client generate the multipart Content-Type and boundary. The
server authenticates before consuming the file and streams it to disk with
backpressure, removing interrupted/rejected partial transfers. It does not
accept browser session cookies in place of the key. Both upload paths use the
same image optimization, thumbnails, hashing, tagging, and video transcode queue
as browser uploads. The response includes `id`, usable in `publish_now.mediaIds`.

Videos may return `transcodeStatus: "pending"` or `"processing"`. Use
`get_media_status` to wait for processing to finish; failed processing needs
attention in the app. Completion does not override platform-specific limits.

Uploads are **not idempotent**: repeating a completed upload creates another
library item. If a response is lost or fails after storage, check `list_media`
or the app before resending. Save the returned media ID and reuse it instead of
uploading again for every publishing retry. Publishing retains its separate,
durable operation-UUID duplicate protection described below.

## Read workspace analytics

The four analytics tools reuse the dashboard's own aggregation code, so their
numbers match what the app shows, including the previous-period comparison and
the platform caveats below. `get_post_analytics` accepts only `postId`. The three
period reports (`get_analytics_summary`, `get_account_growth`, and `get_top_posts`)
accept the same arguments:

```json
{ "range": "30d", "platform": "instagram" }
```

`range` is `7d`, `30d` (default), `90d`, or `year`; unknown values are rejected
rather than silently treated as one week. `platform` is optional
(`instagram`, `facebook`, `meta`, `tiktok`, `youtube`, `pinterest`,
`google_business`, `linkedin`, `threads`, `bluesky`). Results are always scoped to
the key's workspace; there is no way to ask for another workspace's data.

- `get_analytics_summary`: likes, comments, shares, saves, clicks, video views,
  reach, impressions, average engagement rate, post counts, and the percentage
  change against the equally long window before it.
- `get_account_growth`: per-account follower totals (up to 50 accounts, largest
  first) plus period profile views and website clicks. Daily follower series are
  omitted as they are large and rarely useful to a text client.
- `get_top_posts`: the five best published posts by engagement rate, with post
  IDs usable in `get_post_analytics`.
- `get_post_analytics`: one post's stored metrics plus its publishing status, so
  an empty metric row can be recognised as "not published yet / not yet synced"
  rather than poor performance.

Analytics is **read-only over already-stored data**. MCP never triggers a
platform analytics sync, so it cannot consume provider API quota or refresh
numbers on demand; `syncedAt` and the per-post `syncedAt` tell you how old the
figures are. Trigger a sync in the app if the data must be current. A post with
no metrics row is absent from top-post rankings rather than reported as zero.

Reads are heavier than other tools (they aggregate the whole period) and count
against the same 60 requests/minute per key quota.

What is **not** returned: competitor/other-account benchmarks and the raw
platform-specific JSON blobs (same as the app's own aggregations, minus the data
only its charts use). Activity totals
carry the app's own caveat — daily API metrics only, with legacy Pinterest
30-day and Google Business rolling snapshots excluded, because summing them would
double-count.

## Confirmation and safe retries

Publishing uses the existing validation, post creation, and worker queue. The
initial response means **publishing was requested**, not that the post is live.
Poll `get_publishing_status` with the returned post ID. `scheduled` with no future
timestamp is the existing internal immediate-queue state, not a future schedule.
`publishing` and platform-processing states are not publication confirmation.
The shared publisher may leave a recovery draft after a queue failure; MCP
reports that as an error, not a successful publish or a deliberate draft action.

For all four post write tools, generate **one UUID per intended operation** and save it alongside
the input. Retrying with the same UUID and input replays the original result,
including errors. The reservation is persisted in PostgreSQL, workspace-scoped,
survives restarts and credential rotation, and does not expire automatically.
The same UUID with different input or a different tool is rejected. Completed responses are
snapshots; use the status tool for current state.

If a process crashes or a request fails after reservation but before its result
is saved, the outcome is deliberately reported as uncertain; it is **not rerun**.
Check the app's posts/activity and the actual social account before taking any
further action. Do not generate a new UUID just because of a timeout: publication
may already have happened. This protects against duplicate client submissions;
it cannot guarantee exactly-once delivery by third-party platforms. Validation
errors are also saved; after correcting a known pre-publication error, use a new
operation UUID. There is no automatic MCP retry of failed/uncertain posts.

Authenticated requests are limited to 60/minute per key via Redis (fail-closed
on limiter errors), in addition to existing proxy limits. Retry 429 responses
after 60 seconds, preserving the publishing operation UUID. JSON bodies are limited
to 128 KiB without upload access; upload-enabled keys allow an 8 MiB file's base64
representation plus 64 KiB of JSON overhead. Both upload paths share an additional
**20 uploads/minute per key** Redis quota, which also fails closed. The multipart
endpoint uses this upload quota instead of the small-body proxy limiter, so it
can stream large files without proxy buffering.
It also applies a fail-closed **60 requests/minute per IP** quota before looking
up API keys, including rejected authentication attempts. Configure your trusted
reverse proxy to supply the real client IP and strip spoofed forwarding headers.
Key creation/revocation, uploads, and publish requests are recorded in workspace activity.
Keep database reservations while their associated publishing outcomes could
still be retried; deleting them removes duplicate-submission protection.

## Key management API

For automation of setup, the same settings UI uses these **session-authenticated**
routes (Bearer publishing keys do not grant key-management access):

- `GET /api/settings/publishing-keys`: list metadata, never secret digests. Returns
  up to 100 keys (including expired/revoked keys) and `nextCursor`. Pass a non-null
  cursor as `?cursor=...` for the next page; the settings UI supports paging so
  older active keys remain available for revocation.
- `POST /api/settings/publishing-keys`: JSON `{ "name": "Integration", "scopes":
  ["read", "publish", "upload"], "expiresInDays": 90 }`; returns `id`, plaintext `key` once,
  and `expiresAt`. Expiry range is 1–365 days. Omitted scopes still default to
  `["read", "publish"]`, with **no upload permission**.
- `DELETE /api/settings/publishing-keys`: JSON `{ "id": "KEY_ID" }` revokes an
  active key owned by the current workspace.

All responses are private/no-store. API keys do not grant access to ordinary
browser/session API routes.
