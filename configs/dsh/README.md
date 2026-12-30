# DeepSeek Harness local state

DSH creates `~/.dsh/profiles/{web,headless,acp}/` and `~/.dsh/.credentials.yaml` on first run. These files are machine- and user-specific and are not committed.

After installation run `dsh --profile web`, add the DeepSeek API key in the Web UI, and save it. The key is stored in `~/.dsh/.credentials.yaml` and is reused by `~/.local/bin/dsh --profile headless "<task>"` and Orca `--agent dsh` workers.
