# QduOJ 项目代码分析文档

本文档对 QingdaoU OnlineJudge (QduOJ) 的四个核心仓库进行深入分析，涵盖关键功能、核心框架、代码结构及核心类/模块。

## 1. Backend: OnlineJudge (后端)

**仓库地址**: `https://github.com/QingdaoU/OnlineJudge`

### 1.1 核心框架与依赖
*   **Web 框架**: Django 3.2.25
*   **API 框架**: Django REST Framework (DRF) 3.14.0
*   **任务队列**: Dramatiq (替代了旧版的 Celery) + Redis
*   **数据库适配器**: Psycopg2 (PostgreSQL)
*   **WSGI 服务器**: Gunicorn
*   **其他关键库**: `django-redis` (缓存), `pillow` (图像处理), `xlsxwriter` (Excel 导出)

### 1.2 代码结构
项目采用标准的 Django 项目结构，按功能模块划分 App：

*   `account/`: 用户认证、注册、个人资料管理。
*   `announcement/`: 网站公告管理。
*   `conf/`: 系统配置、判题服务器配置。
*   `contest/`: 比赛管理（ACM/OI 赛制）。
*   `judge/`: 判题调度核心逻辑，负责将任务分发给 JudgeServer。
*   `oj/`: 项目全局设置 (`settings.py`, `urls.py`)。
*   `problem/`: 题目管理（增删改查、测试用例、SPJ）。
*   `submission/`: 提交记录管理。
*   `utils/`: 通用工具类（API 封装、验证码、缓存辅助等）。
*   `deploy/`: 部署相关脚本（Docker, Nginx, Supervisord）。

### 1.3 关键类与模块
*   **`judge/dispatcher.py`**: 判题调度器。负责将用户的提交 (`Submission`) 打包成判题任务，推送到消息队列，供 JudgeServer 消费。
*   **`problem/models.py`**: 定义了 `Problem` 模型，包含题目描述、时间限制、内存限制、IO 模式等核心字段。
*   **`submission/models.py`**: 定义了 `Submission` 模型，记录代码、语言、判题结果、耗时、内存使用等。
*   **`utils/api/api.py`**: 封装了 `APIView`，统一了 API 的响应格式 (`success`, `error` 方法) 和异常处理。

---

## 2. Frontend: OnlineJudgeFE (前端)

**仓库地址**: `https://github.com/QingdaoU/OnlineJudgeFE`

### 2.1 核心框架与技术栈
*   **框架**: Vue.js 2.x
*   **UI 组件库**: iView (主要), Element UI (部分)
*   **状态管理**: Vuex
*   **路由管理**: Vue Router
*   **构建工具**: Webpack 3
*   **图表库**: ECharts
*   **编辑器**: Simditor (富文本), CodeMirror (代码编辑)

### 2.2 代码结构
前端代码主要分为两个单页应用 (SPA)：用户端 (`oj`) 和 管理端 (`admin`)。

*   `src/pages/oj/`: 用户端代码。
    *   `views/`: 页面视图 (ProblemList, ContestDetail, SubmissionList 等)。
    *   `components/`: 通用组件 (NavBar, CodeMirror, Highlight)。
    *   `router/`: 用户端路由配置。
*   `src/pages/admin/`: 管理后台代码。
    *   `views/`: 管理页面 (Problem, User, Contest 等的管理)。
*   `src/store/`: Vuex 状态管理，包含 `user` (用户信息), `contest` (比赛状态) 等模块。
*   `src/utils/`: 工具函数 (`api.js` 封装 Axios 请求)。
*   `build/`: Webpack 构建配置。

### 2.3 关键功能模块
*   **`src/pages/oj/views/problem/Problem.vue`**: 题目详情页，集成了题目描述展示、代码编辑器和提交逻辑。
*   **`src/store/modules/contest.js`**: 管理比赛状态，包括比赛时间、题目列表访问权限、封榜逻辑等。
*   **`src/utils/api.js`**: 统一的 HTTP 请求拦截器，处理 Token 认证和错误响应。

---

## 3. Judger Sandbox: Judger (沙箱核心)

**仓库地址**: `https://github.com/QingdaoU/Judger`

### 3.1 核心机制
*   **语言**: C
*   **隔离机制**: Seccomp (Secure Computing Mode) 限制系统调用。
*   **资源限制**: `setrlimit` 限制 CPU 时间、内存、堆栈大小、进程数等。
*   **权限控制**: 通过 `setuid`/`setgid` 降权运行用户代码。

### 3.2 代码结构
*   `src/main.c`: 程序入口，解析命令行参数。
*   `src/runner.c`: 核心运行逻辑，负责 Fork 子进程、监控子进程状态、收集资源使用情况。
*   `src/child.c`: 子进程逻辑，执行 `execve` 加载用户程序前进行环境配置 (重定向 IO, 加载 Seccomp 规则)。
*   `src/rules/`: 针对不同语言/场景的 Seccomp 过滤规则 (如 `c_cpp.c`, `general.c`)。
*   `bindings/`: Python 和 Node.js 的绑定，方便上层调用。

### 3.3 关键函数
*   **`run()` (in `runner.c`)**: 启动判题流程，初始化配置，检查 Root 权限。
*   **`child_process()` (in `child.c`)**: 在子进程中设置资源限制 (`setrlimit`)，加载 Seccomp 规则 (`seccomp_load`)，最后执行用户程序。
*   **`seccomp_rules.h`**: 定义了允许和禁止的系统调用白名单/黑名单。

---

## 4. JudgeServer (判题服务包装层)

**仓库地址**: `https://github.com/QingdaoU/JudgeServer`

### 4.1 核心框架
*   **语言**: Python
*   **Web 框架**: Flask
*   **通信方式**: 通过 HTTP API 接收后端任务，通过心跳机制向后端汇报状态。

### 4.2 代码结构
*   `server/server.py`: Flask 应用入口，定义了 `/judge` (判题), `/ping` (心跳) 等 API。
*   `server/judge_client.py`: 封装了对底层 `Judger` (通过 Python binding `_judger`) 的调用。
*   `server/compiler.py`: 处理代码编译逻辑，支持多种语言。
*   `server/service.py`: 具体的业务逻辑处理。
*   `client/`: 包含 Python, PHP, Go 的客户端示例，展示如何与 JudgeServer 交互。

### 4.3 关键类与流程
*   **`InitSubmissionEnv` (in `server.py`)**: 上下文管理器，负责为每次判题创建独立的临时目录，并在结束后清理。
*   **`Compiler`**: 根据语言类型调用对应的编译器 (gcc, g++, javac, python 等)，并捕获编译错误。
*   **`JudgeClient`**: 负责执行具体的测试用例，对比用户输出与标准输出 (支持标准对比和 SPJ 特殊判题)。

---

## 总结
QduOJ 采用经典的前后端分离架构，通过消息队列解耦 Web 后端与计算密集型的判题服务。
*   **Web 层**: Django + Vue 提供用户界面和业务逻辑。
*   **调度层**: Django + Redis + Dramatiq 负责任务分发。
*   **计算层**: Flask (JudgeServer) + C (Judger) 负责安全、高效的代码执行与评测。
