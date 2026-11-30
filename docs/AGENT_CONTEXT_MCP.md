# FizzDeck：让 Agent 读取项目上下文

从 v0.9.9.7 起，FizzDeck 内置六个只读 MCP 工具。打开项目的 **项目信息 → Agent 访问**，启用「允许 Agent 读取此项目」，再从同一卡片复制连接配置。每个项目单独授权，默认关闭。

客户端按需启动 App 内的 `fizzdeck-mcp`，以 `stdio` 通信。FizzDeck 运行时更新快照，退出后客户端仍可读取最近一次保存的数据。助手不运行命令、不探测端口、不调用 AI，也不直接打开会话日志、项目文件或内部搜索数据库。已连接的客户端可以把看到的结果放进自己的会话。

## 连接客户端

下面以放在 `/Applications` 的**支持 MCP 的新版**为例。试用候选时用它的 `.app` 实际路径；旧安装没有这个助手。

Codex：

```sh
codex mcp add fizzdeck -- '/Applications/FizzDeck.app/Contents/MacOS/fizzdeck-mcp'
```

Claude Desktop：将 `fizzdeck` 合并到现有 `mcpServers`，然后重启客户端。

```json
{
  "mcpServers": {
    "fizzdeck": {
      "command": "/Applications/FizzDeck.app/Contents/MacOS/fizzdeck-mcp"
    }
  }
}
```

可以直接对 Agent 说：「用 FizzDeck 定位当前项目，查上次做到哪了，再看现在有什么阻塞。」`fizzdeck_list_projects` 可传当前目录 `cwd`，定位最深的已入库项目；若该项目未授权，不会退回已授权的父项目。省略 `cwd` 会列出已授权项目，同名项目各返回自己的绝对根路径。其余工具只接收这个精确根路径。

「共享会话原文」是另一枚默认关闭的开关。开启后，App 才会保存最近 Codex、Claude Code 的用户与助手文本。要添加项目记忆，在同一卡片点「添加文档」并选中项目内的 UTF-8 `.md`、`.markdown` 或 `.txt`；每个项目最多 8 份，每份不超过 64 KiB。加入的是副本，重新添加可更新内容。可以单独关闭原文或移除某份记忆；关闭整个项目会同时撤销这两类授权。撤销无法收回客户端此前保存的结果。

## 工具与数据口径

| 工具 | 参数 | 返回 |
| --- | --- | --- |
| `fizzdeck_list_projects` | 可选 `cwd`、`since`、`limit` | 已授权项目的根路径、最近会话活动和已导出的会话数。可从子目录定位项目。 |
| `fizzdeck_list_sessions` | `project`；可选 `agents`、`since`、`limit` | 按最后活动时间倒序返回脱敏简述、Agent、模型、时间和稳定引用。开启 AI 总结后，可复用已记录项目归属的对应缓存。 |
| `fizzdeck_search` | `project`、`query`；可选 `agents`、`since`、`limit` | 搜索脱敏简述、首末请求短句、报错短句和项目相对文件名。命中按会话分组，返回 `coverage: "summary"`。 |
| `fizzdeck_get_project_status` | `project` | Git 分支与改动计数、Doctor 发现、开发服务观测、版本保护和最近的快照标记。 |
| `fizzdeck_get_session` | `project`、`ref`；可选 `from_seq`、`from_offset`、`max_messages`、`max_chars`、`revision` | 分页的用户与助手原文、角色和稳定顺序。不返回工具输出、推理、系统消息或附件。 |
| `fizzdeck_list_memories` | `project`；可选 `memory_id`、`from_offset`、`max_chars` | 不带 ID 列出选中文档；带 ID 返回该副本的一页正文和可用的 `next_offset`。 |

`agents` 是工具 ID 数组（如 `codex`、`claude`）；`since` 是带时区的 ISO 8601 时间；`limit` 默认 10，最大 30。每个项目最多导出最近 120 条已索引会话，不包含只检测到的工作区。`snapshot_truncated` 表明还有会话没进入快照；`more_matches` 仅反映当前快照内还有结果。摘要搜索的覆盖范围不会因开启原文而扩大。

把会话列表中的 `ref` 交给 `fizzdeck_get_session`。默认从第 1 条开始，每页最多 20 条、6,000 个 Unicode 码位；`max_messages` 和 `max_chars` 可提高至 30 和 16,000。长消息可跨页，直接传回 `next_cursor` 里的序号、位置和版本；内容刷新导致版本变化时，重新从第一页读取。每个项目最多保存 30 条受支持的近期会话，原文总量最多 2 MiB；单会话最多 1,000 条消息、256 KiB。`source_truncated` 表示快照只包含部分原文，未验证到归属的日志也不提供原文。

结果附 `snapshot_at` 和各来源自己的时间。会话索引及 Git 数据超过 1 小时、完整体检超过 15 分钟、端口和启动进程观测超过 5 分钟，会标为 `stale`。`not_observed` 表示没有观测，`partial` 表示只记录了部分检查；没有发现项不等于完成体检。v0.9.9.8 起，若本次受管启动顺延了端口，`preview_port` 返回实际分配的端口。`port_is_open` 只表示该端口当时有监听；`app_launch_running` 只表示 App 当时仍跟踪本项目的启动进程，不能据此确定监听归属。快照标记来自现有记录，助手不会再验证 Git 对象是否可还原。
