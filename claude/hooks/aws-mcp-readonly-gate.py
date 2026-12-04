#!/usr/bin/env python3
"""PreToolUse hook: gate AWS MCP calls on whether they are read-only.

The `ask` rules in settings.json only match `Bash(aws ...)`. The AWS MCP tools
(`run_script`, `call_aws`) bypass them, so in auto mode the CLAUDE.md prose was
the only guard against a mutating or billed call. This hook closes that gap.

Decision:
  allow  every AWS operation in the call is provably read-only
         (Describe*, Get*, List*, Lookup*, BatchGet*, Search*)
  ask    anything else, including anything this hook cannot parse

How each tool is read:
  call_aws    `cli_command` is tokenized; the operation is the token after the
              service name (`aws ec2 describe-instances` -> describe-instances).
              `aws s3 ls` is the one high-level s3 command treated as read-only.
  run_script  `code` is parsed with `ast`. Every `call_boto3(...)` must pass
              `operation_name` as a string literal. Any of these forces ask:
              a non-literal operation name, `**kwargs` expansion, `call_boto3`
              referenced other than as a direct call (aliasing), a call to an
              `aws_mcp` helper other than search_functions/help, or use of
              exec/eval/compile/getattr/__import__/importlib.

Limits: this is a guard against honest mistakes, not a security boundary. It
reads code statically, so it cannot see what a script does at runtime. A few
Get* calls are billed per request (Cost Explorer GetCostAndUsage), and are
allowed anyway.

Fails closed: any internal error returns ask. A crash or timeout of the hook
process itself is handled by `"onFailure": "block"` in settings.json.
"""

import ast
import json
import shlex
import sys

RUN_SCRIPT = "mcp__aws-mcp__aws___run_script"
CALL_AWS = "mcp__aws-mcp__aws___call_aws"

READ_PREFIXES = ("Describe", "Get", "List", "Lookup", "BatchGet", "Search")
CLI_READ_PREFIXES = ("describe-", "get-", "list-", "lookup-", "batch-get-", "search-")

SAFE_AWS_MCP_HELPERS = {"search_functions", "help"}
DANGEROUS_NAMES = {"exec", "eval", "compile", "getattr", "__import__", "importlib"}

# Global `aws` options that take a value, so the value is not mistaken for the
# service name when they appear before it.
CLI_OPTS_WITH_VALUE = {
    "--region", "--profile", "--output", "--endpoint-url", "--query",
    "--color", "--ca-bundle", "--cli-read-timeout", "--cli-connect-timeout",
}


def decide(decision: str, reason: str) -> None:
    json.dump(
        {
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": decision,
                "permissionDecisionReason": reason,
            }
        },
        sys.stdout,
    )


def is_read_op(op: str) -> bool:
    return op.startswith(READ_PREFIXES)


def check_cli(command: str):
    """Return (ok, detail) for a call_aws cli_command."""
    tokens = shlex.split(command)
    if not tokens or tokens[0] != "aws":
        return False, "command does not start with `aws`"
    positional = []
    i = 1
    while i < len(tokens):
        tok = tokens[i]
        if tok.startswith("--"):
            i += 2 if (tok in CLI_OPTS_WITH_VALUE and "=" not in tok) else 1
            continue
        positional.append(tok)
        if len(positional) == 2:
            break
        i += 1
    if len(positional) < 2:
        return False, "could not find service and operation"
    service, op = positional
    if service == "s3" and op == "ls":
        return True, "s3 ls"
    if op.startswith(CLI_READ_PREFIXES):
        return True, f"{service} {op}"
    return False, f"{service} {op} is not a read-only operation"


def check_script(code: str):
    """Return (ok, detail) for a run_script code body."""
    tree = ast.parse(code)
    ops, problems = [], []
    direct_call_funcs = set()

    for node in ast.walk(tree):
        if isinstance(node, ast.Call):
            func = node.func
            if isinstance(func, ast.Name) and func.id == "call_boto3":
                direct_call_funcs.add(id(func))
                if any(kw.arg is None for kw in node.keywords):
                    problems.append("call_boto3 with **kwargs")
                    continue
                op_kw = next((kw for kw in node.keywords if kw.arg == "operation_name"), None)
                if op_kw is None:
                    problems.append("call_boto3 without operation_name keyword")
                elif isinstance(op_kw.value, ast.Constant) and isinstance(op_kw.value.value, str):
                    ops.append(op_kw.value.value)
                else:
                    problems.append("call_boto3 with a computed operation_name")
            elif (
                isinstance(func, ast.Attribute)
                and isinstance(func.value, ast.Name)
                and func.value.id == "aws_mcp"
                and func.attr not in SAFE_AWS_MCP_HELPERS
            ):
                problems.append(f"aws_mcp.{func.attr} helper")

    for node in ast.walk(tree):
        if isinstance(node, ast.Name):
            if node.id == "call_boto3" and id(node) not in direct_call_funcs:
                problems.append("call_boto3 referenced indirectly")
            elif node.id in DANGEROUS_NAMES:
                problems.append(f"uses {node.id}")
        elif isinstance(node, (ast.Import, ast.ImportFrom)):
            names = [a.name for a in node.names] + [getattr(node, "module", None) or ""]
            if any(n.split(".")[0] in DANGEROUS_NAMES or n == "boto3" for n in names):
                problems.append("imports " + ", ".join(n for n in names if n))

    writes = sorted({op for op in ops if not is_read_op(op)})
    if writes:
        problems.append("non-read-only operations: " + ", ".join(writes))
    if problems:
        return False, "; ".join(dict.fromkeys(problems))
    return True, ", ".join(sorted(set(ops))) or "no AWS calls"


def main() -> int:
    try:
        payload = json.load(sys.stdin)
        tool = payload.get("tool_name")
        tool_input = payload.get("tool_input") or {}

        if tool == CALL_AWS:
            ok, detail = check_cli(tool_input["cli_command"])
        elif tool == RUN_SCRIPT:
            ok, detail = check_script(tool_input["code"])
        else:
            return 0  # not ours; no decision

        if ok:
            decide("allow", f"read-only AWS call ({detail})")
        else:
            decide("ask", f"AWS MCP call is not provably read-only: {detail}")
    except Exception as exc:  # fail closed
        decide("ask", f"aws-mcp-readonly-gate could not analyse this call ({exc!r})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
