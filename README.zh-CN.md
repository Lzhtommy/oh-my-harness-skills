# oh-my-harness-skills

> 面向 AI 编程代理的生产级 Harness Engineering 技能包 —— 构建让代理可靠产出正确代码的工程环境。

[English Documentation](./README.md)

## 什么是 Harness Engineering？

Harness 是一套将**架构约束、文档规范、自动化验证**编入代码仓库的工程框架 —— 它为 AI 代理构建出一套**操作系统**。

核心理念：**不要教代理如何行动，而是让它能看见并能验证。**

与其依赖越来越精妙的 prompt，Harness Engineering 积累的是**轨迹知识**（traces、memories、已编译的 patterns）—— 这些知识无法通过切换模型来复制。团队的竞争优势从 prompt engineering 转向 trajectory engineering。

本项目基于泛圣伟的 [Qoder 工程实践：Harness Engineering 指南](https://developer.aliyun.com/article/1724843)。

## 两个技能

本仓库包含两个互补的 Claude Code 技能：

### [`harness-creator`](./harness-creator/)

把 Harness 基础设施引导注入到任意代码项目。

- 分析现有仓库（TypeScript、Python、Go、Rust、Java、C++）
- 对 5 个子系统分别评分（1-5 分）
- 生成文档、lint 脚本、验证流水线、目录结构
- 产出 harness-executor 运行所需的全部内容

### [`harness-executor`](./harness-executor/)

在已引导的 Harness 环境中执行开发任务。

- 8 阶段 agentic 循环，含行动前校验
- 三层渐进式上下文加载
- 记忆持久化（scenarios、processes、failures）
- 模式编译 —— 把连续 3 次成功编译为确定性脚本
- 多代理委派，按复杂度路由

## 五子系统框架

每套 Harness 都由 5 个子系统组成。两个技能都围绕它们思考。

| # | 子系统 | 包含内容 | 关键文件 |
|---|---|---|---|
| 1 | **Instructions** | 导航、规则、架构 | `AGENTS.md`、`docs/ARCHITECTURE.md`、`docs/DEVELOPMENT.md` |
| 2 | **State** | 计划即任务、会话连续性 | `docs/exec-plans/*`、`harness/memory/scenarios/`、`harness/tasks/checkpoints/` |
| 3 | **Verification** | 构建、lint、测试、e2e 流水线 | `scripts/validate.sh`、`scripts/lint-deps.sh` |
| 4 | **Scope** | 一次一个计划、完成定义 | 编码在 `AGENTS.md` 中，由 `docs/exec-plans/active/` 的计划强制执行 |
| 5 | **Lifecycle** | 初始化、交接、trace、memory | `scripts/validate.sh --init`、`harness/tasks/`、`harness/trace/`、`harness/memory/` |

## 支持的语言

开箱即用支持 6 种语言（带预置配置）：

| 语言 | 构建系统 | 预置 |
|---|---|---|
| **TypeScript / JavaScript** | npm / pnpm / bun / yarn | ✓ |
| **Python** | pip / poetry / uv / pipenv | ✓ |
| **Go** | go mod | ✓ |
| **Rust** | cargo | ✓ |
| **Java** | Maven / Gradle | ✓ |
| **C++** | CMake / Make | ✓ |

增加一种语言是**改配置**，不是改代码。所有语言相关的命令和正则都放在项目根部的 `harness.config.json` 里：

```json
{
  "language": "java",
  "packageManager": "maven",
  "commands": {
    "install": "mvn install -DskipTests -q",
    "build":   "mvn compile -q",
    "test":    "mvn test",
    "typecheck": "mvn compile -q"
  },
  "sourceFiles": { "extensions": ["java"] },
  "imports": { "regex": "^import\\s+([^;]+);", "type": "fqn" },
  "quality": { "debugPattern": "System\\.(out|err)\\.print(ln)?" }
}
```

完整 schema 和更多示例（Java Maven+Gradle、C++ CMake+Make，以及 Ruby、C#、Swift、Elixir 的起步模板）见 [`harness-creator/references/adding-a-language.md`](./harness-creator/references/adding-a-language.md)。

## 8 阶段执行循环

每个任务都要走完这个循环。每个阶段都被验证、追踪、记忆。

```
PRE-VALIDATE -> EXECUTE -> VALIDATE -> TRACE -> MEMORY -> COMPILE -> YIELD -> CHECKPOINT
     |                        |          |        |          |                     |
     v                        v          v        v          v                     v
  层级校验                5 阶段        写入    三种类型   3 次成功             断点恢复
                          流水线        runs/            -> 编译脚本
```

## 安装

### 方式 1：软链到 `~/.claude/skills/`

```bash
# 把仓库克隆到一个稳定位置
git clone https://github.com/YOUR_USERNAME/oh-my-harness-skills.git ~/projects/oh-my-harness-skills

# 把两个技能软链到用户级 skills 目录
ln -s ~/projects/oh-my-harness-skills/harness-creator ~/.claude/skills/harness-creator
ln -s ~/projects/oh-my-harness-skills/harness-executor ~/.claude/skills/harness-executor
```

### 方式 2：复制到项目的 `.claude/skills/`

```bash
# 项目级安装
mkdir -p /path/to/your-project/.claude/skills
cp -r harness-creator harness-executor /path/to/your-project/.claude/skills/
```

### 方式 3：打包为 Claude Plugin 分发

两个技能都遵循标准技能结构，可以打包成 plugin 供团队分发。

## 使用方式

### 为现有项目创建 Harness

```
用户：对 /path/to/my-project 使用 harness-creator 技能
```

Claude Code 会执行：
1. **阶段 1 — 上下文收集**：运行 `analyze-project.sh` 检测技术栈和现有 harness
2. **阶段 2 — 评估**：运行 `score-maturity.sh` 对 5 个子系统打分
3. **阶段 3 — 设计**：基于缺口规划要生成的文件
4. **阶段 4 — 实施**：生成 AGENTS.md、docs/、scripts/、harness/ 目录树
5. **阶段 5 — 验证**：运行 `validate-harness.sh` 确认完整性

### 在已装备 Harness 的项目中执行特性

```
用户：用 harness-executor 技能实现用户认证功能
```

Claude Code 会执行：
1. 加载 harness 上下文（AGENTS.md、`docs/exec-plans/` 中的活动计划、最新的 session memory）
2. 把意图分解为带验证的步骤，分类复杂度
3. 把执行计划写入 `docs/exec-plans/active/plan-{id}.md`
4. 对每一步运行 8 阶段循环，失败时自动重试
5. 记录 trace、保存 memory、写入 session memory、写入 checkpoint 用于恢复

### 对现有项目评分

```
用户：对 /path/to/my-project 进行 harness 成熟度评分
```

输出示例：
```
=== Harness Maturity Scorecard ===
Instructions:  3/5  (Full docs hierarchy with startup workflow)
State:         1/5  (No exec-plans or session memory found)
Verification:  2/5  (Basic verification exists)
Scope:         2/5  (Some scope guidance present)
Lifecycle:     1/5  (No validate.sh found)

Overall:       1.8/5
Level:         1 — No effective harness
Bottleneck:    State (1/5)
```

## 目录结构

```
oh-my-harness-skills/
├── README.md                              <- 英文文档
├── README.zh-CN.md                        <- 本文件
├── harness-creator/
│   ├── SKILL.md                           <- 主技能文件（5 阶段工作流）
│   ├── references/                        <- 5 份深度参考文档
│   ├── scripts/                           <- 3 个可执行辅助脚本
│   └── templates/                         <- 9 个文件模板
└── harness-executor/
    ├── SKILL.md                           <- 主技能文件（8 阶段循环）
    ├── references/                        <- 4 份深度参考文档
    ├── scripts/                           <- 4 个可执行辅助脚本
    └── templates/                         <- 5 个制品模板
```

**共计 32 个文件**

## 生成后的项目结构

对项目运行 harness-creator 之后，目标项目会长这样：

```
your-project/
├── AGENTS.md                              <- 导航图（约 100 行）
├── harness.config.json                    <- 语言命令 + 模式（脚本读取）
├── docs/
│   ├── ARCHITECTURE.md                    <- 分层规则
│   ├── DEVELOPMENT.md                     <- 构建/测试/lint 命令
│   ├── PRODUCT_SENSE.md                   <- 业务上下文
│   ├── design-docs/                       <- 各组件设计文档
│   └── exec-plans/
│       ├── active/                        <- 进行中的计划（即任务/特性）
│       └── completed/                     <- 已归档的计划
├── scripts/
│   ├── validate.sh                        <- 4 阶段流水线（首次设置用 --init）
│   ├── lint-deps.sh                       <- 层级依赖检查器
│   └── lint-quality.sh                    <- 代码质量规则
├── harness/
│   ├── tasks/checkpoints/                 <- 步骤级恢复状态
│   ├── trace/{runs,failures}/             <- 执行轨迹
│   └── memory/
│       ├── scenarios/                     <- 会话叙述 + 教训
│       ├── processes/                     <- 成功的模式
│       ├── failures/                      <- 失败分析
│       └── compiled/                      <- 自动编译的确定性脚本
└── .claude/
    └── settings.json                      <- 项目级安全配置
```

注意这里没有 `init.sh`、`feature_list.json` 和 `progress.md` —— 它们的功能被融入到更专门的位置：

- **初始化**：`scripts/validate.sh --init`（安装依赖 + 跑流水线）
- **特性追踪**：`docs/exec-plans/` 里的每个计划都 **是** 一个特性/任务
- **会话连续性**：`harness/memory/scenarios/session-{date}.md`（append-only 的会话记忆）

## 分层依赖系统

Harness 强制执行的核心架构约束：

```
Layer 0: types/         -> 纯类型定义（不依赖其他层）
Layer 1: utils/         -> 工具函数（可导入 Layer 0）
Layer 2: config/        -> 配置（可导入 Layer 0-1）
Layer 3: core/services/ -> 业务逻辑（可导入 Layer 0-2）
Layer 4: api/cli/ui/    -> 接口层（可导入 Layer 0-3）
```

**规则**：Layer N 只能从 Layer 0..N-1 导入。违规会被 `scripts/lint-deps.sh` 自动捕获。

## 自我改进循环

Harness 会随时间变得更聪明：

```
代理执行 -> 验证捕获问题 -> 保存 failure memory
                                  |
          累积失败模式 -> 浮现改进建议：
            - lint-deps 失败 -> "更新分层规则"
            - 构建失败 -> "检查环境设置命令"
            - 测试失败 -> "添加测试前置校验"
                                  |
          规则更新 -> 下一个代理受益 -> 失败减少
                                  |
          连续 3 次成功 -> 模式编译为脚本
                                  |
          未来的代理直接运行脚本，跳过 AI 推理
```

## 什么时候使用

**使用 harness-creator 的场景：**
- 启动一个将由 AI 代理参与开发的新项目
- 已有项目中代理行为不可靠（丢失上下文、破坏测试、范围蔓延）
- 任意子系统成熟度评分 < 3
- 准备多会话的代理协作

**使用 harness-executor 的场景：**
- 项目已经装备了 harness 基础设施（`AGENTS.md`、`docs/exec-plans/`、`scripts/validate.sh`）
- 实现特性时需要自动验证
- 需要执行轨迹和记忆用于持续改进
- 复杂任务需要多代理委派

## 系统要求

- 已安装 [Claude Code](https://claude.com/claude-code) CLI
- Bash 4.0+（macOS 自带的是 3.x —— 需要时用 `brew install bash` 安装）
- JSON 验证需要 `python3` 或 `node` 在 PATH 中可用

## 致谢

- 核心概念来自泛圣伟的 [Qoder 工程实践：Harness Engineering 指南](https://developer.aliyun.com/article/1724843)
- 技能结构遵循 [Anthropic 的 Claude Code 技能规范](https://github.com/anthropics/skills)
- 参考了 [learn-harness-engineering](https://github.com/) 的实现

## 许可证

MIT
