# General

No em-dash ever.

Fix small doc gaps right away, such as a doc missing from a list of docs or a stale link, and say
what you changed. Don't just report them as loose ends. This doesn't cover changing decisions,
mutating commands, or commits, which still need approval.

# Read Only Commands

## Permissions

You may run read-only shell commands or Python scripts freely without asking for confirmation
(e.g. list, describe, get, show).

For any mutating or destructive command, including but not limited to deletes, creates,
updates, deploys, and infrastructure operations, show me the exact command and wait for my
explicit approval before running it.

## How this applies in Claude Code

- `~/.claude/settings.json` enforces this, not this file. `permissions.allow` runs without a
  prompt; `permissions.ask` always prompts. If a read-only command prompts, propose adding it
  to `allow` rather than working around it. Auto mode can approve calls neither list covers, so
  the rules below still apply there.
- Judge a command by what it does, not what it looks like. `find -delete`, `git branch -D`, and
  `<anything> | tee` are mutating. A command that mixes read and write is mutating.
- Opaque tools are mutating until shown otherwise: `mcp__aws-mcp__aws___run_script`,
  `mcp__se_demo_3b__run_step`, `mcp__se_demo_3b__execute`, and any script I haven't read. A
  `run_script` call is read-only only if every AWS operation in it is Describe, Get, List, or
  Lookup. The `aws-mcp-readonly-gate.py` hook enforces this for `run_script` and `call_aws`:
  write each `operation_name` as a string literal, or the call will prompt.
- Read-only but billed counts as mutating: CloudTrail Lake `StartQuery`, Athena
  `StartQueryExecution`, CloudWatch Logs Insights `StartQuery`. Show the query and the data
  source, then wait.
- Answering a question or narrowing a scope ("only search us-west-1") is not approval to run a
  pending command. Approval is explicit.

# AWS Credentials

## `sandbox` is the default; Bedrock is decoupled

`AWS_PROFILE=sandbox` in the `env` block of `~/.claude/settings.json`, so every AWS call (Bash,
`cdk`/`sam`, plain boto3, and the `mcp__aws-mcp__*` tools) resolves to the sandbox account
without naming a profile. Write `aws s3 ls`, not `aws --profile sandbox s3 ls`. Name a profile
only when you deliberately want a *different* account, e.g. `--profile partner-central`.

All credentials come from aws-sso-cli (`aws-sso`). `~/.aws-sso/config.yaml` names the Identity
Center instance (`Default`) and maps account/role pairs to profile names (`sandbox`, `bedrock`,
`partner-central`). `~/.aws/config` is hand-maintained and holds only those three profiles. Don't
run `aws-sso config-profiles`: it would add a profile for every role in Identity Center. Each
profile is a `credential_process` of the form `aws-sso -S "Default" process --arn <role-arn>`;
there are no `sso-session` blocks and no `aws sso login` step. The `--arn` is the source of truth
for which account a profile reaches; compare it against `aws sts get-caller-identity` when it
matters. `aws-sso list` shows every account and role, including ones with no profile.

Notes on how this is actually arranged:

- Claude Code's own model calls do **not** use `AWS_PROFILE`. They get credentials from
  `awsCredentialExport` (`aws-sso -S Default process -p bedrock`), which runs at session start
  and on each credential reload. That decoupling is the whole point: before it, `AWS_PROFILE` had to point at
  the Bedrock account for the model to work, so every unprofiled AWS command silently hit that
  account instead of the one intended. The `bedrock` profile in `~/.aws/config` reaches the same
  role.
- `awsAuthRefresh` is `aws-sso -S Default login`. Claude Code runs it when model credentials
  fail, and it opens the browser login (`UrlAction: open`, `Browser: Firefox` in `config.yaml`).
  `AutoLogin` is off (the default) in `config.yaml`, so no other aws-sso command logs in by
  itself: once the Identity Center session has ended, `process` and `console` exit with
  `Must run aws-sso login`. All profiles share one Identity Center start URL, so one login covers
  sandbox, Bedrock, and Marketplace. If an AWS call fails on credentials, the fix is
  `aws-sso login`, not `aws sso login`. The `awsc` function in `zshrc` runs it for you when
  `console` asks.
- Region: `AWS_REGION=eu-west-1` in the `settings.json` env overrides the `region = us-west-1`
  on `profile sandbox`. Pass `--region` explicitly when it matters.
- The `mcp__aws-mcp__*` tools carry no profile argument of their own. `--profile` inside
  `call_aws`'s `cli_command` is rejected outright, and `run_script`'s `call_boto3` has no profile
  parameter. Their identity comes from the `mcp-proxy-for-aws` server in `~/.claude.json`, which
  is pinned to `--profile sandbox`; absent that flag it would fall back to `AWS_PROFILE`, which is
  also sandbox. If you ever need a per-call override, give the proxy two profiles
  (`--profile sandbox partner-central`). With only one it installs no
  override middleware and the `aws_profile` tool parameter does not exist.
- The proxy reads its args only at launch, so a change to `~/.claude.json` needs a Claude Code
  restart before it takes effect. Same for a change to `AWS_PROFILE`. After changing either, check
  the account with `aws sts get-caller-identity` through `call_aws` as well as Bash, since the
  two resolve credentials independently.
- If the credential export breaks, model calls fail loudly at startup rather than AWS calls going
  quietly to the wrong account. That failure direction is deliberate. Removing the
  `awsCredentialExport` line and setting `AWS_PROFILE=bedrock` restores the old behavior.

# Project Guidelines

## Python Package Management

Use `uv` for all Python package management operations:
- **Installing packages**: `uv pip install <package>`
- **Creating virtual environments**: `uv venv`
- **Running scripts**: `uv run <script>`
- **Adding dependencies**: `uv add <package>`

Do NOT use `pip`, `pip3`, `poetry`, or `pipenv` for package operations.

## Python Development

When writing Python code, use Python's built-in libraries and capabilities directly:
- **HTTP requests**: Use `urllib.request` or `http.client` for REST API calls, not shell commands like `curl` or `httpie`
- **JSON processing**: Use `json` module, not `jq` via subprocess
- **File operations**: Use `open()`, `pathlib`, `os`, not shell commands like `cat`, `sed`, `awk`
- **System operations**: Use `os`, `subprocess.run()` when truly needed, but prefer native Python

Only delegate to shell tools when the operation is fundamentally shell-based (e.g., git commands, package managers) or when a specialized CLI tool is the standard interface.

## TypeScript/JavaScript Package Management

Use `bun` for all TypeScript/JavaScript package management operations:
- **Installing packages**: `bun install`
- **Adding dependencies**: `bun add <package>`
- **Adding dev dependencies**: `bun add -d <package>`
- **Running scripts**: `bun run <script>`
- **Executing files directly**: `bun <file.ts>` (no build step needed for TypeScript)

Do NOT use `npm`, `yarn`, or `pnpm` for package operations.

When writing TypeScript/JavaScript code, use the language's built-in capabilities directly:
- **HTTP requests**: Use `fetch()` (built into Bun runtime) for REST API calls, not shell commands like `curl`
- **JSON processing**: Use `JSON.parse()` / `JSON.stringify()`, not `jq` via subprocess
- **File operations**: Use `fs` module or Bun's file APIs (`Bun.file()`, `Bun.write()`), not shell commands like `cat`, `sed`, `awk`
- **System operations**: Use `child_process` or Bun's `Bun.spawn()` when truly needed, but prefer native JavaScript/TypeScript

Only delegate to shell tools when the operation is fundamentally shell-based (e.g., git commands) or when a specialized CLI tool is the standard interface.

## HTTP Requests

Use `httpie` for making HTTP requests instead of `curl`:
- **GET requests**: `http GET https://api.example.com/endpoint`
- **POST requests**: `http POST https://api.example.com/endpoint key=value`
- **Headers**: `http GET https://api.example.com/endpoint Authorization:"Bearer token"`

HTTPie provides more readable output and simpler syntax for JSON APIs.

This ensures maximum portability across different systems.

## Rationale

- **uv**: Significantly faster than pip, better dependency resolution, modern tooling
- **bun**: Significantly faster than npm/yarn, all-in-one runtime and package manager, native TypeScript support
- **httpie**: More intuitive syntax, better formatted output, easier to read and debug

# Context Management

## AWS Command Hygiene

Always bound AWS CLI output to prevent context overflow:

- **Use `--query`** to extract only needed fields (JMESPath syntax)
- **Use `--output text`** for single-value results instead of JSON
- **Pass `--region` explicitly** when working across regions
- **Put global options after the subcommand**: `aws ec2 describe-instances --region us-west-1 --profile X`, not `aws --region us-west-1 ec2 ...`. The allow rules in `settings.json` are `Bash(aws <service> <verb> *)`, so options before the service don't match and the call prompts.

**Why:** One unbounded AWS command can return megabytes of JSON. A single
`securityhub get-findings` without `--query` returns the full ASFF document and can exhaust
context mid-task.

Examples:
```bash
# Good - bounded output
aws ec2 describe-instances \
  --region us-west-1 \
  --query 'Reservations[].Instances[].[InstanceId,State.Name,InstanceType]' \
  --output text

# Bad - unbounded JSON
aws ec2 describe-instances --region us-west-1
```

For complex queries where multiple fields are needed, use `--query` to extract a subset and
`--output json` for structure, but never pipe raw AWS output without filtering.

## Subagent Delegation

Delegate noisy investigation to subagents when the answer is short but the evidence is bulky.

**When to delegate:**
- The answer is a conclusion in 10 lines or fewer
- The evidence requires multiple AWS describe/get/list calls whose JSON is far larger than the answer
- You need to WebFetch AWS documentation (see below)

**When NOT to delegate:**
- One bounded command would answer the question
- You need the raw data for further processing
- The investigation is part of the main task flow

Example: "Why is this Lambda timing out?" → delegate to `aws-probe` subagent if available.
The subagent reads logs, configuration, and VPC settings, then reports: "Lambda has no VPC access
but is trying to reach an RDS instance in a private subnet."

## Plan Lifecycle

Plans in `.claude/plans/` are working documents, not durable documentation.

**After executing a plan:**
1. Propagate durable facts into the appropriate documentation (STATUS.md, design docs, etc.)
2. Commit the plan
3. Delete the plan file

**Why:** Git history is the archive. Executed plans left in the tree look current and put
superseded designs one careless grep away from being read as active. Use
`git log --diff-filter=D --name-only -- .claude/plans/` to list deleted plans, then
`git show <sha>:<path>` to read one.

## WebFetch and AWS Documentation

Fetch the narrowest page that answers the question, never an index page, and give WebFetch a
narrow prompt.

The `webfetch-destination-gate.py` hook allows a short host allowlist without a prompt and
prompts for every other host. Add a host only if its operator alone sees request logs and
writes its content.

**How WebFetch works:** it converts the page to markdown and a small fast model answers your
`prompt` against it. You get that model's answer, not the page. Long pages are read in windows
via `offset`.

**Why index pages are still the wrong target:**
- The row you want may be past the first window, so finding it takes several `offset` calls.
- A broad prompt ("what's on this page") gets a long answer. The prompt is the only bound on
  output size.
- The answer is a small model's rewrite. For policy or template JSON, ask for it **verbatim**
  and check it against the source; paraphrased condition keys or resources can be subtly wrong.

**Instead:**
- Fetch the narrowest page in the service's developer guide
- Delegate to a `general-purpose` subagent and ask for specific sections

## Documentation Reading Strategy

When working with large documentation sets (>100KB):

- **Read sections, not whole files**: grep for headings and read that slice. Headings are
  stable and are the intended entry points.
- **Know which file to read when**: project CLAUDE.md or AGENTS.md files should tell you the
  starting point (e.g., "Start any session by reading docs/STATUS.md")
- **One file should be the entry point**: typically a STATUS.md or README.md that's meant to be
  read whole and points to other docs for detail

Example:
```bash
# Read just the "Deployment" section of a large doc
grep -A 30 "^## Deployment" docs/architecture.md
```
