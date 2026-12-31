# Pi-specific operating rules

## Slash commands and skills

- Pi slash commands include templates, skills, extension commands and built-ins. Treat questions about “skills” as covering all of them. Autocomplete confirms a command exists. If it isn't in `<available_skills>`, check templates and commands or ask the user to run it before claiming it's unavailable.
- A leading `/skill:<name>`, other recognized command prefix or expanded `<skill name="<name>">` block is an invocation, even if the skill docs list only an alias. Follow its workflow and approval gates immediately. Don't ask for another invocation.

## External skills

- Before installing or updating a third-party skill, inspect the source and audit the exact revision with both Cisco and Sentry skill scanners. Stop on missing sources or scanners, dirty checkouts, errors, High/Critical findings or `DO_NOT_INSTALL`. Ask before accepting warnings. Only run SkillSpector when explicitly requested.

## Command shape for Pi permission checks

- Do not send multiline bash payloads when the same work can be done with separate tool calls or one safe line joined with `;` / `&&`. Pi permission checks handle pipelines/segments better than newline-separated pasted blocks.
- Avoid shell command substitution for file discovery plus reading, such as `cat $(find app -name 'foo.rb' | head -1)`. Run one safe listing command, then use the read tool on the discovered path.
