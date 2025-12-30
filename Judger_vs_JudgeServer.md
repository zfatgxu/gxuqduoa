# Judger vs JudgeServer 深度对比分析

在 QduOJ 的架构中，`Judger` 和 `JudgeServer` 扮演着完全不同但紧密配合的角色。简单来说，**Judger 是底层的“执行者”，而 JudgeServer 是上层的“管理者”**。

## 1. 核心定位区别

| 特性 | Judger (沙箱核心) | JudgeServer (服务包装层) |
| :--- | :--- | :--- |
| **定位** | **底层工具 / 库** | **微服务 / 应用程序** |
| **语言** | C 语言 (追求极致性能与系统控制) | Python (Flask) (追求开发效率与业务逻辑) |
| **职责** | 负责**运行**单个程序。专注于安全隔离、资源限制和状态监控。 | 负责**管理**判题任务。处理编译、测试用例匹配、多语言适配、并发控制。 |
| **输入** | 可执行文件路径、命令行参数、资源限制数值。 | 源代码、编程语言类型、测试用例数据。 |
| **输出** | 程序的运行时间、内存消耗、退出码、信号。 | 判题结果 (AC/WA/TLE...)、详细错误信息。 |
| **调用方** | 被 Python/Node.js 代码通过 Binding 调用。 | 被 Django 后端通过 HTTP API 调用。 |

---

## 2. 功能细节对比

### Judger (The Runner)
它不关心业务逻辑，只关心**如何安全地把一个程序跑完**。

*   **安全隔离 (Seccomp)**: 使用 Linux 的 `seccomp` 机制，拦截并过滤系统调用。例如，禁止用户程序发起网络请求 (`socket`)，禁止创建子进程 (`fork`)，禁止读取敏感文件。
*   **资源限制 (RLimit)**: 使用 `setrlimit` 严格限制 CPU 时间、内存大小、输出文件大小、堆栈大小。
*   **权限控制 (UID/GID)**: 使用 `setuid`/`setgid` 将进程降权为非特权用户 (如 `nobody`) 运行，防止破坏系统。
*   **输入输出重定向**: 将程序的 `stdin`, `stdout`, `stderr` 重定向到指定文件，以便后续比对。

**核心代码体现**:
```c
// Judger/src/child.c
// 在子进程中加载规则
if (execve(args->path, args->args, args->env) == -1) {
    ERROR_EXIT(EXECVE_FAILED);
}
```

### JudgeServer (The Manager)
它处理复杂的判题业务流程，是一个完整的**服务**。

*   **编译 (Compilation)**: 根据语言类型（C++, Java, Python...）调用对应的编译器/解释器，生成可执行文件。
*   **数据准备**: 下载或读取测试用例数据 (`.in`, `.out` 文件)。
*   **多组数据评测**: 一个提交通常包含多个测试点。JudgeServer 负责循环调用 Judger 运行每个测试点。
*   **结果比对**: 读取用户程序的输出文件，与标准输出进行对比（文本对比或调用 SPJ 特判程序）。
*   **心跳与任务队列**: 向后端发送心跳保持在线状态，接收后端分发的判题任务。

**核心代码体现**:
```python
# JudgeServer/server/judge_client.py
# 循环运行测试点
for index, test_case in enumerate(test_cases):
    # 调用底层 Judger
    _judger.run(max_cpu_time=..., exe_path=..., ...)
    # 比对结果
    if output != standard_output:
        return {"result": WRONG_ANSWER}
```

---

## 3. 交互流程图解

当用户提交代码时，两者是如何协作的：

1.  **Django 后端** 发送 HTTP 请求给 **JudgeServer**。
2.  **JudgeServer** 接收代码，调用编译器（如 `gcc`）生成可执行文件 `main`。
3.  **JudgeServer** 准备运行第 1 个测试点，设置时间限制 1000ms，内存 64MB。
4.  **JudgeServer** 调用 Python 函数 `_judger.run(...)`。
5.  **Judger (C模块)** 启动，Fork 出一个子进程。
    *   子进程加载 Seccomp 规则，限制权限。
    *   子进程执行 `main`，读取 `1.in`，写入 `user.out`。
6.  **Judger** 监控子进程结束，返回 `{cpu_time: 15ms, memory: 2MB, exit_code: 0}` 给 JudgeServer。
7.  **JudgeServer** 读取 `user.out` 和 `1.out` 进行比对。
    *   如果一致，继续第 2 个测试点。
    *   如果不一致，直接返回 `Wrong Answer`。

## 总结

*   **Judger** 是**纯粹的执行环境**，它不知道什么是“题目”，什么是“通过”，它只知道“运行这个程序，并在超限时杀掉它”。
*   **JudgeServer** 是**业务逻辑层**，它利用 Judger 提供的能力，实现了完整的 Online Judge 判题逻辑。
