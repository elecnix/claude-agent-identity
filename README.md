# claude-agent-identity

A Claude Code plugin that gives each new session an agent handle, such as `cc-swift-koala-42`. The handle reaches the model as session context, so the agent can sign commits, pull requests, and messages with a name that identifies the session.

It is the Claude Code counterpart of [pi-agent-identity](https://github.com/elecnix/pi-agent-identity) and draws from the same word lists: 40 adjectives, 40 animals, and a number from 00 to 99.

## Install

The [elecnix/claude-plugins](https://github.com/elecnix/claude-plugins) marketplace lists the plugin. Add that marketplace once, then install the plugin from it:

```sh
claude plugin marketplace add elecnix/claude-plugins
claude plugin install agent-identity@elecnix-plugins
```

The plugin needs `bash` and `jq`.

## What it does

A `SessionStart` hook runs on `startup`, `resume`, `clear` and `compact`. On each of them it prints JSON that adds one line to the session context:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "SessionStart",
    "additionalContext": "Your agent handle is cc-swift-koala-42."
  }
}
```

The `cc-` prefix tells a Claude Code handle apart from a pi handle.

A resumed session needs the hook as much as a new one. A session started with `--resume` has no handle file yet, so without the hook a status line that reads the file shows nothing.

## Keeping a handle stable

The hook stores each handle in `~/.claude/handles/<session_id>`. A later run for the same session reads that file instead of drawing again, whatever its source, so a session keeps one handle across resume, clear and compact. A session that arrives at resume or compact without a file gets a newly minted handle. A draw that matches a stored handle is repeated, up to 10 times.

The hook also creates a marker directory per session, start source and five-second window. If you list the hook in more than one settings file, the copies that fire for one event share a marker, so only the first prints the line. A later event, such as a second compaction, falls in a new window and prints the handle again, because a compaction replaces the context that carried it. Markers older than a week are removed at each run. Set `CLAUDE_AGENT_IDENTITY_WINDOW` to change the window length in seconds.

Set `CLAUDE_AGENT_IDENTITY_DIR` to store handles somewhere else.

## Limits

- The hook adds a line to the context. It does not change the system prompt.
- A session that already receives a handle another way, such as in a spawn prompt, sees two handles.
- The draw is random. Two sessions on different machines can pick the same handle.

## Development

Run `tests/test-hook.sh`. It checks what the hook writes, that an existing handle survives resume and compact, and that a duplicate copy stays silent. It also checks that two compactions in one session each report the handle, that old markers are removed, and that `hooks/hooks.json` registers the hook for all four sources.

## License

MIT
