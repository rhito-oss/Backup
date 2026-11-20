# Antigravity & AGY CLI Backup

Automated backup of Antigravity CLI, Antigravity IDE, agent skills, MCP servers, and full conversation history.

## Backup Archives Included
- `dot_gemini_config.tar.gz`: `~/.gemini/settings.json`, custom plugins, configurations, and core skills.
- `dot_agents_skills.tar.gz`: `~/.agents/skills/` (find-skills, add-educational-comments, reverse-engineer, etc.).
- `agy_cli_data.tar.gz`: `~/.gemini/antigravity-cli/` conversation history, `conversation_summaries.db`, `history.jsonl`, settings, and lazy MCP configurations.
- `antigravity_core_data.tar.gz`: `~/.gemini/antigravity/` conversations, summaries, and chapter titles.
- `antigravity_ide_config.tar.gz`: `~/.config/Antigravity/` preferences, app storage, and UI states.
- `install.sh`: Automated one-step restoration script.

## Quick Restore Instructions

1. Install Antigravity and AGY CLI on your new system.
2. Clone your Backup repository:
   ```bash
   git clone https://github.com/rhito-oss/Backup.git
   cd Backup/antigravity_backup
   ```
3. Run the installer:
   ```bash
   chmod +x install.sh
   ./install.sh
   ```
4. Restart your terminal or Antigravity IDE. All chats, history, skills, and settings will be restored.
