# dotfiles -- Agents Guide

## Rules

- Rules live in .agents/rules
  Run the following at the start of a session:
  ```
  find .agents/rules -type f -name "*.mdc"
  ```
- Memory is stored under .agents/memory/. At the start of work, read .agents/memory/MEMORY.md to see the summaries and file paths of the memories worth reading, then read whichever memory files are relevant.
- Do not edit anything unless the user requests **even in auto mode**. Before starting any edits, always confirm whether the user has instructed to edit the file (e.g. "edit it", "implement it").
- Do not delete files within the project root. If deletion is necessary, only present the deletion command to be run, and leave the execution to the user.
- Think in English and response in Japanese

---

## File Structure

```
.
├── .agents/      # Agent rules, memory, and skills (see above)
├── .claude/      # Claude Code project settings
├── bash/         # bashrc / bash_aliases
├── claude/       # Claude Code dotfiles bundle (own AGENTS.md/CLAUDE.md, .devcontainer, scripts)
├── neovim/       # Neovim config
├── niri/         # niri (Wayland compositor) config, scripts, own AGENTS.md/CLAUDE.md
├── scripts/      # Setup/bootstrap scripts (Ubuntu bootstrap, Docker install, container setup)
├── starship/     # starship.toml prompt config and lib
├── AGENTS.md
└── CLAUDE.md
```

